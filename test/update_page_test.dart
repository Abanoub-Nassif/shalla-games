import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'font_helper.dart';
import 'package:shalla_games/update_page.dart';

void main() {
  test('version comparison', () {
    expect(isNewer('1.3.1', '1.3.0'), isTrue);
    expect(isNewer('1.3.0', '1.3.1'), isFalse);
    expect(isNewer('1.3.1', '1.3.1'), isFalse);
    expect(isNewer('1.10.0', '1.9.9'), isTrue);
    expect(versionCode('1.3.1'), greaterThan(versionCode('1.2.9')));
  });

  test('the update picks the APK that fits the phone', () {
    final both = [
      {'name': 'ShallaGames-v1.3.3-armv7.apk', 'browser_download_url': 'https://x/v7.apk', 'size': 20},
      {'name': 'ShallaGames-v1.3.3-arm64.apk', 'browser_download_url': 'https://x/v8.apk', 'size': 21},
    ];
    expect(pickApkAsset(both, true)!['browser_download_url'], 'https://x/v8.apk');
    expect(pickApkAsset(both, false)!['browser_download_url'], 'https://x/v7.apk');
    // releases before v1.3.3 had one unsuffixed APK; still usable
    final single = [
      {'name': 'ShallaGames-v1.3.2.apk', 'browser_download_url': 'https://x/old.apk', 'size': 20},
    ];
    expect(pickApkAsset(single, true)!['browser_download_url'], 'https://x/old.apk');
    expect(pickApkAsset(single, false)!['browser_download_url'], 'https://x/old.apk');
    expect(pickApkAsset([
      {'name': 'notes.txt'}
    ], true), isNull);
  });

  testWidgets('update page shows the new version, size and notes', (tester) async {
    SharedPreferences.setMockInitialValues({'name': 'بيبو', 'avatar': 2});
    await tester.runAsync(() => loadAllFonts());
    await tester.pump(const Duration(milliseconds: 50));
    tester.view.physicalSize = const Size(720, 1600);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: ThemeData(fontFamily: 'Tajawal', brightness: Brightness.dark),
      home: const UpdatePage(
        demoRelease: ReleaseInfo(
          tag: 'v1.4.0',
          notes: 'شاشة تحديث جديدة\nتحميل في الخلفية\nإصلاح الأفاتار',
          apkUrl: 'https://example.com/app.apk',
          size: 20971520,
        ),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('النسخة الجديدة: 1.4.0'), findsOneWidget);
    expect(find.text('حجم التحميل: 20.0 ميجا'), findsOneWidget);
    expect(find.textContaining('شاشة تحديث جديدة'), findsOneWidget);
    expect(find.textContaining('حدّث'), findsWidgets);
    await expectLater(find.byType(UpdatePage), matchesGoldenFile('goldens/update_page.png'));
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 600));
  });


  testWidgets('the steps card is never covered by the update button', (tester) async {
    SharedPreferences.setMockInitialValues({'name': 'بيبو', 'avatar': 2});
    await tester.runAsync(() => loadAllFonts());
    // a short phone: the layout that used to squeeze the steps card
    tester.view.physicalSize = const Size(720, 1280);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: ThemeData(fontFamily: 'Tajawal', brightness: Brightness.dark),
      home: const UpdatePage(
        demoRelease: ReleaseInfo(
          tag: 'v9.9.9',
          notes: 'سطر أول في ملاحظات الإصدار\nسطر تاني\nسطر تالت',
          apkUrl: 'https://example.com/app.apk',
          size: 22956109,
        ),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 300));
    // no RenderFlex overflow means nothing was drawn on top of anything else
    expect(tester.takeException(), isNull);
    final steps = find.text('خطوات التحديث');
    expect(steps, findsOneWidget);
    await tester.scrollUntilVisible(find.text('افتح اللعبة'), 120, scrollable: find.byType(Scrollable).first);
    await tester.pump(const Duration(milliseconds: 100));
    final btn = tester.getRect(find.byType(InkWell).last);
    final lastStep = tester.getRect(find.text('افتح اللعبة'));
    // the last step sits fully above the button
    expect(lastStep.bottom, lessThanOrEqualTo(btn.top + 0.5));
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

  testWidgets('a file left from an older release is never the install button', (tester) async {
    // The bug Bibo hit: 1.3.8 was downloaded once, then 1.4.0 came out and the
    // screen offered «تثبيت» for the 1.3.8 file it still had on disk.
    final stale = File('${Directory.systemTemp.path}/shalla-stale-test.apk');
    stale.writeAsBytesSync(List<int>.filled(1100000, 0));
    SharedPreferences.setMockInitialValues({
      'name': 'بيبو',
      'avatar': 2,
      'updateReadyTag': '1.3.8',
      'updateReadyPath': stale.path,
    });
    await tester.runAsync(() => loadAllFonts());
    // real file IO only finishes inside runAsync, so the page's own checks run there
    await tester.runAsync(() async {
      await tester.pumpWidget(MaterialApp(
        theme: ThemeData(fontFamily: 'Tajawal', brightness: Brightness.dark),
        home: const UpdatePage(
          demoRelease: ReleaseInfo(
            tag: 'v1.4.0',
            notes: 'نسخة جديدة',
            apkUrl: 'https://example.com/app.apk',
            size: 20971520,
          ),
        ),
      ));
      await Future<void>.delayed(const Duration(milliseconds: 400));
    });
    await tester.pump(const Duration(milliseconds: 300));
    // the button must download 1.4.0, not install the old file
    expect(find.text('تثبيت'), findsNothing);
    expect(find.textContaining('حدّث'), findsWidgets);
    expect(find.textContaining('اللي هيتثبت'), findsNothing);
    // and the stale file is gone, so nothing can hand it to the installer
    expect(stale.existsSync(), isFalse);
  });

  testWidgets('a downloaded copy of this exact release is the install button', (tester) async {
    final good = File('${Directory.systemTemp.path}/shalla-1.4.0-test.apk');
    good.writeAsBytesSync(List<int>.filled(1100000, 0));
    SharedPreferences.setMockInitialValues({
      'name': 'بيبو',
      'avatar': 2,
      'updateReadyTag': '1.4.0',
      'updateReadyPath': good.path,
    });
    await tester.runAsync(() => loadAllFonts());
    await tester.runAsync(() async {
      await tester.pumpWidget(MaterialApp(
        theme: ThemeData(fontFamily: 'Tajawal', brightness: Brightness.dark),
        home: const UpdatePage(
          demoRelease: ReleaseInfo(
            tag: 'v1.4.0',
            notes: 'نسخة جديدة',
            apkUrl: 'https://example.com/app.apk',
            size: 20971520,
          ),
        ),
      ));
      await Future<void>.delayed(const Duration(milliseconds: 400));
    });
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('تثبيت'), findsOneWidget);
    // the screen says which version the installer will open
    expect(find.text('اللي هيتثبت: 1.4.0'), findsOneWidget);
    expect(good.existsSync(), isTrue);
    good.deleteSync();
  });
}
