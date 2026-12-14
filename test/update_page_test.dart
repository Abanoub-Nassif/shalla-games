import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'font_helper.dart';
import 'package:shalla_games/update_page.dart';
import 'package:shalla_games/version.dart';

void main() {
  test('version comparison', () {
    expect(isNewer('1.3.1', '1.3.0'), isTrue);
    expect(isNewer('1.3.0', '1.3.1'), isFalse);
    expect(isNewer('1.3.1', '1.3.1'), isFalse);
    expect(isNewer('1.10.0', '1.9.9'), isTrue);
    expect(versionCode('1.3.1'), greaterThan(versionCode('1.2.9')));
  });

  testWidgets('update page shows the new version, size and notes', (tester) async {
    await tester.runAsync(() => loadAllFonts());
    await tester.pump(const Duration(milliseconds: 50));
    tester.view.physicalSize = const Size(720, 1600);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: ThemeData(fontFamily: 'Tajawal', brightness: Brightness.dark),
      home: const UpdatePage(
        demoRelease: ReleaseInfo(
          tag: 'v1.3.2',
          notes: 'شاشة تحديث جديدة\nتحميل في الخلفية\nإصلاح الأفاتار',
          apkUrl: 'https://example.com/app.apk',
          size: 20971520,
        ),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('النسخة الجديدة: 1.3.2'), findsOneWidget);
    expect(find.text('حجم التحميل: 20.0 ميجا'), findsOneWidget);
    expect(find.textContaining('شاشة تحديث جديدة'), findsOneWidget);
    expect(find.textContaining('حدّث'), findsWidgets);
    await expectLater(find.byType(UpdatePage), matchesGoldenFile('goldens/update_page.png'));
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 600));
  });

  testWidgets('no update shows the current version', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: ThemeData(fontFamily: 'Tajawal', brightness: Brightness.dark),
      home: const UpdatePage(
        demoRelease: ReleaseInfo(tag: 'v1.0.0', notes: '', apkUrl: 'https://example.com/a.apk', size: 1),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.textContaining('آخر نسخة'), findsOneWidget);
  });
}
