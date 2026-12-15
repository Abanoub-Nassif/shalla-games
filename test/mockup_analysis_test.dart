import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'font_helper.dart';

// A static mockup of the new analysis screen, rendered at 720x1600 so Bibo can
// see exactly what it would look like before any code is written.
const kBg = Color(0xFF141021), kBg2 = Color(0xFF1B1530), kCard = Color(0xFF221A38);
const kCard2 = Color(0xFF2A2145), kLine = Color(0x14FFFFFF);
const kTx = Color(0xFFF6F2FF), kTx2 = Color(0xFFA79BC4);
const kLime = Color(0xFFB8F04A), kCoral = Color(0xFFFF6B6B);

const kBoardLight = Color(0xFFE9E2F7);
const kBoardDark = Color(0xFF7E6BA6);

const pieces = [
  ['bR', 'bN', 'bB', 'bQ', 'bK', 'bB', 'bN', 'bR'],
  ['bP', 'bP', 'bP', 'bP', 'bP', 'bP', 'bP', 'bP'],
  ['', '', '', '', '', '', '', ''],
  ['', '', '', '', '', '', '', ''],
  ['', '', '', '', '', '', '', ''],
  ['', '', '', '', '', '', '', ''],
  ['wP', 'wP', 'wP', 'wP', 'wP', 'wP', 'wP', 'wP'],
  ['wR', 'wN', 'wB', 'wQ', 'wK', 'wB', 'wN', 'wR'],
];

Widget board(double cell) {
  final rows = <Widget>[];
  for (var r = 0; r < 8; r++) {
    final cells = <Widget>[];
    for (var c = 0; c < 8; c++) {
      final dark = (r + c) % 2 == 1;
      final p = pieces[r][c];
      cells.add(Container(
        width: cell,
        height: cell,
        color: dark ? kBoardDark : kBoardLight,
        padding: EdgeInsets.all(cell * .06),
        child: p.isEmpty ? null : Image.asset('assets/pieces/$p.png', fit: BoxFit.contain),
      ));
    }
    rows.add(Row(mainAxisSize: MainAxisSize.min, children: cells));
  }
  return ClipRRect(
    borderRadius: BorderRadius.circular(10),
    child: Directionality(textDirection: TextDirection.ltr, child: Column(mainAxisSize: MainAxisSize.min, children: rows)),
  );
}

Widget chip(String t, Color c) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(color: c.withValues(alpha: .16), borderRadius: BorderRadius.circular(999)),
      child: Text(t, style: TextStyle(color: c, fontSize: 11.5, fontWeight: FontWeight.w800)),
    );

Widget stat(String label, String count, String asset, Color c) => Expanded(
      child: Column(children: [
        Text(label, style: const TextStyle(color: kTx2, fontSize: 9.5)),
        const SizedBox(height: 4),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          Image.asset(asset, width: 18, height: 18),
          const SizedBox(width: 5),
          Text(count, style: TextStyle(color: c, fontSize: 14, fontWeight: FontWeight.w900)),
        ]),
      ]),
    );

void main() {
  testWidgets('analysis mockup 720x1600', (tester) async {
    await tester.runAsync(() => loadAllFonts());
    tester.view.physicalSize = const Size(720, 1600);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);

    const cell = 40.0;
    await tester.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(fontFamily: 'Tajawal', brightness: Brightness.dark),
      home: Scaffold(
        backgroundColor: kBg,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 8, 14, 10),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              // top bar
              Row(children: [
                const Icon(Icons.arrow_forward, color: kTx, size: 22),
                const SizedBox(width: 12),
                const Text('مراجعة المباراة', style: TextStyle(color: kTx, fontSize: 17, fontWeight: FontWeight.w900)),
                const Spacer(),
                const Icon(Icons.search_rounded, color: kTx2, size: 21),
                const SizedBox(width: 14),
                const Icon(Icons.settings_outlined, color: kTx2, size: 21),
              ]),
              const SizedBox(height: 10),
              // evaluation bar
              Row(children: [
                const Text('+0.4', style: TextStyle(color: kTx, fontSize: 12, fontWeight: FontWeight.w900)),
                const SizedBox(width: 8),
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(99),
                    child: Row(children: [
                      Container(height: 9, width: 130, color: kTx),
                      Expanded(child: Container(height: 9, color: const Color(0x33FFFFFF))),
                    ]),
                  ),
                ),
              ]),
              const SizedBox(height: 10),
              // coach card
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(colors: [kCard2, kCard]),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: kLine),
                ),
                child: Row(children: [
                  ClipOval(child: Image.asset('assets/avatars/owl.png', width: 34, height: 34, fit: BoxFit.cover)),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        Image.asset('assets/badges/best.png', width: 18, height: 18),
                        const SizedBox(width: 6),
                        const Text('6. O-O', style: TextStyle(color: kTx, fontSize: 14, fontWeight: FontWeight.w900)),
                        const SizedBox(width: 6),
                        chip('+0.4', kLime),
                      ]),
                      const SizedBox(height: 3),
                      const Text('تبييت قصير — أفضل نقلة في الوضع، والملك بقى في أمان.',
                          style: TextStyle(color: kTx2, fontSize: 11.5, height: 1.45)),
                    ]),
                  ),
                ]),
              ),
              const SizedBox(height: 10),
              Center(child: board(cell)),
              const SizedBox(height: 10),
              // move strip
              Container(
                padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
                decoration: BoxDecoration(
                  color: const Color(0xFF1D1B1A),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: kLine),
                ),
                child: Row(children: [
                  const Icon(Icons.chevron_left, color: kTx2, size: 20),
                  Expanded(
                    child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                      const Text('5… Bc5', style: TextStyle(color: kTx2, fontSize: 12.5)),
                      const SizedBox(width: 12),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                        decoration: BoxDecoration(color: kLime.withValues(alpha: .18), borderRadius: BorderRadius.circular(7)),
                        child: const Row(children: [
                          Text('6. O-O', style: TextStyle(color: kLime, fontSize: 13.5, fontWeight: FontWeight.w900)),
                          SizedBox(width: 5),
                          Icon(Icons.star_rounded, size: 13, color: kLime),
                        ]),
                      ),
                      const SizedBox(width: 12),
                      const Text('6… Nf6', style: TextStyle(color: kTx2, fontSize: 12.5)),
                    ]),
                  ),
                  const Icon(Icons.chevron_right, color: kTx2, size: 20),
                ]),
              ),
              const SizedBox(height: 10),
              // accuracy + counts
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(colors: [kCard2, kCard]),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: kLine),
                ),
                child: Column(children: [
                  Row(children: [
                    const Text('الدقة', style: TextStyle(color: kTx2, fontSize: 11)),
                    const Spacer(),
                    const Text('87.3', style: TextStyle(color: kLime, fontSize: 15, fontWeight: FontWeight.w900)),
                    const SizedBox(width: 10),
                    const Text('78.5', style: TextStyle(color: kCoral, fontSize: 15, fontWeight: FontWeight.w900)),
                  ]),
                  const SizedBox(height: 8),
                  Row(children: [
                    stat('أفضل', '4', 'assets/badges/best.png', kTx),
                    stat('ممتاز', '7', 'assets/badges/excellent.png', kTx),
                    stat('جيد', '9', 'assets/badges/good.png', kTx),
                    stat('خطأ', '2', 'assets/badges/mistake.png', kTx),
                    stat('خطأ فادح', '1', 'assets/badges/blunder.png', kTx),
                  ]),
                ]),
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(colors: [kCard2, kCard]),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: kLine),
                ),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    const Text('أفضل خط', style: TextStyle(color: kTx, fontSize: 12.5, fontWeight: FontWeight.w800)),
                    const Spacer(),
                    chip('عمق 14', kTx2),
                  ]),
                  const SizedBox(height: 8),
                  Row(children: [
                    _mv('6… Nf6'),
                    _mv('7. d3'),
                    _mv('7… d6'),
                    _mv('8. c3'),
                    const SizedBox(width: 6),
                    chip('+0.4', kLime),
                  ]),
                ]),
              ),
              const Spacer(),
              // bottom actions
              Row(children: [
                _act(Icons.play_arrow_rounded, 'عرض', false),
                _act(Icons.star_border_rounded, 'أفضل نقلة', false),
                _act(Icons.replay_rounded, 'إعادة', false),
                _act(Icons.chevron_left, 'التالي', true),
              ]),
            ]),
          ),
        ),
      ),
    ));
    await tester.runAsync(() async {
      final ctx = tester.element(find.byType(Scaffold));
      for (final p in ['wK', 'wQ', 'wR', 'wB', 'wN', 'wP', 'bK', 'bQ', 'bR', 'bB', 'bN', 'bP']) {
        await DefaultAssetBundle.of(ctx).load('assets/pieces/$p.png');
      }
      for (final b in ['best', 'excellent', 'good', 'mistake', 'blunder']) {
        await DefaultAssetBundle.of(ctx).load('assets/badges/$b.png');
      }
      await DefaultAssetBundle.of(ctx).load('assets/avatars/owl.png');
      await Future<void>.delayed(const Duration(milliseconds: 400));
    });
    await tester.pump();
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 400)));
    await tester.pump();
    await expectLater(find.byType(Scaffold), matchesGoldenFile('goldens/mockup_analysis.png'));
  });
}

Widget _mv(String t) => Container(
      margin: const EdgeInsets.only(left: 6),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: const Color(0x14FFFFFF), borderRadius: BorderRadius.circular(7)),
      child: Text(t, style: const TextStyle(color: kTx, fontSize: 12)),
    );

Widget _act(IconData icon, String label, bool primary) => Expanded(
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 4),
        padding: const EdgeInsets.symmetric(vertical: 9),
        decoration: BoxDecoration(
          color: primary ? kLime : const Color(0x14FFFFFF),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(children: [
          Icon(icon, size: 18, color: primary ? const Color(0xFF12100F) : kTx2),
          const SizedBox(height: 2),
          Text(label,
              style: TextStyle(
                  color: primary ? const Color(0xFF12100F) : kTx2, fontSize: 10, fontWeight: FontWeight.w800)),
        ]),
      ),
    );
