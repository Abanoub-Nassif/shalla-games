import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'font_helper.dart';
import 'package:shalla_games/update_page.dart';

/// The update screen after a download of the exact release on offer: the button
/// installs that file and the screen says which version it is.
void main() {
  testWidgets('update page ready to install shows the version', (tester) async {
    final apk = File('${Directory.systemTemp.path}/shalla-1.3.11-shot.apk');
    apk.writeAsBytesSync(List<int>.filled(1100000, 0));
    SharedPreferences.setMockInitialValues({
      'name': 'بيبو',
      'avatar': 2,
      'updateReadyTag': '1.3.11',
      'updateReadyPath': apk.path,
    });
    await tester.runAsync(() => loadAllFonts());
    tester.view.physicalSize = const Size(720, 1600);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.runAsync(() async {
      await tester.pumpWidget(MaterialApp(
        theme: ThemeData(fontFamily: 'Tajawal', brightness: Brightness.dark),
        home: const UpdatePage(
          demoRelease: ReleaseInfo(
            tag: 'v1.3.11',
            notes: 'شاشة المراجعة متوزعة\nشريط النقلات أكبر\nالتثبيت بيفتح النسخة الصح',
            apkUrl: 'https://example.com/app.apk',
            size: 20971520,
          ),
        ),
      ));
      await Future<void>.delayed(const Duration(milliseconds: 400));
    });
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('اللي هيتثبت: 1.3.11'), findsOneWidget);
    await expectLater(find.byType(UpdatePage), matchesGoldenFile('goldens/update_ready.png'));
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 600));
    try {
      apk.deleteSync();
    } catch (_) {}
  });
}
