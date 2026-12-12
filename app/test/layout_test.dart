// Walks every screen on phones (including very large system text), tablets and
// desktops, and fails on any overflow or layout error. Run with --update-goldens
// to also write screenshots to test/goldens/ for a visual check.
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:mochi_merge/game.dart';
import 'package:mochi_merge/engine.dart';
import 'package:mochi_merge/main.dart';
import 'package:mochi_merge/ui/home.dart' show showAllGames;

const devices = <String, (Size, double, EdgeInsets)>{
  'small320': (Size(320, 568), 1.0, EdgeInsets.only(top: 20)),
  'phone360': (Size(360, 760), 1.0, EdgeInsets.only(top: 24, bottom: 16)),
  'phone360-bigtext': (Size(360, 760), 1.3, EdgeInsets.only(top: 24, bottom: 16)),
  'phone412-hugetext': (Size(412, 915), 1.6, EdgeInsets.only(top: 28, bottom: 16)),
  'phone412-maxtext': (Size(412, 915), 2.0, EdgeInsets.only(top: 28, bottom: 16)),
  'iphone390': (Size(390, 844), 1.0, EdgeInsets.only(top: 47, bottom: 34)),
  'phone-landscape': (Size(844, 390), 1.0, EdgeInsets.only(left: 47, right: 47, bottom: 21)),
  'tablet768': (Size(768, 1024), 1.0, EdgeInsets.only(top: 24)),
  'tablet1024': (Size(1024, 768), 1.0, EdgeInsets.only(top: 24)),
  'laptop1366': (Size(1366, 768), 1.0, EdgeInsets.zero),
  'desktop1920': (Size(1920, 1080), 1.0, EdgeInsets.zero),
};

Future<void> loadFonts() async {
  for (final f in ['Fredoka', 'Nunito']) {
    final l = FontLoader(f)..addFont(Future.value(ByteData.sublistView(File('assets/fonts/$f.ttf').readAsBytesSync())));
    await l.load();
  }
}

void main() {
  final shots = Platform.environment['SHOTS'] == '1';
  setUpAll(loadFonts);
  // The "All games" link is web only; show it here so every layout is checked with it.
  setUp(() => showAllGames = true);

  for (final e in devices.entries) {
    for (final dark in [false, true]) {
      testWidgets('${e.key}${dark ? ' dark' : ''}', (tester) async {
        SharedPreferences.setMockInitialValues({});
        final (size, scale, pad) = e.value;
        tester.view.physicalSize = size * 2;
        tester.view.devicePixelRatio = 2;
        tester.view.padding = FakeViewPadding(top: pad.top * 2, bottom: pad.bottom * 2, left: pad.left * 2, right: pad.right * 2);
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        tester.platformDispatcher.platformBrightnessTestValue = dark ? Brightness.dark : Brightness.light;
        addTearDown(() {
          tester.view.reset();
          tester.platformDispatcher.clearAllTestValues();
        });

        late Game g;
        await tester.runAsync(() async {
          g = Game();
          await g.load(readSave: false);
          g.sheet = Sheet.start;
        });
        await tester.pumpWidget(MochiApp(g));
        await tester.pump(const Duration(milliseconds: 400));

        Future<void> shot(String name) async {
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 400));
          expect(tester.takeException(), isNull, reason: '${e.key} $name');
          if (shots && !dark || shots && e.key == 'phone412-hugetext') {
            await expectLater(find.byType(MochiApp), matchesGoldenFile('goldens/${e.key}${dark ? '-dark' : ''}-$name.png'));
          }
        }

        // ignore: avoid_print
        print('DBG ${g.mode} ${g.run!.over} ${g.run!.score} ${g.sheet}');
        await shot('1-start');
        expect(find.bySemanticsLabel('Back to all games on cyborgshadow.com'), findsOneWidget);
        expect(find.bySemanticsLabel('Back to menu'), findsNothing);
        expect(tester.getSize(find.bySemanticsLabel('Back to all games on cyborgshadow.com')).height, greaterThanOrEqualTo(44));
        g.playPressed();
        await shot('2-game');
        expect(find.bySemanticsLabel('Back to all games on cyborgshadow.com'), findsNothing);
        final menu = find.bySemanticsLabel('Back to menu');
        expect(menu, findsOneWidget);
        final menuBox = tester.getRect(menu);
        expect(menuBox.height, greaterThanOrEqualTo(44));
        expect(menuBox.width, greaterThanOrEqualTo(44));
        // Menu goes back to the title screen and keeps the picnic; Play picks it back up.
        g.run!.score = 42;
        final before = g.run;
        await tester.tap(menu);
        await shot('2b-menu');
        expect(g.sheet, Sheet.start);
        expect(g.run, same(before));
        g.playPressed();
        await tester.pump();
        expect(g.sheet, Sheet.none);
        expect(g.run!.score, 42);
        // A busy blanket with every pup size, a treat and a star pup.
        final r = g.run!;
        r.b.tiles.clear();
        for (var t = 1; t <= 13; t++) {
          r.b.add(t, t - 1);
        }
        r.b.add(treat, 14);
        r.b.add(1, 16);
        r.b.add(2, 18);
        r.score = 123456;
        g.met = 11;
        g.notifyListeners();
        await shot('3-busy');
        g.swipe(Dir.left);
        await tester.pump(const Duration(milliseconds: 60));
        expect(tester.takeException(), isNull);
        await shot('4-swiped');
        g.napPressed();
        await shot('5-napping');
        g.tapCell(r.b.tiles.first.pos);
        g.zoomies();
        await tester.pump(const Duration(milliseconds: 500));
        g.friend = 11;
        g.notifyListeners();
        await shot('6-friend');
        g.dismissFriend();
        for (final s in [Sheet.drawer, Sheet.newGame, Sheet.how, Sheet.pupdex, Sheet.stats, Sheet.over]) {
          g.open(s);
          await shot('7-${s.name}');
        }
        g.close();
        // Classic and daily modes, and a long stuck game.
        g.newGame(Mode.classic);
        await shot('8-classic');
        g.newGame(Mode.daily);
        await shot('9-daily');
        for (var k = 0; k < 400 && !(g.run!.over); k++) {
          g.sheet = Sheet.none;
          g.swipe(Dir.values[k % 4]);
          if (k % 50 == 49) {
            g.zoomies();
            g.napPressed();
            g.tapCell(g.run!.b.tiles.first.pos);
          }
        }
        await tester.pump(const Duration(milliseconds: 1200));
        await shot('10-end');
        g.dispose();
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 6));
      });
    }
  }
}
