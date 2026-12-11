import 'package:flutter/widgets.dart';
import 'package:url_launcher/url_launcher.dart';

import '../art.dart';
import '../engine.dart' show treat;
import '../game.dart';
import 'theme.dart';
import 'widgets.dart';

const siteUrl = 'https://cyborgshadow.com/';

void openLink(String page) => launchUrl(Uri.parse('$siteUrl$page'), mode: LaunchMode.externalApplication);

/// Card that holds a pop-up's content; scrolls when the text is large.
class SheetCard extends StatelessWidget {
  final List<Widget> children;
  final bool center;
  const SheetCard({super.key, required this.children, this.center = false});
  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final w = MediaQuery.sizeOf(context).width;
    final small = w <= 600;
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 480),
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        decoration: BoxDecoration(
          color: p.panel,
          border: Border.all(color: p.line, width: 4),
          borderRadius: BorderRadius.circular(small ? 18 : 22),
          boxShadow: [BoxShadow(color: p.line, offset: const Offset(0, 8))],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(small ? 14 : 18),
          child: SingleChildScrollView(
            padding: EdgeInsets.all(small ? 16 : 20),
            child: Column(
              crossAxisAlignment: center ? CrossAxisAlignment.center : CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var k = 0; k < children.length; k++) ...[
                  if (k > 0) const SizedBox(height: 14),
                  children[k],
                ]
              ],
            ),
          ),
        ),
      ),
    );
  }
}

Widget h2(BuildContext c, String t, {TextAlign align = TextAlign.start}) {
  final small = MediaQuery.sizeOf(c).width <= 600;
  return Semantics(
    header: true,
    child: Text(t, textAlign: align, style: fredoka(small ? 24 : 28, Pal.of(c).ink)),
  );
}

Widget body(BuildContext c, String t, {TextAlign align = TextAlign.start}) =>
    Text(t, textAlign: align, style: nunito(16, Pal.of(c).soft, weight: 700));

/// Big menu choice with a pup on the left.
class BigBtn extends StatelessWidget {
  final int pup;
  final String title, sub;
  final bool hot;
  final VoidCallback onTap;
  const BigBtn({super.key, required this.pup, required this.title, required this.sub, this.hot = false, required this.onTap});
  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    return Press(
      onTap: onTap,
      color: hot ? accent : p.surf,
      shadow: p.line,
      radius: 16,
      minHeight: 64,
      label: title,
      padding: const EdgeInsets.fromLTRB(12, 10, 14, 10),
      child: Row(children: [
        PupArt(pup, size: 44),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: fredoka(19, hot ? const Color(0xFFFFFFFF) : p.ink)),
            Text(sub, style: nunito(14, hot ? const Color(0xFFFFE3EE) : p.soft, weight: 700, height: 1.3)),
          ]),
        ),
      ]),
    );
  }
}

Widget startSheet(BuildContext context, Game g) {
  final p = Pal.of(context);
  final small = MediaQuery.sizeOf(context).width <= 600;
  return SheetCard(center: true, children: [
    Row(mainAxisAlignment: MainAxisAlignment.center, children: [
      Bob(1, size: small ? 52 : 64, phase: .5),
      Bob(10, size: small ? 96 : 120),
      Bob(5, size: small ? 64 : 80, phase: .25),
    ]),
    Semantics(
      header: true,
      child: Text('Mochi Merge', textAlign: TextAlign.center, style: fredoka(small ? 38 : 46, p.ink, height: 1)),
    ),
    body(context, 'Slide the pups. Two of a kind cuddle into a bigger, fluffier friend. How fluffy can your picnic get?',
        align: TextAlign.center),
    SizedBox(width: double.infinity, child: Btn('Play', hot: true, fontSize: 22, minHeight: 56, onTap: g.playPressed)),
    Text('No ads. No tracking. Just pups.', textAlign: TextAlign.center, style: nunito(14, p.soft, weight: 700)),
  ]);
}

Widget newGameSheet(BuildContext context, Game g) {
  final today = g.runs[Mode.daily]?.date == todayKey();
  final dailyWon = g.dailyDone == todayKey();
  return SheetCard(children: [
    h2(context, 'New picnic'),
    BigBtn(
        pup: 4,
        title: 'Cozy 5×5',
        sub: 'Roomy blanket. Relaxed and gentle.',
        hot: g.mode == Mode.cozy,
        onTap: () => g.newGame(Mode.cozy)),
    BigBtn(
        pup: 7,
        title: 'Snug 4×4',
        sub: 'Tight squeeze. A real brain teaser.',
        hot: g.mode == Mode.classic,
        onTap: () => g.newGame(Mode.classic)),
    BigBtn(
        pup: dailyGoal,
        title: 'Daily walk',
        sub: dailyWon
            ? 'Done today! Streak: ${g.streak}. Keep playing for a high score.'
            : today
                ? 'Pick up where you left off. Bring ${pups[dailyGoal].name} to the picnic.'
                : 'Same pups for everyone today, on a 4×4 blanket. Bring ${pups[dailyGoal].name} to the picnic.',
        hot: g.mode == Mode.daily,
        onTap: () => g.newGame(Mode.daily)),
    Btn('Keep playing', onTap: () {
      g.click();
      g.close();
    }),
  ]);
}

Widget howSheet(BuildContext context, Game g) {
  final p = Pal.of(context);
  Widget row(Widget icon, String title, String text) => Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(width: 48, child: Center(child: icon)),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: fredoka(18, p.ink)),
            Text(text, style: nunito(15, p.soft, weight: 700, height: 1.35)),
          ]),
        ),
      ]);
  return SheetCard(children: [
    h2(context, 'How to play'),
    row(const PupArt(1, size: 44), 'Swipe to slide',
        'Every pup slides as far as it can in the direction you swipe. Arrow keys work too. A new little pup arrives after each slide.'),
    row(const PupArt(2, size: 44), 'Cuddle to grow',
        'When two of the same pup bump together, they cuddle into one bigger, fluffier pup. Grow all the way to Grand Mochi!'),
    row(const PupArt(treat, size: 44), 'Dango treats',
        'Now and then a dango treat shows up. Slide it into any pup and that pup grows one size.'),
    row(LineIcon('nap', color: p.ink, size: 30), 'Nap',
        'Tap Nap, then tap a pup to tuck it in. It leaves the blanket to make room.'),
    row(LineIcon('zoom', color: p.ink, size: 30), 'Zoomies',
        'Everyone runs around and lands in a new spot. Handy when you\'re stuck.'),
    row(LineIcon('undo', color: p.ink, size: 30), 'Undo',
        'Rewinds your last move. Free, as often as you like, one step at a time.'),
    body(context, 'You start with one Nap and one Zoomies. Grow Hana or bigger to earn more.'),
    Btn('Got it', hot: true, onTap: () {
      g.click();
      g.close();
    }),
  ]);
}

Widget pupdexSheet(BuildContext context, Game g) {
  final p = Pal.of(context);
  return SheetCard(children: [
    h2(context, 'Pupdex'),
    body(context, 'You\'ve met ${g.met.clamp(0, topTier)} of $topTier pups.'),
    for (var t = 1; t <= topTier; t++)
      Semantics(
        label: t <= g.met ? '${pups[t].name}. ${pups[t].blurb}' : 'Not met yet',
        excludeSemantics: true,
        child: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(color: p.surf, borderRadius: BorderRadius.circular(14)),
          child: Row(children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                  color: t <= g.met ? tileColor(t) : p.soft.withValues(alpha: .2), borderRadius: BorderRadius.circular(14)),
              child: t <= g.met
                  ? PupArt(t)
                  : Center(child: Text('?', style: fredoka(28, p.soft))),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(t <= g.met ? pups[t].name : 'Size $t', style: fredoka(18, p.ink)),
                Text(t <= g.met ? pups[t].blurb : 'Keep cuddling to meet this pup.',
                    style: nunito(14, p.soft, weight: 700, height: 1.3)),
              ]),
            ),
          ]),
        ),
      ),
    Btn('Close', onTap: () {
      g.click();
      g.close();
    }),
  ]);
}

Widget statsSheet(BuildContext context, Game g) {
  final p = Pal.of(context);
  String tier(String m) {
    final t = g.bestTier[m] ?? 0;
    return t == 0 ? 'none yet' : pupFor(t).name;
  }

  Widget line(String a, String b) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: Text(a, style: nunito(16, p.soft, weight: 700))),
          const SizedBox(width: 10),
          Flexible(child: Text(b, textAlign: TextAlign.end, style: nunito(16, p.ink, weight: 800))),
        ]),
      );
  return SheetCard(children: [
    h2(context, 'Stats'),
    Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      line('Best Cozy score', '${g.best['cozy'] ?? 0}'),
      line('Biggest Cozy pup', tier('cozy')),
      line('Best Snug score', '${g.best['classic'] ?? 0}'),
      line('Biggest Snug pup', tier('classic')),
      line('Daily walks done', '${g.walks}'),
      line('Daily streak', '${g.streak}'),
      line('Picnics started', '${g.stats.games}'),
      line('Cuddles', '${g.stats.merges}'),
      line('Treats eaten', '${g.stats.treats}'),
      line('Naps and Zoomies', '${g.stats.naps + g.stats.zoomies}'),
    ]),
    body(context, 'Your progress stays on this device. Nothing is sent anywhere.'),
    Btn('Close', onTap: () {
      g.click();
      g.close();
    }),
  ]);
}

Widget overSheet(BuildContext context, Game g) {
  final r = g.run!;
  final p = Pal.of(context);
  final daily = r.mode == Mode.daily;
  return SheetCard(center: true, children: [
    PupArt(r.top < 1 ? 1 : r.top, size: 110),
    h2(context, 'All tuckered out', align: TextAlign.center),
    body(
        context,
        'Your biggest pup was ${pupFor(r.top < 1 ? 1 : r.top).name}. '
        'Score: ${r.score}${r.score >= g.bestScore && r.score > 0 ? ' (a new best!)' : ''}.',
        align: TextAlign.center),
    if (daily)
      Text(g.dailyDone == r.date ? 'Daily walk done! Streak: ${g.streak}.' : 'Today\'s walk ended early. Undo and try another path?',
          textAlign: TextAlign.center, style: nunito(15, p.ink, weight: 800)),
    SizedBox(
      width: double.infinity,
      child: Btn(daily ? 'New Cozy picnic' : 'New picnic', hot: true, onTap: () => g.newGame(daily ? Mode.cozy : r.mode)),
    ),
    SizedBox(width: double.infinity, child: Btn('Undo last move', onTap: g.undo)),
  ]);
}

/// Right-hand menu drawer.
class DrawerPanel extends StatelessWidget {
  final Game g;
  const DrawerPanel(this.g, {super.key});
  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final pad = MediaQuery.paddingOf(context);
    Widget item(String icon, String text, VoidCallback onTap) => Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Press(
            onTap: () {
              g.click();
              onTap();
            },
            color: p.surf,
            shadow: p.line,
            label: text,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(children: [
              LineIcon(icon, color: p.ink, size: 22),
              const SizedBox(width: 12),
              Expanded(child: Text(text, style: fredoka(18, p.ink))),
            ]),
          ),
        );
    return Container(
      width: 340,
      constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * .9),
      decoration: BoxDecoration(
        color: p.panel,
        border: Border(left: BorderSide(color: p.line, width: 4), top: BorderSide(color: p.line, width: 4)),
        borderRadius: const BorderRadius.only(topLeft: Radius.circular(22)),
      ),
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(16, 16, 16 + pad.right, 16 + pad.bottom),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          item('grid', 'New picnic', () => g.open(Sheet.newGame)),
          item('sun', 'Daily walk', () => g.newGame(Mode.daily)),
          item('book', 'Pupdex', () => g.open(Sheet.pupdex)),
          item('stats', 'Stats', () => g.open(Sheet.stats)),
          item('help', 'How to play', () => g.open(Sheet.how)),
          const SizedBox(height: 8),
          Toggle('Music', 'A breezy picnic tune', value: g.o.music, onChanged: (v) => g.setOption('music', v)),
          const SizedBox(height: 8),
          Toggle('Sound effects', 'Pops, paws and happy arfs', value: g.o.sfx, onChanged: (v) => g.setOption('sfx', v)),
          const SizedBox(height: 8),
          Toggle('Vibration', 'A little buzz when pups cuddle', value: g.o.haptics, onChanged: (v) => g.setOption('haptics', v)),
          const SizedBox(height: 16),
          Wrap(alignment: WrapAlignment.center, spacing: 16, runSpacing: 4, children: [
            _Link('Privacy', () => openLink('privacy.html')),
            _Link('Terms', () => openLink('terms.html')),
          ]),
          const SizedBox(height: 6),
          Text('Made with love by CyborgShadow. No ads, no tracking.',
              textAlign: TextAlign.center, style: nunito(13, p.soft, weight: 700)),
        ]),
      ),
    );
  }
}

class _Link extends StatelessWidget {
  final String text;
  final VoidCallback onTap;
  const _Link(this.text, this.onTap);
  @override
  Widget build(BuildContext context) => Semantics(
        link: true,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: GestureDetector(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Text(text,
                  style: nunito(15, Pal.of(context).ink, weight: 800).copyWith(decoration: TextDecoration.underline)),
            ),
          ),
        ),
      );
}

/// "New friend!" card that pops in when a pup size is met for the first time.
class FriendCard extends StatelessWidget {
  final int tier;
  final VoidCallback onTap;
  const FriendCard(this.tier, {super.key, required this.onTap});
  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final pup = pupFor(tier);
    return Semantics(
      liveRegion: true,
      label: 'New friend: ${pup.name}. ${pup.blurb}',
      child: GestureDetector(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 340),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: p.panel,
              border: Border.all(color: p.line, width: 4),
              borderRadius: BorderRadius.circular(22),
              boxShadow: [BoxShadow(color: p.line, offset: const Offset(0, 6))],
            ),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text('New friend!', style: nunito(15, accent, weight: 800)),
              Container(
                width: 120,
                height: 120,
                margin: const EdgeInsets.symmetric(vertical: 8),
                decoration: BoxDecoration(color: tileColor(tier), borderRadius: BorderRadius.circular(30)),
                child: PupArt(tier),
              ),
              Text(pup.name, textAlign: TextAlign.center, style: fredoka(26, p.ink)),
              Text(pup.blurb, textAlign: TextAlign.center, style: nunito(15, p.soft, weight: 700)),
            ]),
          ),
        ),
      ),
    );
  }
}
