import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shalla_games/bt.dart';
import 'package:shalla_games/main.dart';

Future<void> _check(WidgetTester tester, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(home: ChessPage(bt: BtService(), name: 'بيبو', local: true)));
  await tester.pump(const Duration(milliseconds: 200));
  for (var i = 0; i < 64; i++) {
    final s = tester.getSize(find.byKey(Key('sq_$i')));
    expect(s.width, closeTo(s.height, 0.01), reason: 'cell $i not square');
    expect(s.width, greaterThan(17), reason: 'cell $i too small');
  }
  // rows must all be the same height: compare first and third row cells
  final a = tester.getSize(find.byKey(const Key('sq_0')));
  final b = tester.getSize(find.byKey(const Key('sq_16')));
  expect(a.height, closeTo(b.height, 0.01), reason: 'row heights differ');
}

void main() {
  testWidgets('board cells square 720x1600', (tester) async => _check(tester, const Size(720, 1600)));
  testWidgets('board cells square 720x1000', (tester) async => _check(tester, const Size(720, 1000)));
  testWidgets('board cells square 1600x720', (tester) async => _check(tester, const Size(1600, 720)));
}
