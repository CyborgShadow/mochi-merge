import 'package:flutter_test/flutter_test.dart';
import 'package:mochi_merge/engine.dart';

Board row(List<int> tiers, {int n = 4}) {
  final b = Board(n);
  for (var c = 0; c < tiers.length; c++) {
    if (tiers[c] != 0) b.add(tiers[c], c);
  }
  return b;
}

List<int> firstRow(Board b) => [for (var c = 0; c < b.n; c++) b.at(c)?.tier ?? 0];

void main() {
  test('pairs cuddle once per move, leading pair first', () {
    final b = row([1, 1, 1, 1]);
    final r = b.move(Dir.left);
    expect(firstRow(b), [2, 2, 0, 0]);
    expect(r.gained, 8);
    expect(r.born.length, 2);
  });

  test('a fresh cuddle does not cuddle again in the same move', () {
    final b = row([2, 1, 1, 0]);
    b.move(Dir.left);
    expect(firstRow(b), [2, 2, 0, 0]);
  });

  test('sliding right packs toward the right edge', () {
    final b = row([3, 0, 3, 2]);
    b.move(Dir.right);
    expect(firstRow(b), [0, 0, 4, 2]);
  });

  test('dango treat grows any pup one size, treats never pair up', () {
    final b = row([treat, 5, 0, 0]);
    b.move(Dir.left);
    expect(firstRow(b), [6, 0, 0, 0]);
    final c = row([treat, treat, 0, 0]);
    expect(c.move(Dir.left).moved, false);
  });

  test('no-op swipe reports no move', () {
    final b = row([1, 2, 3, 4]);
    expect(b.move(Dir.left).moved, false);
  });

  test('canMove spots a full board with a pair, and a stuck one', () {
    final full = Board(2)
      ..add(1, 0)
      ..add(2, 1)
      ..add(3, 2)
      ..add(4, 3);
    expect(full.canMove(), false);
    full.tiles[3].tier = 2; // 2 above it
    expect(full.canMove(), true);
  });

  test('vertical moves', () {
    final b = Board(3)
      ..add(1, 0)
      ..add(1, 6);
    b.move(Dir.down);
    expect(b.at(6)?.tier, 2);
    expect(b.tiles.length, 1);
  });

  test('seeded arrivals are the same for everyone (daily walk)', () {
    List<String> play(int seed) {
      final rng = Rng(seed);
      final b = Board(4);
      final out = <String>[];
      for (var k = 0; k < 40; k++) {
        final t = b.spawn(rng);
        if (t == null) break;
        out.add('${t.tier}@${t.pos}');
        b.move(Dir.values[k % 4]);
      }
      return out;
    }

    expect(play(20261211), play(20261211));
    expect(play(20261211), isNot(play(20261212)));
  });

  test('mulberry32 matches the reference sequence', () {
    // First outputs of mulberry32(1) from the common JavaScript implementation.
    final r = Rng(1);
    expect((r() * 4294967296).round(), 2693262067);
  });

  test('zoomies keep every pup and use distinct spots', () {
    final rng = Rng(5);
    final b = Board(4);
    for (var k = 0; k < 10; k++) {
      b.spawn(rng);
    }
    final tiers = [for (final t in b.tiles) t.tier]..sort();
    b.shuffle(rng);
    expect(({for (final t in b.tiles) t.pos}).length, 10);
    expect([for (final t in b.tiles) t.tier]..sort(), tiers);
  });

  test('a long random game never breaks the rules', () {
    final rng = Rng(42);
    final b = Board(4);
    b.spawn(rng);
    b.spawn(rng);
    var moves = 0;
    while (b.canMove() && moves < 5000) {
      final d = Dir.values[(rng() * 4).floor()];
      if (b.move(d).moved) {
        b.spawn(rng);
        moves++;
      }
      expect(({for (final t in b.tiles) t.pos}).length, b.tiles.length);
      expect(b.tiles.where((t) => t.isTreat).length, lessThanOrEqualTo(2));
    }
    expect(moves, greaterThan(50));
  });
}
