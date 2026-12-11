// Game state: the board in play, powers, progress, options and which pop-up is open.
import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';

import 'art.dart';
import 'audio/sound.dart';
import 'engine.dart';
import 'platform/platform.dart';

enum Mode { cozy, classic, daily }

enum Sheet { none, start, drawer, newGame, how, pupdex, stats, over }

/// The daily walk is won by bringing this pup to the picnic.
const dailyGoal = 7;

String todayKey([DateTime? d]) {
  final t = d ?? DateTime.now();
  return '${t.year}${t.month.toString().padLeft(2, '0')}${t.day.toString().padLeft(2, '0')}';
}

int boardSize(Mode m) => m == Mode.cozy ? 5 : 4;

String modeName(Mode m) => switch (m) { Mode.cozy => 'Cozy 5×5', Mode.classic => 'Snug 4×4', Mode.daily => 'Daily walk' };

class Snap {
  final Board b;
  final int score, rng, naps, zooms, top, moves;
  Snap(this.b, this.score, this.rng, this.naps, this.zooms, this.top, this.moves);
}

/// One game in progress.
class Run {
  final Mode mode;
  final int n;
  Board b;
  int score = 0, naps = 1, zooms = 1, moves = 0, top = 0;
  Rng rng;
  String date;
  bool over = false;
  Snap? undo;
  Run(this.mode, int seed, {this.date = ''})
      : n = boardSize(mode),
        b = Board(boardSize(mode)),
        rng = Rng(seed);

  Map<String, dynamic> toJson() => {
        'tiles': b.toJson(),
        'score': score,
        'naps': naps,
        'zooms': zooms,
        'moves': moves,
        'top': top,
        'rng': rng.s,
        'date': date,
        'over': over,
      };

  static Run fromJson(Mode mode, Map<String, dynamic> j) {
    final r = Run(mode, 0, date: j['date'] as String? ?? '');
    r.b.loadJson(j['tiles'] as List);
    r.score = j['score'] as int? ?? 0;
    r.naps = j['naps'] as int? ?? 0;
    r.zooms = j['zooms'] as int? ?? 0;
    r.moves = j['moves'] as int? ?? 0;
    r.top = j['top'] as int? ?? r.b.topTier;
    r.rng = Rng(j['rng'] as int? ?? 1);
    r.over = j['over'] as bool? ?? false;
    return r;
  }
}

class Options {
  bool music = true, sfx = true, haptics = true;
  Map<String, dynamic> toJson() => {'music': music, 'sfx': sfx, 'haptics': haptics};
  void load(Map<String, dynamic>? j) {
    if (j == null) return;
    music = j['music'] as bool? ?? true;
    sfx = j['sfx'] as bool? ?? true;
    haptics = j['haptics'] as bool? ?? true;
  }
}

/// Lifetime numbers for the stats card.
class Stats {
  int games = 0, merges = 0, treats = 0, naps = 0, zoomies = 0;
  Map<String, dynamic> toJson() => {'games': games, 'merges': merges, 'treats': treats, 'naps': naps, 'zoomies': zoomies};
  void load(Map<String, dynamic>? j) {
    if (j == null) return;
    games = j['games'] as int? ?? 0;
    merges = j['merges'] as int? ?? 0;
    treats = j['treats'] as int? ?? 0;
    naps = j['naps'] as int? ?? 0;
    zoomies = j['zoomies'] as int? ?? 0;
  }
}

/// A tile that slid into a cuddle this move: drawn sliding in, then removed.
class Ghost {
  final int id, tier, pos;
  Ghost(this.id, this.tier, this.pos);
}

class Game extends ChangeNotifier {
  final sound = Sound();
  final o = Options();
  final stats = Stats();
  final runs = <Mode, Run>{};
  Mode mode = Mode.cozy;
  final best = <String, int>{};
  final bestTier = <String, int>{};
  int met = 0; // highest tier ever seen: fills the Pupdex
  String dailyDone = ''; // last date the daily goal was reached
  int streak = 0, walks = 0;

  // UI state
  Sheet sheet = Sheet.start;
  String msg = 'Swipe to slide the pups. Two of a kind cuddle into a bigger, fluffier pup!';
  int mascotPulse = 0;
  bool mascotBad = false;
  bool picking = false; // choosing a pup to tuck in for a nap
  List<Ghost> ghosts = [];
  Set<int> born = {};
  Set<int> fresh = {};
  int? friend; // tier shown on the "new friend" card
  int friendPulse = 0;
  int confettiPulse = 0;
  int shufflePulse = 0;
  Timer? _ghostTimer, _friendTimer;
  bool _disposed = false;

  Run? get run => runs[mode];
  bool get soundOn => o.music || o.sfx;
  int get bestScore => best[mode.name] ?? 0;
  int get mascot {
    final t = run?.b.topTier ?? 0;
    return t < 1 ? 10 : t;
  }

  /// [readSave] false starts from a clean slate (used by tests).
  Future<void> load({bool readSave = true}) async {
    try {
      final raw = readSave ? await loadSave() : null;
      if (raw != null) {
        final j = jsonDecode(raw) as Map<String, dynamic>;
        o.load(j['o'] as Map<String, dynamic>?);
        stats.load(j['stats'] as Map<String, dynamic>?);
        (j['best'] as Map<String, dynamic>? ?? {}).forEach((k, v) => best[k] = v as int);
        (j['bestTier'] as Map<String, dynamic>? ?? {}).forEach((k, v) => bestTier[k] = v as int);
        met = j['met'] as int? ?? 0;
        dailyDone = j['dailyDone'] as String? ?? '';
        streak = j['streak'] as int? ?? 0;
        walks = j['walks'] as int? ?? 0;
        mode = Mode.values.firstWhere((m) => m.name == j['mode'], orElse: () => Mode.cozy);
        final rs = j['runs'] as Map<String, dynamic>? ?? {};
        for (final m in Mode.values) {
          final r = rs[m.name];
          if (r != null) runs[m] = Run.fromJson(m, r as Map<String, dynamic>);
        }
      }
    } catch (_) {
      // A damaged save should never stop the game from opening.
    }
    if (mode == Mode.daily && runs[Mode.daily]?.date != todayKey()) mode = Mode.cozy;
    if (run == null) _fresh(mode, count: false);
    sound.music = o.music;
    sound.sfx = o.sfx;
  }

  void save() {
    writeSave(jsonEncode({
      'o': o.toJson(),
      'stats': stats.toJson(),
      'best': best,
      'bestTier': bestTier,
      'met': met,
      'dailyDone': dailyDone,
      'streak': streak,
      'walks': walks,
      'mode': mode.name,
      'runs': {for (final e in runs.entries) e.key.name: e.value.toJson()},
    }));
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  void _buzz(String kind) {
    if (o.haptics) buzz(kind);
  }

  void say(String text, {bool bad = false}) {
    msg = text;
    mascotBad = bad;
    mascotPulse++;
  }

  void _fresh(Mode m, {bool count = true}) {
    final today = todayKey();
    final seed = m == Mode.daily ? int.parse(today) : DateTime.now().microsecondsSinceEpoch & 0x7FFFFFFF;
    final r = Run(m, seed, date: m == Mode.daily ? today : '');
    final a = r.b.spawn(r.rng), b = r.b.spawn(r.rng);
    fresh = {a!.id, b!.id};
    ghosts = [];
    born = {};
    runs[m] = r;
    mode = m;
    if (count) stats.games++;
    picking = false;
  }

  // ---- menus ----

  void open(Sheet s) {
    sheet = s;
    _notify();
  }

  void close() {
    sheet = Sheet.none;
    _notify();
  }

  void click() => sound.play('click');

  /// The title screen's Play button: also unlocks audio on the web.
  void playPressed() {
    sound.start();
    sound.setMusic(o.music);
    if (run?.over ?? false) {
      sheet = Sheet.over;
    } else {
      sheet = Sheet.none;
    }
    _notify();
  }

  void newGame(Mode m) {
    click();
    if (m == Mode.daily && runs[Mode.daily]?.date == todayKey()) {
      // Today's walk is already underway: pick it back up.
      mode = m;
      ghosts = [];
      born = {};
      fresh = {};
      say(runs[m]!.over ? 'Today\'s walk is all done. Come back tomorrow for a new one!' : 'Back on today\'s walk. Bring ${pups[dailyGoal].name} to the picnic!');
      sheet = runs[m]!.over ? Sheet.over : Sheet.none;
    } else {
      _fresh(m);
      say(m == Mode.daily
          ? 'Daily walk! Everyone gets the same pups today. Bring ${pups[dailyGoal].name} to the picnic!'
          : 'A fresh picnic blanket! Swipe to slide the pups together.');
      sheet = Sheet.none;
    }
    save();
    _notify();
  }

  void toggleSound() {
    final on = !soundOn;
    o.music = on;
    o.sfx = on;
    sound.sfx = on;
    sound.start();
    sound.setMusic(on);
    save();
    _notify();
  }

  void setOption(String k, bool v) {
    switch (k) {
      case 'music':
        o.music = v;
        sound.start();
        sound.setMusic(v);
      case 'sfx':
        o.sfx = v;
        sound.sfx = v;
      case 'haptics':
        o.haptics = v;
        if (v) buzz('merge');
    }
    save();
    _notify();
  }

  void lifecycle(bool active) => sound.suspend(!(active && soundOn));

  // ---- play ----

  void swipe(Dir d) {
    final r = run;
    if (r == null || sheet != Sheet.none || r.over) return;
    if (picking) {
      picking = false;
      say('Nap canceled. Swipe away!');
    }
    friend = null; // the "new friend" card steps aside as soon as play goes on
    final before = {for (final t in r.b.tiles) t.id: (t.tier, t.pos)};
    final snap = Snap(r.b.copy(), r.score, r.rng.s, r.naps, r.zooms, r.top, r.moves);
    final res = r.b.move(d);
    if (!res.moved) {
      _buzz('tap');
      mascotBad = true;
      mascotPulse++;
      _notify();
      return;
    }
    r.undo = snap;
    r.moves++;
    r.score += res.gained;
    ghosts = [for (final e in res.consumed.entries) Ghost(e.key, before[e.key]!.$1, e.value)];
    born = res.born;
    final spawned = r.b.spawn(r.rng);
    fresh = spawned == null ? {} : {spawned.id};
    stats.merges += res.born.length;
    if (res.usedTreat) stats.treats++;

    if (res.topMerge > 0) {
      sound.play('merge', res.topMerge - 1);
      _buzz(res.topMerge >= 7 ? 'big' : 'merge');
      if (res.usedTreat) sound.play('treat');
    } else {
      sound.play('slide');
      _buzz('slide');
    }

    if (res.topMerge > r.top) _reached(r, res.topMerge);
    if (r.score > bestScore) best[mode.name] = r.score;
    if (r.top > (bestTier[mode.name] ?? 0)) bestTier[mode.name] = r.top;

    if (!r.b.canMove()) {
      if (r.naps + r.zooms > 0) {
        say('No room to slide! Tuck someone in for a Nap or start the Zoomies.', bad: true);
        sound.play('stuck');
        _buzz('stuck');
      } else {
        r.over = true;
        say('Everyone is tuckered out. What a picnic!', bad: true);
        sound.play('stuck');
        _buzz('stuck');
        Timer(const Duration(milliseconds: 900), () {
          if (run == r && r.over && sheet == Sheet.none) open(Sheet.over);
        });
      }
    } else if (res.topMerge == 0 && r.moves % 9 == 0) {
      say(_chatter[(r.moves ~/ 9) % _chatter.length]);
    }

    _ghostTimer?.cancel();
    _ghostTimer = Timer(const Duration(milliseconds: 150), () {
      ghosts = [];
      _notify();
    });
    save();
    _notify();
  }

  void _reached(Run r, int tier) {
    r.top = tier;
    final p = pupFor(tier);
    // Powers earned by growing bigger pups.
    if (tier >= 5) {
      if (tier.isOdd || tier >= topTier) r.naps = (r.naps + 1).clamp(0, 9);
      if (tier.isEven || tier >= topTier) r.zooms = (r.zooms + 1).clamp(0, 9);
    }
    final gift = tier < 5 ? '' : tier >= topTier ? ' You earned a Nap and Zoomies!' : tier.isOdd ? ' You earned a Nap!' : ' You earned Zoomies!';
    if (tier > topTier) {
      say('Grand Mochi earned star number ${tier - topTier}!$gift');
    } else if (tier > met) {
      met = tier;
      friend = tier;
      friendPulse++;
      sound.play('friend');
      _friendTimer?.cancel();
      _friendTimer = Timer(const Duration(milliseconds: 3200), () {
        friend = null;
        _notify();
      });
      say('New friend! Meet ${p.name}.$gift');
    } else {
      say('${p.name} joined the picnic!$gift');
    }
    if (tier >= 7) confettiPulse++;
    if (r.mode == Mode.daily && tier >= dailyGoal && dailyDone != r.date) {
      final y = todayKey(DateTime.now().subtract(const Duration(days: 1)));
      streak = dailyDone == y ? streak + 1 : 1;
      dailyDone = r.date;
      walks++;
      say('Daily walk done! ${p.name} made it to the picnic. Streak: $streak ${streak == 1 ? 'day' : 'days'}.');
      confettiPulse++;
    }
  }

  void dismissFriend() {
    friend = null;
    _notify();
  }

  void undo() {
    final r = run;
    if (r == null) return;
    final s = r.undo;
    if (s == null) {
      say('Nothing to undo yet.', bad: true);
      _notify();
      return;
    }
    r.b = s.b;
    r.score = s.score;
    r.rng = Rng(s.rng);
    r.naps = s.naps;
    r.zooms = s.zooms;
    r.top = s.top;
    r.moves = s.moves;
    r.over = false;
    r.undo = null;
    ghosts = [];
    born = {};
    fresh = {};
    picking = false;
    if (sheet == Sheet.over) sheet = Sheet.none;
    sound.play('undo');
    _buzz('tap');
    say('Paws rewound one step.');
    save();
    _notify();
  }

  void napPressed() {
    final r = run;
    if (r == null || r.over) return;
    if (picking) {
      picking = false;
      say('Nap canceled.');
    } else if (r.naps <= 0) {
      say('No Naps left. Grow a bigger pup to earn more!', bad: true);
    } else if (r.b.tiles.length <= 1) {
      say('Let the little ones play a bit first.');
    } else {
      picking = true;
      click();
      say('Tap a pup to tuck in for a nap. It leaves the blanket.');
    }
    _notify();
  }

  void tapCell(int pos) {
    final r = run;
    if (r == null || !picking) return;
    final t = r.b.at(pos);
    if (t == null) return;
    r.undo = Snap(r.b.copy(), r.score, r.rng.s, r.naps, r.zooms, r.top, r.moves);
    r.b.tiles.remove(t);
    r.naps--;
    stats.naps++;
    picking = false;
    ghosts = [];
    born = {};
    fresh = {};
    sound.play('nap');
    _buzz('merge');
    say(t.isTreat ? 'The dango is saved for later. Yum!' : 'Sweet dreams, ${pupFor(t.tier).name}. Zzz…');
    save();
    _notify();
  }

  void zoomies() {
    final r = run;
    if (r == null || r.over) return;
    picking = false;
    if (r.zooms <= 0) {
      say('No Zoomies left. Grow a bigger pup to earn more!', bad: true);
      _notify();
      return;
    }
    r.undo = Snap(r.b.copy(), r.score, r.rng.s, r.naps, r.zooms, r.top, r.moves);
    // Zoomies never leave you stuck if there's any way out.
    for (var k = 0; k < 20; k++) {
      r.b.shuffle(r.rng);
      if (r.b.canMove()) break;
    }
    r.zooms--;
    stats.zoomies++;
    ghosts = [];
    born = {};
    fresh = {};
    shufflePulse++;
    sound.play('zoomies');
    _buzz('big');
    say('ZOOMIES! Everyone ran around the blanket.');
    save();
    _notify();
  }

  @override
  void dispose() {
    _disposed = true;
    _ghostTimer?.cancel();
    _friendTimer?.cancel();
    super.dispose();
  }
}

const _chatter = [
  'Such a nice day for a picnic.',
  'Line up two of the same pup to make them cuddle.',
  'Psst: keep your biggest pup tucked in a corner.',
  'A dango treat grows any pup it touches!',
  'Running low on room? A Nap or Zoomies can help.',
  'Wag wag wag!',
  'Stuck? Undo rewinds one step.',
];
