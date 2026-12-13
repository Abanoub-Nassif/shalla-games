import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'font_helper.dart';
import 'package:shalla_games/bt.dart';
import 'package:shalla_games/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

const pieces = ['wK','wQ','wR','wB','wN','wP','bK','bQ','bR','bB','bN','bP'];

void main() {
  testWidgets('chess page shot 720x1600', (tester) async {
    await loadArabicFont();
    SharedPreferences.setMockInitialValues({'name': 'بيبو'});
    tester.view.physicalSize = const Size(720, 1600);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(home: ChessPage(bt: BtService(), name: 'بيبو', local: true)));
    await tester.runAsync(() async {
      final ctx = tester.element(find.byType(ChessPage));
      for (final p in pieces) {
        await precacheImage(AssetImage('assets/pieces/$p.png'), ctx);
      }
    });
    await tester.pump(const Duration(milliseconds: 200));
    await expectLater(find.byType(ChessPage), matchesGoldenFile('goldens/chess_shot.png'));
  });
}
