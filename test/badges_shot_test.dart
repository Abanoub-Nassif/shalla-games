import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shalla_games/main.dart' show kBg, kCard;

const kBadges = ['brilliant', 'great', 'best', 'excellent', 'good', 'book', 'inaccuracy', 'mistake', 'blunder'];

void main() {
  testWidgets('badge art renders at the size the analysis list uses', (tester) async {
    tester.view.physicalSize = const Size(720, 400);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: ThemeData(brightness: Brightness.dark),
      home: Scaffold(
        backgroundColor: kBg,
        body: Center(
          child: Container(
            color: kCard,
            padding: const EdgeInsets.all(10),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              for (final b in kBadges) ...[
                Image.asset('assets/badges/$b.png', width: 22, height: 22, fit: BoxFit.contain),
                const SizedBox(width: 6),
              ],
            ]),
          ),
        ),
      ),
    ));
    await tester.runAsync(() async {
      for (final b in kBadges) {
        final bytes = await DefaultAssetBundle.of(tester.element(find.byType(Scaffold)))
            .load('assets/badges/$b.png');
        expect(bytes.lengthInBytes, greaterThan(1000));
      }
      await Future<void>.delayed(const Duration(milliseconds: 400));
    });
    await tester.pump();
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 400)));
    await tester.pump();
    await expectLater(find.byType(Scaffold), matchesGoldenFile('goldens/badges_row.png'));
  });
}
