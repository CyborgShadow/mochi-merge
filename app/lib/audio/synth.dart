// Every sound is synthesized in Dart and rendered to samples once, so the same
// sounds play on every platform with no audio files.
import 'dart:math' as math;
import 'dart:typed_data';

import '../engine.dart' show mulberry;

const int sampleRate = 32000;
const double beat = 60 / 76;
double mf(num m) => 440 * math.pow(2, (m - 69) / 12).toDouble();
const penta = [60, 62, 64, 67, 69, 72, 74, 76, 79, 81];

/// RBJ biquad, the same filter shapes Web Audio uses.
class _Biquad {
  double b0 = 1, b1 = 0, b2 = 0, a1 = 0, a2 = 0, x1 = 0, x2 = 0, y1 = 0, y2 = 0;
  _Biquad.lowpass(double f, [double q = 0.8]) {
    final w = 2 * math.pi * f / sampleRate, al = math.sin(w) / (2 * q), c = math.cos(w), a0 = 1 + al;
    b0 = (1 - c) / 2 / a0;
    b1 = (1 - c) / a0;
    b2 = b0;
    a1 = -2 * c / a0;
    a2 = (1 - al) / a0;
  }
  _Biquad.bandpass(double f, double q) {
    final w = 2 * math.pi * f / sampleRate, al = math.sin(w) / (2 * q), c = math.cos(w), a0 = 1 + al;
    b0 = al / a0;
    b1 = 0;
    b2 = -al / a0;
    a1 = -2 * c / a0;
    a2 = (1 - al) / a0;
  }
  double run(double x) {
    final y = b0 * x + b1 * x1 + b2 * x2 - a1 * y1 - a2 * y2;
    x2 = x1;
    x1 = x;
    y2 = y1;
    y1 = y;
    return y;
  }
}

/// A mix being rendered: a dry bus, an echo send and a reverb send.
class Mix {
  final Float32List dry, echo, verb;
  Mix(double seconds)
      : dry = Float32List((seconds * sampleRate).ceil()),
        echo = Float32List((seconds * sampleRate).ceil()),
        verb = Float32List((seconds * sampleRate).ceil());
  int get length => dry.length;

  /// One note, mirroring the web game's tone(): exponential attack and decay,
  /// optional pitch glide, optional low or band pass filter.
  void tone(double f, double t, double d,
      {String type = 'sine',
      double? from,
      double glide = .06,
      double? to,
      double a = .008,
      double v = .3,
      double? lp,
      bool bp = false,
      double q = 1,
      bool echoSend = false,
      double verbSend = .25}) {
    final start = (t * sampleRate).round(), len = ((d + .05) * sampleRate).round();
    final filter = lp == null ? null : (bp ? _Biquad.bandpass(lp, q) : _Biquad.lowpass(lp));
    var phase = 0.0;
    for (var k = 0; k < len; k++) {
      final idx = start + k;
      if (idx >= length) break;
      final s = k / sampleRate;
      // pitch
      double fr;
      if (from != null && s < glide) {
        fr = from * math.pow(f / from, s / glide);
      } else if (to != null) {
        final t0 = from != null ? glide : 0.0, t1 = d * .8;
        fr = s >= t1 ? to : f * math.pow(to / f, (s - t0) / (t1 - t0));
      } else {
        fr = f;
      }
      phase += fr / sampleRate;
      phase -= phase.floorToDouble();
      double w;
      switch (type) {
        case 'triangle':
          w = 1 - 4 * (phase - .5).abs();
        case 'sawtooth':
          w = 2 * phase - 1;
        default:
          w = math.sin(2 * math.pi * phase);
      }
      // gain envelope: .0001 -> v over a, then -> .0001 at d
      double g;
      if (s < a) {
        g = .0001 * math.pow(v / .0001, s / a);
      } else if (s < d) {
        g = v * math.pow(.0001 / v, (s - a) / (d - a));
      } else {
        g = 0;
      }
      var y = w * g;
      if (filter != null) y = filter.run(y);
      dry[idx] += y;
      verb[idx] += y * verbSend;
      if (echoSend) echo[idx] += y;
    }
  }

  /// Short filtered noise click (paw taps).
  void tick(double freq, double v, double t, math.Random rnd) {
    final start = (t * sampleRate).round(), len = (.08 * sampleRate).round();
    final f = _Biquad.bandpass(freq, 4);
    for (var k = 0; k < len && start + k < length; k++) {
      final s = k / sampleRate;
      final g = s < .06 ? v * math.pow(.0001 / v, s / .06) : 0.0;
      final y = f.run((rnd.nextDouble() * 2 - 1) * g);
      dry[start + k] += y;
      verb[start + k] += y * .18;
    }
  }

  /// Echo (delay with filtered feedback) and reverb, then a gentle limiter.
  Float32List finish({double gain = 1, bool wrap = false, int loopLen = 0}) {
    final out = Float32List(length);
    // echo: delay 0.75 beat, feedback .35 through a 1800 Hz low pass
    final dl = (beat * .75 * sampleRate).round();
    final buf = Float32List(dl);
    final lpf = _Biquad.lowpass(1800);
    var p = 0;
    for (var i = 0; i < length; i++) {
      final delayed = buf[p];
      final y = lpf.run(delayed);
      buf[p] = echo[i] + y * .35;
      p = (p + 1) % dl;
      out[i] = dry[i] + y;
      verb[i] += y * .5;
    }
    // reverb: Schroeder (4 combs, 2 allpasses), about a 2.5 s tail
    const combs = [1557, 1617, 1491, 1422];
    const fb = [.84, .83, .85, .82];
    final rev = Float32List(length);
    for (var c = 0; c < combs.length; c++) {
      final n = (combs[c] * sampleRate / 44100).round();
      final cb = Float32List(n);
      var lp = 0.0;
      var j = 0;
      for (var i = 0; i < length; i++) {
        final y = cb[j];
        lp = y * .7 + lp * .3;
        cb[j] = verb[i] + lp * fb[c];
        j = (j + 1) % n;
        rev[i] += y * .25;
      }
    }
    for (final ap in const [556, 225]) {
      final n = (ap * sampleRate / 44100).round();
      final ab = Float32List(n);
      var j = 0;
      for (var i = 0; i < length; i++) {
        final bo = ab[j];
        final x = rev[i];
        ab[j] = x + bo * .5;
        rev[i] = bo - x * .5;
        j = (j + 1) % n;
      }
    }
    for (var i = 0; i < length; i++) {
      out[i] += rev[i] * .6;
    }
    if (wrap && loopLen > 0) {
      for (var i = loopLen; i < length; i++) {
        out[i % loopLen] += out[i];
      }
    }
    final n = wrap && loopLen > 0 ? loopLen : length;
    final res = Float32List(n);
    for (var i = 0; i < n; i++) {
      final x = out[i] * gain;
      res[i] = x / (1 + x.abs() * .6); // soft limiter, like the compressor on the web
    }
    return res;
  }
}

/// All sound effects, rendered once. Variants add a little variety.
Map<String, List<Float32List>> renderSfx() {
  final rnd = math.Random(11);
  final out = <String, List<Float32List>>{};
  Float32List one(double secs, void Function(Mix m) f) {
    final m = Mix(secs);
    f(m);
    return m.finish(gain: .7);
  }

  // A soft scamper of little paws.
  out['slide'] = [
    for (var k = 0; k < 4; k++)
      one(.45, (m) {
        for (var j = 0; j < 3; j++) {
          m.tick(1900 + rnd.nextDouble() * 900, .07, j * .035, rnd);
        }
      })
  ];
  // Cuddle: a bubbly pop whose pitch climbs with the tier.
  out['merge'] = [
    for (var t = 0; t < 12; t++)
      one(1.2, (m) {
        final n = penta[t % penta.length] + 12 + (t >= penta.length ? 12 : 0);
        m.tone(mf(n), 0, .32, from: mf(n) * .6, glide: .05, v: .28);
        m.tone(mf(n + 7), .06, .28, v: .1);
        m.tone(mf(n + 19), .06, .14, type: 'triangle', v: .03);
      })
  ];
  out['treat'] = [
    one(1.6, (m) {
      for (var k = 0; k < 5; k++) {
        m.tone(mf(84 + [0, 4, 7, 12, 16][k]), k * .045, .4, v: .07, echoSend: true);
      }
    })
  ];
  void arf(Mix m, double t) {
    for (final dt in [0.0, .2]) {
      m.tone(560, t + dt, .13, type: 'sawtooth', from: 380, glide: .04, to: 430, v: .12, lp: 1300, bp: true, q: 3);
    }
  }

  // A new friend joins the picnic.
  out['friend'] = [
    one(3.6, (m) {
      final ns = [67, 72, 76, 79, 84];
      for (var k = 0; k < ns.length; k++) {
        m.tone(mf(ns[k]), k * .08, .8, v: .13, echoSend: true);
      }
      for (final n in [60, 64, 67, 72]) {
        m.tone(mf(n), .5, 1.8, type: 'triangle', a: .05, v: .06);
      }
      arf(m, .9);
    })
  ];
  out['nap'] = [
    one(2.0, (m) {
      final ns = [79, 76, 72, 67];
      for (var k = 0; k < ns.length; k++) {
        m.tone(mf(ns[k]), k * .14, .6, v: .1, verbSend: .6);
      }
    })
  ];
  out['zoomies'] = [
    one(1.6, (m) {
      for (var k = 0; k < 10; k++) {
        m.tone(mf(penta[k]), k * .035, .18, type: 'triangle', v: .09);
      }
      arf(m, .45);
    })
  ];
  out['undo'] = [one(.6, (m) => m.tone(520, 0, .14, type: 'triangle', from: 700, v: .1))];
  out['stuck'] = [
    one(2.4, (m) {
      final ns = [67, 64, 60, 55];
      for (var k = 0; k < ns.length; k++) {
        m.tone(mf(ns[k]), k * .2, .5, type: 'triangle', v: .13);
      }
    })
  ];
  out['click'] = [one(.4, (m) => m.tone(mf(84), 0, .07, type: 'triangle', v: .022))];
  return out;
}

/// A breezy picnic loop: Cmaj7 Am7 Dm7 G7, then Fmaj7 Em7 Am7 D7sus, with a soft
/// plucked bass and a skipping pentatonic melody. 16 bars, rendered so it loops without a gap.
Future<Float32List> renderMusic({Future<void> Function()? yieldFn}) async {
  const prog = [
    [[48, 52, 55, 59], [45, 48, 52, 55], [50, 53, 57, 60], [43, 47, 50, 53]],
    [[41, 45, 48, 52], [40, 43, 47, 50], [45, 48, 52, 55], [50, 55, 57, 60]],
  ];
  const bars = 16, steps = bars * 8;
  final loopSecs = steps * beat / 2;
  final m = Mix(loopSecs + 6);
  final rnd = mulberry(2026);
  var walk = 5;
  for (var s = 0; s < steps; s++) {
    final t = s * beat / 2, bar = s >> 3, e = s & 7;
    final ch = prog[(bar >> 2) & 1][bar % 4];
    if (e == 0) {
      for (var k = 0; k < ch.length; k++) {
        m.tone(mf(ch[k] + 12), t + k * .02, beat * 4 + .8, type: 'triangle', a: .6, v: .028, lp: 1100, verbSend: 1);
      }
    }
    if (e == 0 || e == 3 || e == 6) m.tone(mf(ch[0] - 12 + (e == 3 ? 7 : 0)), t, beat * .9, type: 'triangle', a: .01, v: .12, verbSend: .4);
    final quiet = bar % 8 == 7;
    final p = quiet ? .1 : (e.isOdd ? .3 : .5);
    if (rnd() < p) {
      walk = math.max(0, math.min(penta.length - 1, walk + (rnd() * 5).floor() - 2));
      final n = penta[walk] + 12;
      m.tone(mf(n), t, beat * .9, a: .005, v: .06, echoSend: true, verbSend: .8);
    }
    if (yieldFn != null && e == 7) await yieldFn();
  }
  return m.finish(gain: 1.5, wrap: true, loopLen: (loopSecs * sampleRate).round());
}

/// 16-bit mono WAV file bytes for native players.
Uint8List toWav(Float32List s) {
  final data = ByteData(44 + s.length * 2);
  void str(int o, String v) {
    for (var i = 0; i < v.length; i++) {
      data.setUint8(o + i, v.codeUnitAt(i));
    }
  }

  str(0, 'RIFF');
  data.setUint32(4, 36 + s.length * 2, Endian.little);
  str(8, 'WAVE');
  str(12, 'fmt ');
  data.setUint32(16, 16, Endian.little);
  data.setUint16(20, 1, Endian.little);
  data.setUint16(22, 1, Endian.little);
  data.setUint32(24, sampleRate, Endian.little);
  data.setUint32(28, sampleRate * 2, Endian.little);
  data.setUint16(32, 2, Endian.little);
  data.setUint16(34, 16, Endian.little);
  str(36, 'data');
  data.setUint32(40, s.length * 2, Endian.little);
  for (var i = 0; i < s.length; i++) {
    data.setInt16(44 + i * 2, (s[i].clamp(-1.0, 1.0) * 32767).round(), Endian.little);
  }
  return data.buffer.asUint8List();
}
