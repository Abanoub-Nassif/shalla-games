import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'font_helper.dart';
import 'package:shalla_games/analysis_page.dart';
import 'package:shalla_games/chess.dart';

void main() {
  testWidgets('analysis page shot 720x1600', (tester) async {
    await loadArabicFont();
    tester.view.physicalSize = const Size(720, 1600);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final sans = ['e4', 'e5', 'Nf3', 'Nc6', 'Bc4', 'Bc5', 'c3', 'Nf6', 'd3', 'd6', 'O-O', 'O-O'];
    final ucis = ['e2e4','e7e5','g1f3','b8c6','f1c4','f8c5','c2c3','g8f6','d2d3','d7d6','e1g1','e8g8'];
    final moves = ucis.map((u) => Move(fromAlgebraic(u.substring(0, 2)), fromAlgebraic(u.substring(2, 4)))).toList();
    final evals = <int?>[30, 20, 25, 15, 35, 10, 45, -5, 20, 15, 60, 55];
    await tester.pumpWidget(MaterialApp(
      home: AnalysisPage(moves: moves, sans: sans, demoEvals: evals),
    ));
    await tester.runAsync(() async {
      final ctx = tester.element(find.byType(AnalysisPage));
      for (final p in ['wK','wQ','wR','wB','wN','wP','bK','bQ','bR','bB','bN','bP']) {
        await precacheImage(AssetImage('assets/pieces/$p.png'), ctx);
      }
    });
    await tester.pump(const Duration(milliseconds: 200));
    await expectLater(find.byType(AnalysisPage), matchesGoldenFile('goldens/analysis_shot.png'));
  });
}
