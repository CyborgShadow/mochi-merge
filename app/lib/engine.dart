// Mochi Merge rules, with no Flutter dependencies so they can be tested on their own.
//
// The board is an N×N picnic blanket. Every swipe slides all pups that way.
// Two pups of the same tier that bump together cuddle into one pup of the next tier.
// A dango treat is a wildcard: slide it into any pup (or any pup into it) and that
// pup grows one tier. Two treats never combine.

/// Mulberry32: tiny seeded random generator. Its state is one int, so a game in
/// progress (including the daily walk) can be saved and resumed exactly.
class Rng {
  int s;
  Rng(int seed) : s = seed & 0xFFFFFFFF;
  double call() {
    s = (s + 0x6D2B79F5) & 0xFFFFFFFF;
    var t = s;
    t = _imul(t ^ (t >> 15), t | 1);
    t ^= (t + _imul(t ^ (t >> 7), t | 61)) & 0xFFFFFFFF;
    return ((t ^ (t >> 14)) & 0xFFFFFFFF) / 4294967296;
  }

  /// 32-bit multiply, exact on every platform. On the web ints are doubles, so a
  /// plain a * b loses its low bits past 2^53; multiply in 16-bit halves instead.
  static int _imul(int a, int b) {
    final al = a & 0xFFFF, ah = (a >> 16) & 0xFFFF, bl = b & 0xFFFF, bh = (b >> 16) & 0xFFFF;
    return (al * bl + ((((ah * bl + al * bh) & 0xFFFF) << 16) & 0xFFFFFFFF)) & 0xFFFFFFFF;
  }
}

/// Generic seeded function form, used by the music renderer.
double Function() mulberry(int seed) {
  final r = Rng(seed);
  return r.call;
}

const int treat = -1;

class Tile {
  final int id;
  int tier; // 1.. for pups, [treat] for a dango treat
  int pos; // r * n + c
  Tile(this.id, this.tier, this.pos);
  bool get isTreat => tier == treat;
  Map<String, int> toJson() => {'t': tier, 'p': pos};
}

enum Dir { up, down, left, right }

/// What happened in one swipe, for animation and sound.
class MoveResult {
  /// Tiles that slid into a merge and disappear: id -> where they ended up.
  final Map<int, int> consumed = {};

  /// Tiles that were born from a merge this move.
  final Set<int> born = {};

  /// Highest tier made this move (0 if none).
  int topMerge = 0;
  bool usedTreat = false;
  int gained = 0;
  bool moved = false;
}

class Board {
  final int n;
  final List<Tile> tiles = [];
  int _nextId = 1;
  Board(this.n);

  Tile? at(int pos) {
    for (final t in tiles) {
      if (t.pos == pos) return t;
    }
    return null;
  }

  List<int> empties() {
    final used = {for (final t in tiles) t.pos};
    return [for (var p = 0; p < n * n; p++) if (!used.contains(p)) p];
  }

  int get topTier => tiles.fold(0, (a, t) => t.tier > a ? t.tier : a);

  Tile add(int tier, int pos) {
    final t = Tile(_nextId++, tier, pos);
    tiles.add(t);
    return t;
  }

  /// Positions of one line, ordered from the side the pups slide toward.
  List<int> _line(Dir d, int k) {
    switch (d) {
      case Dir.left:
        return [for (var c = 0; c < n; c++) k * n + c];
      case Dir.right:
        return [for (var c = n - 1; c >= 0; c--) k * n + c];
      case Dir.up:
        return [for (var r = 0; r < n; r++) r * n + k];
      case Dir.down:
        return [for (var r = n - 1; r >= 0; r--) r * n + k];
    }
  }

  static bool canJoin(int a, int b) {
    if (a == treat && b == treat) return false;
    if (a == treat || b == treat) return true;
    return a == b;
  }

  static int joined(int a, int b) => a == treat ? b + 1 : b == treat ? a + 1 : a + 1;

  /// Slides everything one way. Changes the board and returns what happened.
  MoveResult move(Dir d) {
    final res = MoveResult();
    final byPos = {for (final t in tiles) t.pos: t};
    final keep = <Tile>[];
    for (var k = 0; k < n; k++) {
      final line = _line(d, k);
      final row = [for (final p in line) if (byPos[p] != null) byPos[p]!];
      var slot = 0;
      var i = 0;
      while (i < row.length) {
        final a = row[i];
        final b = i + 1 < row.length ? row[i + 1] : null;
        final dest = line[slot];
        if (b != null && canJoin(a.tier, b.tier)) {
          final tier = joined(a.tier, b.tier);
          res.consumed[a.id] = dest;
          res.consumed[b.id] = dest;
          final born = Tile(_nextId++, tier, dest);
          keep.add(born);
          res.born.add(born.id);
          res.gained += 1 << tier;
          if (tier > res.topMerge) res.topMerge = tier;
          if (a.isTreat || b.isTreat) res.usedTreat = true;
          res.moved = true;
          i += 2;
        } else {
          if (a.pos != dest) res.moved = true;
          a.pos = dest;
          keep.add(a);
          i += 1;
        }
        slot++;
      }
    }
    if (res.moved) {
      tiles
        ..clear()
        ..addAll(keep);
    }
    return res;
  }

  /// True if any swipe would change the board.
  bool canMove() {
    if (tiles.length < n * n) return true;
    final g = {for (final t in tiles) t.pos: t.tier};
    for (var r = 0; r < n; r++) {
      for (var c = 0; c < n; c++) {
        final v = g[r * n + c]!;
        if (c + 1 < n && canJoin(v, g[r * n + c + 1]!)) return true;
        if (r + 1 < n && canJoin(v, g[(r + 1) * n + c]!)) return true;
      }
    }
    return false;
  }

  /// Picks the tier for a new arrival: mostly little pups, now and then a treat.
  static int spawnTier(Rng rng, {required bool treatAllowed}) {
    final x = rng();
    if (treatAllowed && x < .035) return treat;
    return x < .88 ? 1 : 2;
  }

  /// Drops one new arrival on an empty spot. Returns null if the blanket is full.
  Tile? spawn(Rng rng) {
    final e = empties();
    if (e.isEmpty) return null;
    final pos = e[(rng() * e.length).floor()];
    final hasTreat = tiles.any((t) => t.isTreat);
    final tier = spawnTier(rng, treatAllowed: !hasTreat && tiles.length >= 3);
    return add(tier, pos);
  }

  /// Zoomies: everyone runs around and lands somewhere new.
  void shuffle(Rng rng) {
    final spots = [for (var p = 0; p < n * n; p++) p];
    for (var i = spots.length - 1; i > 0; i--) {
      final j = (rng() * (i + 1)).floor();
      final t = spots[i];
      spots[i] = spots[j];
      spots[j] = t;
    }
    for (var i = 0; i < tiles.length; i++) {
      tiles[i].pos = spots[i];
    }
  }

  List<Map<String, int>> toJson() => [for (final t in tiles) t.toJson()];

  void loadJson(List<dynamic> list) {
    tiles.clear();
    for (final m in list) {
      add((m as Map)['t'] as int, m['p'] as int);
    }
  }

  Board copy() {
    final b = Board(n);
    for (final t in tiles) {
      b.add(t.tier, t.pos);
    }
    return b;
  }
}
