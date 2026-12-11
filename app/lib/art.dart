// All art is vector SVG built in code: no image files, nothing downloaded.
// The pups share Shidoku's shiba shapes, then get bigger and fluffier each tier.
import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_svg/flutter_svg.dart';

import 'engine.dart' show treat;

class Pup {
  final String name, blurb, coat, eye, tile;
  final String? acc;
  final bool tongue;
  const Pup(this.name, this.blurb, this.tile, this.coat, this.eye, {this.acc, this.tongue = false});
}

/// Tier 1 is index 1. Index 0 is unused so tiers read naturally.
const pups = <Pup>[
  Pup('', '', '#ffffff', 'red', 'dot'),
  Pup('Pip', 'A teeny pup who fits in a teacup.', '#ff9cc6', 'sesame', 'happy'),
  Pup('Bean', 'Wiggles her whole body when she wags.', '#ffb35c', 'black', 'wink', acc: 'bow', tongue: true),
  Pup('Nori', 'Can nap anywhere. Is napping right now.', '#ffe45c', 'red', 'sleepy', acc: 'bell'),
  Pup('Hana', 'Stops to sniff every single flower.', '#b5e86a', 'cream', 'dot', acc: 'flower'),
  Pup('Kuro', 'Brave guardian of the picnic basket.', '#6fded1', 'black', 'dot', acc: 'bandana'),
  Pup('Yuzu', 'Zesty, zippy, and always up for zoomies.', '#8fd0ff', 'sesame', 'dot', acc: 'leaf', tongue: true),
  Pup('Cheech', 'Too cool to fetch. Fetches anyway.', '#a9adff', 'red', 'shades'),
  Pup('Kiki', 'Rules the blanket with a tiny paw.', '#d4a3ff', 'cream', 'sparkle', acc: 'crown'),
  Pup('Momo', 'Big smiles, bigger tail wags.', '#ff8a80', 'red', 'happy', tongue: true),
  Pup('Mochi', 'Soft, round, and impossibly fluffy.', '#ff4f8b', 'cloud', 'happy', acc: 'blush', tongue: true),
  Pup('Grand Mochi', 'The fluffiest pup there ever was.', '#6a4cff', 'gold', 'sparkle', acc: 'halo'),
];

const int topTier = 11;

/// Pup for any tier. Past the top, Grand Mochi keeps going and earns stars.
Pup pupFor(int tier) => pups[tier.clamp(1, topTier)];

Color hex(String h) => Color(int.parse('ff${h.substring(1)}', radix: 16));
Color tileColor(int tier) => tier == treat ? const Color(0xFFFFF3D6) : hex(pupFor(tier).tile);

const _coat = {
  'red': ['#ea8a3b', '#fff4e3', '#ffb4a2'],
  'black': ['#3a2e2a', '#fbe3c2', '#f0c39c'],
  'cream': ['#f4dbab', '#fffbf3', '#ffc2b0'],
  'sesame': ['#c9773e', '#fff1dc', '#ffb4a2'],
  'cloud': ['#fff6ec', '#ffffff', '#ffc7d6'],
  'gold': ['#ffb21f', '#fff5d6', '#ffd9a0'],
};

const _dk = '#2a1712';

String _n(num v) => v == v.roundToDouble() ? v.toInt().toString() : v.toString();

String _eye(String t, num x, num y) {
  if (t == 'dot') {
    return '<circle cx="${_n(x)}" cy="${_n(y)}" r="4.3" fill="$_dk"/><circle cx="${_n(x + 1.5)}" cy="${_n(y - 1.6)}" r="1.5" fill="#fff"/>';
  }
  if (t == 'sparkle') {
    return '<circle cx="${_n(x)}" cy="${_n(y)}" r="5.4" fill="$_dk"/><circle cx="${_n(x + 1.7)}" cy="${_n(y - 1.9)}" r="1.9" fill="#fff"/><circle cx="${_n(x - 1.6)}" cy="${_n(y + 1.8)}" r="1" fill="#fff"/>';
  }
  if (t == 'sleepy') {
    return '<path d="M${_n(x - 5)} ${_n(y)} Q${_n(x)} ${_n(y + 4.5)} ${_n(x + 5)} ${_n(y)}" stroke="$_dk" stroke-width="3" fill="none" stroke-linecap="round"/>';
  }
  return '<path d="M${_n(x - 5)} ${_n(y + 1.5)} Q${_n(x)} ${_n(y - 5.5)} ${_n(x + 5)} ${_n(y + 1.5)}" stroke="$_dk" stroke-width="3" fill="none" stroke-linecap="round"/>';
}


String _pupSvg(int tier) {
  final s = pupFor(tier);
  final c = _coat[s.coat]!;
  final coat = c[0], mask = c[1], ear = c[2];
  final f = (tier.clamp(1, topTier) - 1) / (topTier - 1); // 0..1 growth
  final scale = .6 + .4 * f;
  final o = StringBuffer('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 100 100">');
  if (s.acc == 'halo') {
    // Sunburst behind the grandest pup.
    o.write('<g opacity=".55" fill="#fff">');
    for (var k = 0; k < 12; k++) {
      o.write('<path d="M50 50 L${_n(50 + 60 * math.cos(k * math.pi / 6 - .12))} ${_n(50 + 60 * math.sin(k * math.pi / 6 - .12))} L${_n(50 + 60 * math.cos(k * math.pi / 6 + .12))} ${_n(50 + 60 * math.sin(k * math.pi / 6 + .12))}Z"/>');
    }
    o.write('</g>');
  }
  o.write('<g transform="translate(50 56) scale(${scale.toStringAsFixed(3)}) translate(-50 -56)">');
  o.write('<ellipse cx="50" cy="92" rx="30" ry="5" fill="#000" opacity=".12"/>');
  // Fluff: tufts around the head get more numerous and puffier with each tier.
  if (tier >= 2) {
    final count = 8 + tier * 2;
    final r = 3.2 + tier * .75;
    final outline = s.coat == 'cloud' ? '#f3d9e4' : s.coat == 'black' ? '#251c19' : '#00000022';
    o.write('<g fill="$coat" stroke="$outline" stroke-width="1.2">');
    for (var k = 0; k < count; k++) {
      final a = math.pi * 2 * k / count;
      final x = 50 + 33 * math.cos(a), y = 58 + 27 * math.sin(a);
      if (y < 34 && (x - 50).abs() < 22) continue; // leave room for the ears
      o.write('<circle cx="${x.toStringAsFixed(1)}" cy="${y.toStringAsFixed(1)}" r="${r.toStringAsFixed(1)}"/>');
    }
    o.write('</g>');
  }
  o.write('<g stroke="$coat" stroke-width="5" stroke-linejoin="round" fill="$coat"><path d="M22 44 L26 13 L47 31Z"/><path d="M78 44 L74 13 L53 31Z"/></g>');
  o.write('<path d="M28 36 L29.5 21 L40 31Z M72 36 L70.5 21 L60 31Z" fill="$ear"/>');
  o.write('<ellipse cx="50" cy="57" rx="35" ry="29" fill="$coat"/>');
  if (s.coat == 'sesame') o.write('<path d="M34 34 Q50 24 66 34 Q58 40 50 36 Q42 40 34 34Z" fill="#8c4a22" opacity=".55"/>');
  if (s.coat == 'gold') o.write('<path d="M34 34 Q50 24 66 34 Q58 40 50 36 Q42 40 34 34Z" fill="#fff3b0" opacity=".8"/>');
  o.write('<path d="M22 63 Q28 50 40 54 Q50 59 60 54 Q72 50 78 63 Q74 84 50 86 Q26 84 22 63Z" fill="$mask"/>');
  if (tier >= 5) {
    // Chest fluff under the chin.
    o.write('<g fill="$mask">');
    for (var k = 0; k < 5; k++) {
      o.write('<circle cx="${34 + k * 8}" cy="${85 + (k == 2 ? 3 : k.isOdd ? 1.5 : 0)}" r="${4 + tier * .25}"/>');
    }
    o.write('</g>');
  }
  o.write('<circle cx="38" cy="42.5" r="3.2" fill="$mask"/><circle cx="62" cy="42.5" r="3.2" fill="$mask"/>');
  if (s.coat == 'black' && s.eye != 'shades') {
    o.write('<circle cx="39" cy="52" r="7" fill="$mask"/><circle cx="61" cy="52" r="7" fill="$mask"/>');
  }
  final blush = s.acc == 'blush' ? '.9' : '.55';
  o.write('<ellipse cx="29" cy="66" rx="5.5" ry="3.4" fill="#ff7f9c" opacity="$blush"/><ellipse cx="71" cy="66" rx="5.5" ry="3.4" fill="#ff7f9c" opacity="$blush"/>');
  if (s.eye == 'shades') {
    o.write('<g fill="#1b1730"><rect x="28" y="46" width="19" height="12" rx="5"/><rect x="53" y="46" width="19" height="12" rx="5"/><rect x="45" y="49" width="10" height="3" rx="1.5"/></g><path d="M31 49 L36 49 M56 49 L61 49" stroke="#fff" stroke-width="2" stroke-linecap="round" opacity=".7"/>');
  } else if (s.eye == 'wink') {
    o.write(_eye('dot', 39, 52) + _eye('happy', 61, 52));
  } else {
    o.write(_eye(s.eye, 39, 52) + _eye(s.eye, 61, 52));
  }
  if (s.tongue) o.write('<path d="M46 68 Q50 79 54 68Z" fill="#ff6f8e"/>');
  o.write('<ellipse cx="50" cy="62" rx="4.8" ry="3.4" fill="$_dk"/><path d="M43.5 67 Q47 70.5 50 67 Q53 70.5 56.5 67" stroke="$_dk" stroke-width="2" fill="none" stroke-linecap="round"/>');
  switch (s.acc) {
    case 'bandana':
      o.write('<path d="M27 79 Q50 91 73 79 L63 93 Q50 99 37 93Z" fill="#3a86ff"/><circle cx="44" cy="90" r="1.6" fill="#fff"/><circle cx="55" cy="91" r="1.6" fill="#fff"/><circle cx="50" cy="95" r="1.4" fill="#fff"/>');
    case 'flower':
      o.write('<g transform="translate(25 27)">');
      for (var p = 0; p < 5; p++) {
        final t = p * 1.2566;
        o.write('<circle cx="${(6 * math.cos(t)).toStringAsFixed(1)}" cy="${(6 * math.sin(t)).toStringAsFixed(1)}" r="5" fill="#ff7eb6"/>');
      }
      o.write('<circle r="3.6" fill="#ffd23f"/></g>');
    case 'bell':
      o.write('<path d="M28 80 Q50 93 72 80" stroke="#e5383b" stroke-width="5" fill="none" stroke-linecap="round"/><circle cx="50" cy="89" r="5.5" fill="#ffd23f" stroke="#c98f00" stroke-width="1.5"/><path d="M47 90 h6" stroke="#c98f00" stroke-width="1.5"/>');
    case 'crown':
    case 'halo':
      o.write('<path d="M36 30 L37 13 L44 21 L50 9 L56 21 L63 13 L64 30Z" fill="#ffd23f" stroke="#d99a00" stroke-width="2" stroke-linejoin="round"/><circle cx="50" cy="24" r="2.6" fill="#ff3d7f"/><circle cx="42" cy="26" r="1.8" fill="#3ab0ff"/><circle cx="58" cy="26" r="1.8" fill="#3ab0ff"/>');
    case 'bow':
      o.write('<g transform="translate(72 22) rotate(18)"><path d="M0 0 L-10 -7 L-10 7Z M0 0 L10 -7 L10 7Z" fill="#ff4f8b" stroke="#d81b60" stroke-width="1.5" stroke-linejoin="round"/><circle r="3" fill="#d81b60"/></g>');
    case 'leaf':
      o.write('<path d="M50 31 Q38 18 50 5 Q62 18 50 31Z" fill="#57cc99" stroke="#2d9c6a" stroke-width="1.5"/><path d="M50 29 V10" stroke="#2d9c6a" stroke-width="1.5"/>');
    case 'blush':
      o.write('<path d="M24 22 q3 -5 6 0 q3 -5 6 0 q-6 7 -6 7 q0 0 -6 -7z" fill="#ff4f8b" transform="rotate(-15 30 24)"/>');
  }
  o.write('</g>');
  if (s.acc == 'halo') {
    for (final (x, y, r) in [(14.0, 20.0, 5.0), (86.0, 26.0, 4.0), (88.0, 78.0, 3.0)]) {
      o.write('<path d="M$x ${y - r * 2} Q$x $y ${x + r * 2} $y Q$x $y $x ${y + r * 2} Q$x $y ${x - r * 2} $y Q$x $y $x ${y - r * 2}Z" fill="#fff"/>');
    }
  }
  o.write('</svg>');
  return o.toString();
}

final Map<int, String> _cache = {};
String pupSvg(int tier) => _cache.putIfAbsent(tier.clamp(1, topTier), () => _pupSvg(tier.clamp(1, topTier)));

/// Dango treat: three sweet rice balls on a stick. Our wildcard tile.
const treatSvg = '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 100 100"><path d="M24 84 L80 18" stroke="#c98a4b" stroke-width="5" stroke-linecap="round"/><g stroke="#2a1442" stroke-width="2.5"><circle cx="38" cy="66" r="14" fill="#7ed957"/><circle cx="52" cy="50" r="14" fill="#fffaf2"/><circle cx="66" cy="34" r="14" fill="#ff8fb8"/></g><g fill="#fff" opacity=".8"><circle cx="33" cy="61" r="3.5"/><circle cx="61" cy="29" r="3.5"/></g><path d="M47 50 q2 3 5 0 q3 3 5 0" stroke="#2a1442" stroke-width="2" fill="none" stroke-linecap="round"/><circle cx="46" cy="45" r="1.8" fill="#2a1442"/><circle cx="58" cy="45" r="1.8" fill="#2a1442"/></svg>';

const starSvg = '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24"><path d="M12 2l2.9 6.6 7.1.6-5.4 4.7 1.6 7-6.2-3.7-6.2 3.7 1.6-7L2 9.2l7.1-.6z" fill="#ffd23f"/></svg>';
const pawSvg = '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 100 100"><g fill="#2a1442"><ellipse cx="50" cy="66" rx="22" ry="18"/><ellipse cx="22" cy="42" rx="9" ry="12"/><ellipse cx="40" cy="26" rx="9" ry="12"/><ellipse cx="60" cy="26" rx="9" ry="12"/><ellipse cx="78" cy="42" rx="9" ry="12"/></g></svg>';
const cloudSvg = '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 120 60"><path d="M20 50 Q0 50 6 36 Q4 22 22 24 Q28 6 50 12 Q66 0 80 16 Q104 12 104 32 Q120 38 108 50Z" fill="#000"/></svg>';
const heartSvg = '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24"><path d="M12 21s-8-5.2-8-11a4.5 4.5 0 0 1 8-2.8A4.5 4.5 0 0 1 20 10c0 5.8-8 11-8 11z" fill="#ff3d7f" stroke="#2a1442" stroke-width="1.6"/></svg>';

/// Line icons (24×24, stroke currentColor in the web game; tinted here).
const icons = <String, String>{
  'undo': '<path d="M9 14 4 9l5-5"/><path d="M4 9h10a6 6 0 0 1 0 12h-3"/>',
  'hint': '<path d="M9 18h6M10 22h4M12 2a7 7 0 0 0-4 12.7V16h8v-1.3A7 7 0 0 0 12 2z"/>',
  'menu': '<path d="M4 7h16M4 12h16M4 17h16"/>',
  'close': '<path d="M6 6l12 12M18 6 6 18"/>',
  'grid': '<rect x="3" y="3" width="7" height="7" rx="1.5"/><rect x="14" y="3" width="7" height="7" rx="1.5"/><rect x="3" y="14" width="7" height="7" rx="1.5"/><rect x="14" y="14" width="7" height="7" rx="1.5"/>',
  'restart': '<path d="M3 12a9 9 0 1 0 3-6.7L3 8"/><path d="M3 3v5h5"/>',
  'help': '<circle cx="12" cy="12" r="10"/><path d="M9.1 9a3 3 0 0 1 5.8 1c0 2-3 3-3 3M12 17h.01"/>',
  'stats': '<path d="M4 20V10M10 20V4M16 20v-7M22 20H2"/>',
  'share': '<circle cx="18" cy="5" r="3"/><circle cx="6" cy="12" r="3"/><circle cx="18" cy="19" r="3"/><path d="m8.6 13.5 6.8 4M15.4 6.5l-6.8 4"/>',
  'soundOn': '<path d="M11 5 6 9H3v6h3l5 4z" fill="#000"/><path d="M15.5 8.5a5 5 0 0 1 0 7M18.5 5.5a9 9 0 0 1 0 13"/>',
  'nap': '<path d="M20 14.5A8 8 0 1 1 9.5 4a6.5 6.5 0 0 0 10.5 10.5z"/>',
  'zoom': '<path d="M3 8h11M6 12h12M3 16h9"/><path d="m17 5 3 3-3 3"/>',
  'book': '<path d="M4 4h6a3 3 0 0 1 3 3v13a2.5 2.5 0 0 0-2.5-2.5H4zM20 4h-4a3 3 0 0 0-3 3v13a2.5 2.5 0 0 1 2.5-2.5H20z"/>',
  'sun': '<circle cx="12" cy="12" r="4"/><path d="M12 2v2M12 20v2M4.9 4.9l1.4 1.4M17.7 17.7l1.4 1.4M2 12h2M20 12h2M4.9 19.1l1.4-1.4M17.7 6.3l1.4-1.4"/>',
  'soundOff': '<path d="M11 5 6 9H3v6h3l5 4z" fill="#000"/><path d="m16 9 6 6M22 9l-6 6"/>',
};


class PupArt extends StatelessWidget {
  final int tier;
  final double? size;
  const PupArt(this.tier, {super.key, this.size});
  @override
  Widget build(BuildContext context) => SvgPicture.string(tier == treat ? treatSvg : pupSvg(tier),
      width: size, height: size, excludeFromSemantics: true);
}

class HeartIcon extends StatelessWidget {
  final double size;
  const HeartIcon({super.key, this.size = 22});
  @override
  Widget build(BuildContext context) => SvgPicture.string(heartSvg, width: size, height: size, excludeFromSemantics: true);
}

class LineIcon extends StatelessWidget {
  final String name;
  final double size;
  final Color color;
  final double stroke;
  const LineIcon(this.name, {super.key, this.size = 22, required this.color, this.stroke = 2.4});
  @override
  Widget build(BuildContext context) => SvgPicture.string(
        '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" fill="none" stroke="#000" stroke-width="$stroke" stroke-linecap="round" stroke-linejoin="round">${icons[name]}</svg>',
        width: size,
        height: size,
        excludeFromSemantics: true,
        colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
      );
}
