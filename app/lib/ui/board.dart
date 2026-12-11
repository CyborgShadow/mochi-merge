import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../art.dart';
import '../engine.dart';
import '../game.dart';
import 'theme.dart';

/// The picnic blanket: swipe anywhere on it to slide every pup.
class BoardView extends StatefulWidget {
  final Game g;
  const BoardView(this.g, {super.key});
  @override
  State<BoardView> createState() => _BoardViewState();
}

class _BoardViewState extends State<BoardView> {
  Offset drag = Offset.zero;
  bool fired = false;
  int seenShuffle = 0;

  void _fire(Offset d) {
    if (fired || d.distance < 22) return;
    fired = true;
    widget.g.swipe(d.dx.abs() > d.dy.abs() ? (d.dx > 0 ? Dir.right : Dir.left) : (d.dy > 0 ? Dir.down : Dir.up));
  }

  @override
  Widget build(BuildContext context) {
    final g = widget.g;
    final r = g.run!;
    final n = r.n;
    final p = Pal.of(context);
    final dark = p == Pal.dark;
    final still = MediaQuery.disableAnimationsOf(context);
    final zoomies = g.shufflePulse != seenShuffle;
    seenShuffle = g.shufflePulse;
    final slide = still ? Duration.zero : Duration(milliseconds: zoomies ? 420 : 110);

    return LayoutBuilder(builder: (context, box) {
      final side = math.min(box.maxWidth, box.maxHeight);
      final inner = side - 8;
      final gap = inner * (n == 5 ? .022 : .028);
      final cell = (inner - gap * (n + 1)) / n;
      Offset at(int pos) => Offset(gap + (pos % n) * (cell + gap), gap + (pos ~/ n) * (cell + gap));

      Widget place(int key, int tier, int pos, {bool born = false, bool fresh = false, bool ghost = false}) {
        final o = at(pos);
        return AnimatedPositioned(
          key: ValueKey(key),
          duration: slide,
          curve: zoomies ? Curves.easeInOutBack : Curves.easeOut,
          left: o.dx,
          top: o.dy,
          width: cell,
          height: cell,
          child: TileView(tier: tier, born: born, fresh: fresh, picking: g.picking && !ghost, still: still),
        );
      }

      final names = <String>[];
      for (var row = 0; row < n; row++) {
        final cells = <String>[];
        for (var c = 0; c < n; c++) {
          final t = r.b.at(row * n + c);
          cells.add(t == null ? 'empty' : t.isTreat ? 'dango treat' : pupFor(t.tier).name);
        }
        names.add('Row ${row + 1}: ${cells.join(', ')}');
      }

      return Center(
        child: Semantics(
          label: 'Picnic blanket. Swipe or use the arrow keys to slide the pups. ${names.join('. ')}',
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onPanStart: (_) {
              drag = Offset.zero;
              fired = false;
            },
            onPanUpdate: (d) {
              drag += d.delta;
              _fire(drag);
            },
            onPanEnd: (d) {
              if (!fired && d.velocity.pixelsPerSecond.distance > 300) _fire(d.velocity.pixelsPerSecond);
            },
            onTapUp: (d) {
              final x = d.localPosition.dx - 4, y = d.localPosition.dy - 4;
              final c = ((x - gap / 2) / (cell + gap)).floor(), row = ((y - gap / 2) / (cell + gap)).floor();
              if (c >= 0 && c < n && row >= 0 && row < n) g.tapCell(row * n + c);
            },
            child: SizedBox(
              width: side,
              height: side,
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: p.line,
                  borderRadius: BorderRadius.circular(side * .05),
                  boxShadow: [BoxShadow(color: p.line, offset: const Offset(0, 6))],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(side * .05 - 4),
                  child: Stack(clipBehavior: Clip.none, children: [
                    Positioned.fill(child: CustomPaint(painter: _Gingham(dark))),
                    for (var pos = 0; pos < n * n; pos++)
                      Positioned(
                        left: at(pos).dx,
                        top: at(pos).dy,
                        width: cell,
                        height: cell,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: dark ? const Color(0x33FFF1E0) : const Color(0x8CFFFFFF),
                            borderRadius: BorderRadius.circular(cell * .26),
                          ),
                        ),
                      ),
                    for (final gh in g.ghosts) place(gh.id, gh.tier, gh.pos, ghost: true),
                    for (final t in r.b.tiles)
                      place(t.id, t.tier, t.pos, born: g.born.contains(t.id), fresh: g.fresh.contains(t.id)),
                  ]),
                ),
              ),
            ),
          ),
        ),
      );
    });
  }
}

/// Red-and-white (or plum, at night) picnic blanket check.
class _Gingham extends CustomPainter {
  final bool dark;
  _Gingham(this.dark);
  @override
  void paint(Canvas canvas, Size size) {
    final base = dark ? const Color(0xFF3A2160) : const Color(0xFFFFF4F7);
    final stripe = dark ? const Color(0x33FF4F8B) : const Color(0x40FF4F8B);
    canvas.drawRect(Offset.zero & size, Paint()..color = base);
    final w = size.width / 10;
    final paint = Paint()..color = stripe;
    for (var k = 0; k < 10; k += 2) {
      canvas.drawRect(Rect.fromLTWH(k * w, 0, w, size.height), paint);
      canvas.drawRect(Rect.fromLTWH(0, k * w, size.width, w), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _Gingham old) => old.dark != dark;
}

class TileView extends StatefulWidget {
  final int tier;
  final bool born, fresh, picking, still;
  const TileView({super.key, required this.tier, this.born = false, this.fresh = false, this.picking = false, this.still = false});
  @override
  State<TileView> createState() => _TileViewState();
}

class _TileViewState extends State<TileView> with TickerProviderStateMixin {
  late final pop = AnimationController(vsync: this, duration: const Duration(milliseconds: 300));
  late final wiggle = AnimationController(vsync: this, duration: const Duration(milliseconds: 700));
  late bool appear = widget.fresh;

  @override
  void initState() {
    super.initState();
    if (widget.still) {
      pop.value = 1;
    } else if (widget.born || widget.fresh) {
      Future.delayed(Duration(milliseconds: widget.fresh ? 120 : 80), () {
        if (mounted) pop.forward(from: 0);
      });
    } else {
      pop.value = 1;
    }
    if (widget.picking && !widget.still) wiggle.repeat();
  }

  @override
  void didUpdateWidget(covariant TileView old) {
    super.didUpdateWidget(old);
    if (widget.picking && !widget.still && !wiggle.isAnimating) wiggle.repeat();
    if (!widget.picking && wiggle.isAnimating) {
      wiggle.stop();
      wiggle.value = 0;
    }
  }

  @override
  void dispose() {
    pop.dispose();
    wiggle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tier = widget.tier;
    final color = tileColor(tier);
    final dark = HSLColor.fromColor(color).withLightness((HSLColor.fromColor(color).lightness * .72).clamp(0, 1)).toColor();
    final extra = tier > topTier ? tier - topTier : 0;
    return LayoutBuilder(builder: (context, box) {
      final s = box.maxWidth;
      final face = Container(
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(s * .26),
          boxShadow: [BoxShadow(color: dark, offset: Offset(0, s * .05))],
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color.lerp(color, const Color(0xFFFFFFFF), .28)!, color],
          ),
        ),
        child: Stack(children: [
          Positioned.fill(child: Padding(padding: EdgeInsets.all(s * .04), child: PupArt(tier))),
          if (extra > 0)
            Positioned(
              right: s * .04,
              top: s * .04,
              child: Container(
                padding: EdgeInsets.symmetric(horizontal: s * .06, vertical: s * .01),
                decoration: BoxDecoration(color: plum, borderRadius: BorderRadius.circular(99)),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  SvgPicture.string(starSvg, width: s * .14, height: s * .14, excludeFromSemantics: true),
                  Text('$extra', textScaler: TextScaler.noScaling, style: fredoka(s * .16, const Color(0xFFFFD23F))),
                ]),
              ),
            ),
        ]),
      );
      return AnimatedBuilder(
        animation: Listenable.merge([pop, wiggle]),
        child: face,
        builder: (_, child) {
          final t = pop.value;
          double sc;
          if (widget.born) {
            sc = t < .5 ? .7 + .5 * Curves.easeOut.transform(t * 2) : 1.2 - .2 * Curves.easeIn.transform((t - .5) * 2);
          } else {
            sc = Curves.easeOutBack.transform(t);
          }
          final w = wiggle.isAnimating ? math.sin(wiggle.value * math.pi * 2) * .06 : 0.0;
          return Transform.rotate(angle: w, child: Transform.scale(scale: sc, child: child));
        },
      );
    });
  }
}
