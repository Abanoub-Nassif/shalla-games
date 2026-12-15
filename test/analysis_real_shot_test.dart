import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shalla_games/analysis_page.dart';
import 'package:shalla_games/chess.dart';
import 'font_helper.dart';

void main() {
  testWidgets('analysis page with the real badges at 720x1600', (tester) async {
    await tester.runAsync(() => loadAllFonts());
    tester.view.physicalSize = const Size(720, 1600);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final sans = ['e4', 'e5', 'Nf3', 'Nc6', 'Bc4', 'Bc5', 'O-O', 'Nf6', 'd3', 'd6', 'c3', 'O-O'];
    final ucis = ['e2e4', 'e7e5', 'g1f3', 'b8c6', 'f1c4', 'f8c5', 'e1g1', 'g8f6', 'd2d3', 'd7d6', 'c2c3', 'e8g8'];
    final moves = ucis.map((u) => Move(fromAlgebraic(u.substring(0, 2)), fromAlgebraic(u.substring(2, 4)))).toList();
    // a game that walks through the classes: level, then a blunder, then a win
    final evals = <int?>[25, 20, 22, 18, 30, 28, 35, 30, 40, 900, -150, -200];
    await tester.pumpWidget(MaterialApp(
      theme: ThemeData(fontFamily: 'Tajawal', brightness: Brightness.dark),
      home: AnalysisPage(moves: moves, sans: sans, demoEvals: evals),
    ));
    await tester.runAsync(() async {
      for (final p in ['wK', 'wQ', 'wR', 'wB', 'wN', 'wP', 'bK', 'bQ', 'bR', 'bB', 'bN', 'bP']) {
        await DefaultAssetBundle.of(tester.element(find.byType(AnalysisPage))).load('assets/pieces/$p.png');
      }
      for (final b in ['book', 'brilliant', 'great', 'best', 'excellent', 'good', 'inaccuracy', 'mistake', 'miss', 'blunder']) {
        await DefaultAssetBundle.of(tester.element(find.byType(AnalysisPage))).load('assets/badges/$b.png');
      }
      await Future<void>.delayed(const Duration(milliseconds: 500));
    });
    await tester.pump();
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 500)));
    await tester.pump();
    await expectLater(find.byType(AnalysisPage), matchesGoldenFile('goldens/analysis_real.png'));
  });
}
