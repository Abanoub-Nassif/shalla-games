import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shalla_games/analysis_page.dart';
import 'package:shalla_games/analysis_summary.dart';
import 'package:shalla_games/chess.dart';
import 'font_helper.dart';

const sans = ['e4', 'e5', 'Nf3', 'Nc6', 'Bc4', 'Bc5', 'O-O', 'Nf6', 'd3', 'd6', 'c3', 'O-O'];
const ucis = ['e2e4', 'e7e5', 'g1f3', 'b8c6', 'f1c4', 'f8c5', 'e1g1', 'g8f6', 'd2d3', 'd7d6', 'c2c3', 'e8g8'];
const evals = <int?>[15, 10, 20, 25, 30, 35, 30, 28, 40, 90, 75, 140];

List<Move> moves() =>
    ucis.map((u) => Move(fromAlgebraic(u.substring(0, 2)), fromAlgebraic(u.substring(2, 4)))).toList();

Future<void> warm(WidgetTester tester, Finder of) async {
  await tester.runAsync(() async {
    final ctx = tester.element(of);
    for (final p in ['wK', 'wQ', 'wR', 'wB', 'wN', 'wP', 'bK', 'bQ', 'bR', 'bB', 'bN', 'bP']) {
      await DefaultAssetBundle.of(ctx).load('assets/pieces/$p.png');
    }
    for (final b in ['book', 'brilliant', 'great', 'best', 'excellent', 'good', 'inaccuracy', 'mistake', 'miss', 'blunder']) {
      await DefaultAssetBundle.of(ctx).load('assets/badges/$b.png');
    }
    for (final a in ['cat', 'owl', 'fox']) {
      await DefaultAssetBundle.of(ctx).load('assets/avatars/$a.png');
    }
    await Future<void>.delayed(const Duration(milliseconds: 400));
  });
  await tester.pump();
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 400)));
  await tester.pump();
}

void main() {
  testWidgets('summary screen 720x1600', (tester) async {
    await tester.runAsync(() => loadAllFonts());
    tester.view.physicalSize = const Size(720, 1600);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: ThemeData(fontFamily: 'Tajawal', brightness: Brightness.dark),
      home: AnalysisSummaryPage(moves: moves(), sans: sans, demoEvals: evals),
    ));
    await warm(tester, find.byType(AnalysisSummaryPage));
    await expectLater(find.byType(AnalysisSummaryPage), matchesGoldenFile('goldens/summary_720x1600.png'));
  });

  testWidgets('review screen 720x1600', (tester) async {
    await tester.runAsync(() => loadAllFonts());
    tester.view.physicalSize = const Size(720, 1600);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: ThemeData(fontFamily: 'Tajawal', brightness: Brightness.dark),
      home: AnalysisPage(
        moves: moves(),
        sans: sans,
        precomputedEvals: <int?>[0, ...evals],
        precomputedBests: List<String?>.filled(13, 'g8f6'),
      ),
    ));
    await warm(tester, find.byType(AnalysisPage));
    // stand on move 6. O-O, the move Bibo asked about
    await tester.tap(find.byIcon(Icons.chevron_right));
    await tester.pump();
    await expectLater(find.byType(AnalysisPage), matchesGoldenFile('goldens/review_720x1600.png'));
  });


  const sizes = <String, List<num>>{
    '360x640_16x9': [360, 640, 1],
    '720x1280_16x9': [720, 1280, 2],
    '720x1600_20x9': [720, 1600, 2],
    '1080x2400_20x9': [1080, 2400, 3],
    '1080x1920_16x9': [1080, 1920, 3],
    '1440x2560_20x9': [1440, 2560, 2],
  };

  sizes.forEach((tag, v) {
    final size = Size(v[0].toDouble(), v[1].toDouble());
    final dpr = v[2].toDouble();

    testWidgets('summary fits $tag', (tester) async {
      await tester.runAsync(() => loadAllFonts());
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = dpr;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(
        theme: ThemeData(fontFamily: 'Tajawal', brightness: Brightness.dark),
        home: AnalysisSummaryPage(moves: moves(), sans: sans, demoEvals: evals),
      ));
      await warm(tester, find.byType(AnalysisSummaryPage));
      expect(tester.takeException(), isNull);
      await expectLater(
          find.byType(AnalysisSummaryPage), matchesGoldenFile('goldens/summary_$tag.png'));
    });

    testWidgets('review fits $tag', (tester) async {
      await tester.runAsync(() => loadAllFonts());
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = dpr;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(
        theme: ThemeData(fontFamily: 'Tajawal', brightness: Brightness.dark),
        home: AnalysisPage(
          moves: moves(),
          sans: sans,
          precomputedEvals: <int?>[0, ...evals],
          precomputedBests: List<String?>.filled(13, 'g8f6'),
        ),
      ));
      await warm(tester, find.byType(AnalysisPage));
      for (var i = 0; i < 5; i++) {
        await tester.tap(find.byIcon(Icons.chevron_right));
        await tester.pump();
      }
      expect(tester.takeException(), isNull);
      await expectLater(
          find.byType(AnalysisPage), matchesGoldenFile('goldens/review_$tag.png'));
    });
  });
}
