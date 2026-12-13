import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'font_helper.dart';
import 'package:shalla_games/bakasa_game.dart';
import 'package:shalla_games/bt.dart';

Widget page({required List<String> players}) => MaterialApp(
      theme: ThemeData(fontFamily: 'Tajawal', brightness: Brightness.dark),
      home: BakasaGamePage(
        bt: BtService(),
        name: 'بيبو',
        demoPlayers: players,
        demoCategory: 'أكلات مصرية',
      ),
    );

void main() {
  setUpAll(() async {
  });

  testWidgets('solo lobby: counter wording, disabled start, working menu', (tester) async {
    tester.view.physicalSize = const Size(720, 1600);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await loadArabicFont();
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpWidget(page(players: const ['بيبو']));
    await tester.pump(const Duration(milliseconds: 200));

    // Arabic plural, not "1 لاعبين"
    expect(find.text('لاعب واحد · أنت المضيف'), findsOneWidget);
    expect(find.text('محتاجين 2 كمان عشان نبدأ'), findsOneWidget);

    // the start button is present but must not be tappable yet
    final start = find.text('يلا بينا');
    expect(start, findsOneWidget);
    await tester.tap(start);
    await tester.pump(const Duration(milliseconds: 200));
    // still on the lobby: setup screen would show the category card
    expect(find.text('الفئة'), findsNothing);

    await expectLater(find.byType(BakasaGamePage), matchesGoldenFile('goldens/bk_lobby_solo.png'));

    // the "..." control opens a real menu with real actions
    await tester.tap(find.byKey(const Key('bk_menu')));
    await tester.pumpAndSettle();
    expect(find.text('إزاي بنلعب؟'), findsOneWidget);
    expect(find.text('اقفل الأوضة واطلع'), findsOneWidget);

    await tester.tap(find.text('إزاي بنلعب؟'));
    await tester.pumpAndSettle();
    expect(find.textContaining('اللي برّه بياخد ٠'), findsOneWidget);
  });

  testWidgets('three players: start becomes tappable', (tester) async {
    tester.view.physicalSize = const Size(720, 1600);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(page(players: const ['بيبو', 'محمود', 'حسن']));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('3 لاعبين · أنت المضيف'), findsOneWidget);
    await tester.tap(find.text('يلا بينا'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('الفئة'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 600));
  });
}
