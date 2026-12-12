import 'dart:math' as math;

import 'package:flutter/foundation.dart' show kIsWeb, visibleForTesting;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:url_launcher/url_launcher.dart';

import '../art.dart';
import '../engine.dart';
import '../game.dart';
import 'board.dart';
import 'sheets.dart';
import 'theme.dart';
import 'widgets.dart';

/// The "All games" link back to cyborgshadow.com shows only in the web version.
/// Tests flip this to check the layout with it.
@visibleForTesting
bool showAllGames = kIsWeb;

void openAllGames() => launchUrl(Uri.parse('https://cyborgshadow.com/'), webOnlyWindowName: '_self');

class Home extends StatefulWidget {
  final Game g;
  const Home(this.g, {super.key});
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> with WidgetsBindingObserver {
  Game get g => widget.g;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    g.addListener(_changed);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    g.removeListener(_changed);
    super.dispose();
  }

  void _changed() => setState(() {});

  /// Back to the title screen. The current picnic stays saved; Play picks it up again.
  void _toMenu() {
    g.click();
    g.save();
    g.open(Sheet.start);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) => g.lifecycle(state == AppLifecycleState.resumed);

  KeyEventResult _key(FocusNode _, KeyEvent e) {
    if (e is! KeyDownEvent) return KeyEventResult.ignored;
    final k = e.logicalKey;
    if (k == LogicalKeyboardKey.escape) {
      if (g.sheet == Sheet.start) {
        g.playPressed();
      } else if (g.sheet == Sheet.none) {
        _toMenu();
      } else if (g.sheet != Sheet.none && g.sheet != Sheet.over) {
        g.close();
      }
      return KeyEventResult.handled;
    }
    if (g.sheet != Sheet.none) return KeyEventResult.ignored;
    final dir = {
      LogicalKeyboardKey.arrowUp: Dir.up,
      LogicalKeyboardKey.keyW: Dir.up,
      LogicalKeyboardKey.arrowDown: Dir.down,
      LogicalKeyboardKey.keyS: Dir.down,
      LogicalKeyboardKey.arrowLeft: Dir.left,
      LogicalKeyboardKey.keyA: Dir.left,
      LogicalKeyboardKey.arrowRight: Dir.right,
      LogicalKeyboardKey.keyD: Dir.right,
    }[k];
    if (dir != null) {
      g.swipe(dir);
      return KeyEventResult.handled;
    }
    if (k == LogicalKeyboardKey.keyZ) {
      g.undo();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final mq = MediaQuery.of(context);
    final w = mq.size.width, h = mq.size.height;
    final narrow = w < 860;
    final landscapeShort = w <= 1100 && h <= 520 && w > h;
    final wide = !narrow || landscapeShort;
    final pad = mq.padding;
    final edge = narrow ? 8.0 : 16.0;
    final headerH = narrow ? 44.0 : 48.0;
    final top = math.max(narrow ? 8.0 : 12.0, pad.top);
    final hh = top + headerH;
    final s = g.run;

    // Top-left way back: "Menu" while playing, "All games" (web only) on the title screen.
    final Widget? back = g.sheet == Sheet.start
        ? (showAllGames
            ? BackPill('All games', label: 'Back to all games on cyborgshadow.com', onTap: () {
                g.click();
                openAllGames();
              })
            : null)
        : BackPill('Menu', label: 'Back to menu', onTap: _toMenu);

    final header = Padding(
      padding: EdgeInsets.fromLTRB(math.max(edge, pad.left), top, math.max(edge, pad.right), 0),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1060),
          child: SizedBox(
            height: headerH,
            child: Row(children: [
              if (back != null) ...[back, SizedBox(width: narrow ? 8 : 12)],
              if (back == null || w > 420) ...[PupArt(10, size: narrow ? 36 : 48), const SizedBox(width: 10)],
              Expanded(
                child: Text('Mochi Merge',
                    // The name is a logo: it grows a little with system text, not all the way.
                    textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.15),
                    maxLines: 1,
                    overflow: TextOverflow.fade,
                    softWrap: false,
                    style: fredoka(narrow ? (w <= 360 ? 24 : 26) : 40, p.ink, height: 1.05).copyWith(letterSpacing: -0.5)),
              ),
              IcoBtn(g.soundOn ? 'soundOn' : 'soundOff',
                  label: g.soundOn ? 'Mute sound' : 'Turn sound on', size: narrow ? 40 : 44, onTap: g.toggleSound),
              const SizedBox(width: 10),
              IcoBtn('menu', label: g.sheet == Sheet.drawer ? 'Close menu' : 'Open menu', size: narrow ? 40 : 44, onTap: () {
                g.click();
                g.sheet == Sheet.drawer ? g.close() : g.open(Sheet.drawer);
              }),
            ]),
          ),
        ),
      ),
    );

    Widget chips() {
      if (s == null) return const SizedBox();
      final tiny = w <= 420;
      return Wrap(spacing: tiny ? 6 : 8, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
        Pill(dark: true, child: Text(modeName(s.mode))),
        Semantics(label: 'Score ${s.score}', excludeSemantics: true, child: Pill(child: Text('Score ${s.score}'))),
        Semantics(label: 'Best ${g.bestScore}', excludeSemantics: true, child: Pill(child: Text('Best ${g.bestScore}'))),
        if (s.mode == Mode.daily)
          Pill(child: Text(g.dailyDone == s.date ? 'Walk done!' : 'Goal: ${pups[dailyGoal].name}')),
      ]);
    }

    final talk = Row(children: [
      Bouncy(
        pulse: g.mascotPulse,
        shake: g.mascotBad,
        child: PupArt(g.mascot, size: narrow ? 38 : 52),
      ),
      const SizedBox(width: 10),
      Expanded(
        child: CustomPaint(
          painter: _BubbleTail(p.surf),
          child: Container(
            padding: EdgeInsets.symmetric(horizontal: narrow ? 10 : 12, vertical: narrow ? 6 : 8),
            decoration: BoxDecoration(color: p.surf, borderRadius: BorderRadius.circular(16)),
            constraints: const BoxConstraints(minHeight: 24),
            child: Semantics(
              liveRegion: true,
              child: Text(g.msg, style: nunito(narrow ? 14 : 15, p.ink, weight: 700, height: 1.3)),
            ),
          ),
        ),
      ),
    ]);

    // Button labels grow with system text up to 1.4x, and drop their icons when the
    // words need the room (narrow phones, big text, the landscape side column).
    final tools = MediaQuery.withClampedTextScaling(maxScaleFactor: 1.4, child: LayoutBuilder(builder: (context, box) {
      final compactTools = box.maxWidth / MediaQuery.textScalerOf(context).scale(1) < 330;
      return Row(children: [
      Expanded(flex: 4, child: _Tool('undo', 'Undo', g.undo, compact: compactTools)),
      SizedBox(width: w <= 360 ? 6 : 8),
      Expanded(flex: 4, child: _Tool('nap', 'Nap', g.napPressed, count: s?.naps ?? 0, on: g.picking, compact: compactTools)),
      SizedBox(width: w <= 360 ? 6 : 8),
      Expanded(flex: 5, child: _Tool('zoom', 'Zoomies', g.zoomies, count: s?.zooms ?? 0, compact: compactTools)),
      ]);
    }));

    final boardArea = s == null ? const SizedBox() : BoardView(g);

    Widget main;
    if (!wide) {
      main = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        chips(),
        const SizedBox(height: 8),
        Expanded(child: boardArea),
        const SizedBox(height: 8),
        talk,
        const SizedBox(height: 8),
        tools,
      ]);
    } else {
      main = Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            chips(),
            const SizedBox(height: 8),
            Expanded(child: boardArea),
          ]),
        ),
        SizedBox(width: landscapeShort ? 16 : 28),
        SizedBox(
          width: landscapeShort ? math.min(320, math.max(220, w * .32)) : 320,
          child: Column(
            mainAxisAlignment: landscapeShort ? MainAxisAlignment.end : MainAxisAlignment.start,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!landscapeShort) const SizedBox(height: 42),
              talk,
              const SizedBox(height: 12),
              tools,
            ],
          ),
        ),
      ]);
    }

    final content = Padding(
      padding: EdgeInsets.fromLTRB(math.max(edge, pad.left), hh + (narrow ? 4 : 10), math.max(edge, pad.right),
          math.max(narrow ? 8 : 16, pad.bottom)),
      child: Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 1060), child: main)),
    );

    final Widget? sheetBody = switch (g.sheet) {
      Sheet.start => startSheet(context, g),
      Sheet.newGame => newGameSheet(context, g),
      Sheet.how => howSheet(context, g),
      Sheet.pupdex => pupdexSheet(context, g),
      Sheet.stats => statsSheet(context, g),
      Sheet.over => overSheet(context, g),
      Sheet.drawer || Sheet.none => null,
    };

    final overlay = g.sheet == Sheet.none
        ? null
        : Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: g.sheet == Sheet.drawer ? g.close : null,
              child: Container(
                color: const Color(0x8C1C0F33),
                padding: g.sheet == Sheet.drawer
                    ? EdgeInsets.only(top: hh)
                    : EdgeInsets.fromLTRB(16 + pad.left, hh + 10, 16 + pad.right, 16 + pad.bottom),
                alignment: g.sheet == Sheet.drawer
                    ? Alignment.topRight
                    : h >= 700
                        ? Alignment.center
                        : Alignment.topCenter,
                child: GestureDetector(
                  onTap: () {},
                  child: g.sheet == Sheet.drawer
                      ? _SlideIn(child: DrawerPanel(g))
                      : _FadeUp(key: ValueKey(g.sheet), child: sheetBody!),
                ),
              ),
            ),
          );

    return PopScope(
      canPop: g.sheet == Sheet.none || g.sheet == Sheet.start,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && g.sheet != Sheet.over) g.close();
      },
      child: Focus(
        autofocus: true,
        onKeyEvent: _key,
        child: ColoredBox(
          color: p.bg,
          child: Stack(children: [
            Positioned.fill(child: _Sky(color: p.cloud)),
            Positioned.fill(child: content),
            if (g.confettiPulse > 0 && s != null)
              Positioned.fill(child: _Confetti(key: ValueKey(g.confettiPulse), top: s.top)),
            ?overlay,
            Positioned(left: 0, right: 0, top: 0, child: header),
            if (g.friend != null && g.sheet == Sheet.none)
              Positioned.fill(
                child: Center(
                  child: IgnorePointer(
                    child: _FadeUp(key: ValueKey('friend${g.friendPulse}'), child: FriendCard(g.friend!, onTap: g.dismissFriend)),
                  ),
                ),
              ),
          ]),
        ),
      ),
    );
  }
}

class _Tool extends StatelessWidget {
  final String icon, label;
  final VoidCallback onTap;
  final int? count;
  final bool on, compact;
  const _Tool(this.icon, this.label, this.onTap, {this.count, this.on = false, this.compact = false});
  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final ink = on ? const Color(0xFFFFFFFF) : p.ink;
    return Press(
      onTap: onTap,
      color: on ? accent : p.surf,
      shadow: p.line,
      minHeight: 46,
      selected: on,
      label: count == null ? label : '$label, $count left',
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
      child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        if (!compact) ...[
          LineIcon(icon, color: ink, size: 20, stroke: 2.6),
          const SizedBox(width: 5),
        ],
        Flexible(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, softWrap: false, style: fredoka(16, ink))),
        if (count != null) ...[
          const SizedBox(width: 5),
          Container(
            constraints: const BoxConstraints(minWidth: 22),
            padding: const EdgeInsets.symmetric(horizontal: 5),
            decoration: BoxDecoration(color: on ? const Color(0xFFFFFFFF) : p.ink, borderRadius: BorderRadius.circular(99)),
            child: Text('$count', textAlign: TextAlign.center, style: fredoka(14, on ? accent : p.bg, height: 1.4)),
          ),
        ],
      ]),
    );
  }
}

class _BubbleTail extends CustomPainter {
  final Color c;
  _BubbleTail(this.c);
  @override
  void paint(Canvas canvas, Size size) {
    final y = size.height / 2;
    canvas.drawPath(
        Path()
          ..moveTo(0, y - 7)
          ..lineTo(-7, y)
          ..lineTo(0, y + 7)
          ..close(),
        Paint()..color = c);
  }

  @override
  bool shouldRepaint(covariant _BubbleTail old) => old.c != c;
}

class _SlideIn extends StatefulWidget {
  final Widget child;
  const _SlideIn({required this.child});
  @override
  State<_SlideIn> createState() => _SlideInState();
}

class _SlideInState extends State<_SlideIn> with SingleTickerProviderStateMixin {
  late final c = AnimationController(vsync: this, duration: const Duration(milliseconds: 220))..forward();
  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SlideTransition(
        position: Tween(begin: const Offset(1, 0), end: Offset.zero).animate(CurvedAnimation(parent: c, curve: Curves.easeOut)),
        child: widget.child,
      );
}

class _FadeUp extends StatefulWidget {
  final Widget child;
  const _FadeUp({super.key, required this.child});
  @override
  State<_FadeUp> createState() => _FadeUpState();
}

class _FadeUpState extends State<_FadeUp> with SingleTickerProviderStateMixin {
  late final c = AnimationController(vsync: this, duration: const Duration(milliseconds: 180))..forward();
  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
        opacity: c,
        child: SlideTransition(
          position: Tween(begin: const Offset(0, .04), end: Offset.zero).animate(c),
          child: widget.child,
        ),
      );
}

/// Clouds drifting across the background.
class _Sky extends StatefulWidget {
  final Color color;
  const _Sky({required this.color});
  @override
  State<_Sky> createState() => _SkyState();
}

class _SkyState extends State<_Sky> with SingleTickerProviderStateMixin {
  late final c = AnimationController(vsync: this, duration: const Duration(seconds: 600))..repeat();
  final rnd = math.Random();
  late final clouds = List.generate(6, (k) {
    final dur = 70 + rnd.nextDouble() * 60;
    return (y: 6 + k * 13 + rnd.nextDouble() * 6, size: k.isOdd ? 60.0 : 110.0, dur: dur, off: rnd.nextDouble());
  });
  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return const SizedBox();
    return IgnorePointer(
      child: LayoutBuilder(builder: (context, box) {
        return AnimatedBuilder(
          animation: c,
          builder: (_, _) {
            final secs = c.value * 600;
            return Stack(children: [
              for (final cl in clouds)
                Positioned(
                  top: box.maxHeight * cl.y / 100,
                  left: -160 + ((secs / cl.dur + cl.off) % 1) * (box.maxWidth + 200),
                  child: SvgPicture.string(cloudSvg,
                      width: cl.size, colorFilter: ColorFilter.mode(widget.color, BlendMode.srcIn)),
                ),
            ]);
          },
        );
      }),
    );
  }
}

/// Pups raining down after a big cuddle.
class _Confetti extends StatefulWidget {
  final int top;
  const _Confetti({super.key, required this.top});
  @override
  State<_Confetti> createState() => _ConfettiState();
}

class _ConfettiState extends State<_Confetti> with SingleTickerProviderStateMixin {
  late final c = AnimationController(vsync: this, duration: const Duration(milliseconds: 3800))..forward();
  final rnd = math.Random();
  late final bits = List.generate(16, (k) {
    return (x: rnd.nextDouble() * .96, dur: 1.8 + rnd.nextDouble() * 1.2, delay: rnd.nextDouble() * .7, size: 28 + rnd.nextDouble() * 30, sh: 1 + rnd.nextInt(math.max(1, math.min(topTier, widget.top))));
  });
  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return const SizedBox();
    return IgnorePointer(
      child: LayoutBuilder(builder: (context, box) {
        return AnimatedBuilder(
          animation: c,
          builder: (_, _) {
            final secs = c.value * 3.8;
            return Stack(children: [
              for (final b in bits)
                if (secs > b.delay)
                  Positioned(
                    left: box.maxWidth * b.x,
                    top: -60 + math.min(1, (secs - b.delay) / b.dur) * (box.maxHeight + 120),
                    child: Transform.rotate(
                      angle: math.min(1, (secs - b.delay) / b.dur) * 3 * math.pi,
                      child: PupArt(b.sh, size: b.size),
                    ),
                  ),
            ]);
          },
        );
      }),
    );
  }
}
