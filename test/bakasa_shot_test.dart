import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'font_helper.dart';
import 'package:shalla_games/avatar_picker.dart';
import 'package:shalla_games/bakasa_game.dart';
import 'package:shalla_games/bt.dart';

Widget page({required BkPhase phase, String? word, bool outsider = false, Map<String, int>? scores}) =>
    MaterialApp(
      theme: ThemeData(fontFamily: 'Tajawal', brightness: Brightness.dark),
      home: BakasaGamePage(
        bt: BtService(),
        name: 'بيبو',
        demoPlayers: const ['بيبو', 'محمود', 'حسن', 'سلمى', 'نور'],
        demoPhase: phase,
        demoWord: word,
        demoCategory: 'أكلات مصرية',
        demoOutsider: outsider,
        demoScores: scores,
      ),
    );

Future<void> shot(WidgetTester tester, Widget w, String name) async {
  await tester.runAsync(() => loadAllFonts());
  tester.view.physicalSize = const Size(720, 1600);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(w);
  await tester.runAsync(() async {
    for (final a in kAvatars) {
      await precacheImage(AssetImage('assets/avatars/$a.png'), tester.element(find.byType(BakasaGamePage)));
    }
  });
  await tester.pump(const Duration(milliseconds: 200));
  await expectLater(find.byType(BakasaGamePage), matchesGoldenFile('goldens/$name.png'));
}

void main() {
  testWidgets('lobby', (t) => shot(t, page(phase: BkPhase.lobby), 'bk_lobby'));
  testWidgets('scratch', (t) => shot(t, page(phase: BkPhase.scratch, word: 'كشري'), 'bk_scratch'));
  testWidgets('word', (t) => shot(t, page(phase: BkPhase.word, word: 'كشري'), 'bk_word'));
  testWidgets('outsider', (t) => shot(t, page(phase: BkPhase.outsider, outsider: true), 'bk_outsider'));
  testWidgets('result', (t) => shot(t, page(phase: BkPhase.result, word: 'كشري',
      scores: const {'بيبو': 100, 'محمود': 0, 'حسن': 100, 'سلمى': 100, 'نور': 0}), 'bk_result'));
}
