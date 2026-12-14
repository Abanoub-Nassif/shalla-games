import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'font_helper.dart';
import 'package:shalla_games/net_page.dart';

void main() {
  testWidgets('net download page shot', (tester) async {
    await tester.runAsync(() => loadAllFonts());
    await tester.pump(const Duration(milliseconds: 50));
    tester.view.physicalSize = const Size(720, 1600);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: ThemeData(fontFamily: 'Tajawal', brightness: Brightness.dark),
      home: const NetDownloadPage(),
    ));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('ملف التحليل'), findsOneWidget);
    expect(find.textContaining('مرة واحدة'), findsWidgets);
    expect(find.textContaining('132.0 ميجا'), findsWidgets);
    await expectLater(find.byType(NetDownloadPage), matchesGoldenFile('goldens/net_page.png'));
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 600));
  });
}
