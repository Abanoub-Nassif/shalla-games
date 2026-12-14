import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shalla_games/avatar_picker.dart';
import 'package:shalla_games/bakasa_game.dart';
import 'package:shalla_games/bt.dart';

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
