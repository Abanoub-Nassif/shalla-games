import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shalla_games/bakasa_game.dart';
import 'package:shalla_games/bt.dart';

void main() {
  testWidgets('bakasa scribble', (tester) async {
    tester.view.physicalSize = const Size(720, 1600);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      home: BakasaGamePage(
        bt: BtService(),
        name: 'بيبو',
        demoPlayers: ['بيبو', 'مينا', 'كريم', 'مريم', 'أندرو'],
        demoPhase: BakasaPhase.scribble,
        demoWord: 'كشري',
        demoCategory: 'أكل',
        demoHints: {'مينا': 'بيتغدى بيه', 'كريم': 'رخيص'},
      ),
    ));
    await tester.pump(const Duration(milliseconds: 200));
    await expectLater(find.byType(BakasaGamePage), matchesGoldenFile('goldens/bakasa_scribble.png'));
  });

  testWidgets('bakasa reveal', (tester) async {
    tester.view.physicalSize = const Size(720, 1600);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      home: BakasaGamePage(
        bt: BtService(),
        name: 'بيبو',
        demoPlayers: ['بيبو', 'مينا', 'كريم', 'مريم'],
        demoPhase: BakasaPhase.reveal,
        demoWord: 'كشري',
        demoCategory: 'أكل',
        demoOutcome: 'الفريق كسب: مريم كان برّه',
        demoHints: {'مينا': 'بيتغدى بيه', 'كريم': 'رخيص'},
      ),
    ));
    await tester.pump(const Duration(milliseconds: 200));
    await expectLater(find.byType(BakasaGamePage), matchesGoldenFile('goldens/bakasa_reveal.png'));
  });
}
