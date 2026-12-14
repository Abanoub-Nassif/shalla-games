import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'font_helper.dart';
import 'package:shalla_games/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('home screen 720x1600', (tester) async {
    await tester.runAsync(() => loadAllFonts());
    SharedPreferences.setMockInitialValues({'name': 'بيبو', 'avatar': 0});
    tester.view.physicalSize = const Size(720, 1600);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: ThemeData(fontFamily: 'Tajawal', brightness: Brightness.dark),
      home: const HomePage(),
    ));
    await tester.runAsync(() async {
      for (final p in ['assets/pieces/wN.png', 'assets/icons/spy.png']) {
        await precacheImage(AssetImage(p), tester.element(find.byType(HomePage)));
      }
    });
    await tester.pump(const Duration(milliseconds: 200));
    await expectLater(find.byType(HomePage), matchesGoldenFile('goldens/home_720x1600.png'));
  });
}
