import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shalla_games/avatar_picker.dart';
import 'package:shalla_games/bakasa_game.dart';
import 'package:shalla_games/bt.dart';
import 'package:shalla_games/main.dart';
import 'package:shalla_games/update_page.dart';
import 'font_helper.dart';

void main() {
  test('picked avatar survives a restart (prefs round trip)', () async {
    SharedPreferences.setMockInitialValues({});
    final p = await SharedPreferences.getInstance();
    await p.setInt('avatar', 2); // owl
    // a fresh read, like a new launch
    expect(await savedAvatarIndex(), 2);
  });

  test('defaults to the first avatar when nothing was picked', () async {
    SharedPreferences.setMockInitialValues({});
    expect(await savedAvatarIndex(), 0);
  });

  test('an out-of-range stored value is clamped, never crashes', () async {
    SharedPreferences.setMockInitialValues({'avatar': 99});
    expect(await savedAvatarIndex(), kAvatars.length - 1);
  });

  testWidgets('a saved profile opens home, not the setup screen', (tester) async {
    await tester.runAsync(() => loadAllFonts());
    SharedPreferences.setMockInitialValues({'name': 'بيبو', 'avatar': 2});
    tester.view.physicalSize = const Size(720, 1600);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: ThemeData(fontFamily: 'Tajawal', brightness: Brightness.dark),
      home: const StartGate(),
    ));
    await tester.pumpAndSettle();
    expect(find.byType(HomePage), findsOneWidget);
    expect(find.byType(AvatarScreen), findsNothing);
    // the header shows the saved avatar, not the default one
    expect(find.image(const AssetImage('assets/avatars/owl.png')), findsWidgets);
  });

  testWidgets('no saved name opens the setup screen', (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(720, 1600);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: ThemeData(fontFamily: 'Tajawal', brightness: Brightness.dark),
      home: const StartGate(),
    ));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(AvatarScreen), findsOneWidget);
    expect(find.byType(HomePage), findsNothing);
  });

  testWidgets('editing from the settings saves the new avatar and name', (tester) async {
    await tester.runAsync(() => loadAllFonts());
    SharedPreferences.setMockInitialValues({'name': 'بيبو', 'avatar': 0});
    tester.view.physicalSize = const Size(720, 1600);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: ThemeData(fontFamily: 'Tajawal', brightness: Brightness.dark),
      home: const UpdatePage(
        demoRelease: ReleaseInfo(tag: 'v1.3.3', notes: '', apkUrl: 'https://example.com/a.apk', size: 1),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('بيبو'), findsWidgets);
    await tester.tap(find.byKey(const Key('settings_profile_edit')));
    await tester.pumpAndSettle();
    expect(find.byType(AvatarScreen), findsOneWidget);
    // one swipe forward: the fox, right after the cat
    await tester.drag(find.byType(PageView), const Offset(-130, 0));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'محمود');
    await tester.tap(find.text('حفظ'));
    await tester.pumpAndSettle();
    final p = await SharedPreferences.getInstance();
    expect(p.getString('name'), 'محمود');
    expect(await savedAvatarIndex(), 1);
    // and the settings screen shows what was just saved
    expect(find.text('محمود'), findsWidgets);
  });

  testWidgets('the lobby shows the saved avatar, not a seat-based one', (tester) async {
    SharedPreferences.setMockInitialValues({'name': 'بيبو', 'avatar': 2});
    tester.view.physicalSize = const Size(720, 1600);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: ThemeData(fontFamily: 'Tajawal', brightness: Brightness.dark),
      home: BakasaGamePage(bt: BtService(), name: 'بيبو', demoPlayers: const ['بيبو', 'محمود', 'حسن']),
    ));
    await tester.pump(const Duration(milliseconds: 200));
    // the owl is the avatar at index 2
    expect(find.image(const AssetImage('assets/avatars/owl.png')), findsWidgets);
    expect(find.image(const AssetImage('assets/avatars/cat.png')), findsNothing);
  });
}
