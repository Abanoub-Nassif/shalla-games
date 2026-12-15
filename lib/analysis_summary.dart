import 'package:flutter/material.dart';

import 'analysis_page.dart';
import 'avatar_picker.dart' show kAvatars;
import 'chess.dart';
import 'engine.dart';
import 'main.dart';

/// The summary screen: how accurately each side played and how many moves of
/// each class they made. The engine runs here once, and the review screen opens
/// with the numbers already computed.
class AnalysisSummaryPage extends StatefulWidget {
  final List<Move> moves;
  final List<String> sans;
  final bool whiteAtBottom;
  /// Only for renders and tests: skip the engine.
  final List<int?>? demoEvals;
  const AnalysisSummaryPage({
    super.key,
    required this.moves,
    required this.sans,
    this.whiteAtBottom = true,
    this.demoEvals,
  });

  @override
  State<AnalysisSummaryPage> createState() => _AnalysisSummaryPageState();
}

class _AnalysisSummaryPageState extends State<AnalysisSummaryPage> {
  final List<int?> evals = <int?>[0];
  final List<int?> depths = <int?>[null];
  final List<String?> bests = <String?>[null];
  late final List<int> sacrifices = materialDeltas(widget.moves);
  bool running = true;
  String? error;

  @override
  void initState() {
    super.initState();
    final demo = widget.demoEvals;
    if (demo != null) {
      for (var i = 0; i < widget.moves.length; i++) {
        evals.add(i < demo.length ? demo[i] : null);
        depths.add(14);
        bests.add(null);
      }
      running = false;
      return;
    }
    _run();
  }

  Future<void> _run() async {
    StockfishEngine? eng;
    try {
      eng = await StockfishEngine.instance();
    } catch (_) {
      if (mounted) {
        setState(() {
          running = false;
          error = 'المحرك مش متاح — لازم تنزّل الشبكة مرة واحدة من الإعدادات';
        });
      }
      return;
    }
    final ucis = <String>[];
    final board = Chess();
    for (var i = 0; i < widget.moves.length; i++) {
      board.apply(widget.moves[i]);
      ucis.add(widget.moves[i].uci);
      try {
        final ev = await eng.analyse(ucis, movetimeMs: 600);
        evals.add(ev.whiteCp(board.whiteToMove));
        depths.add(ev.depth);
        bests.add(ev.best.isEmpty ? null : ev.best);
      } catch (_) {
        evals.add(null);
        depths.add(null);
        bests.add(null);
      }
      if (mounted) setState(() {});
    }
    if (mounted) setState(() => running = false);
  }

  void _openReview() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => AnalysisPage(
          moves: widget.moves,
          sans: widget.sans,
          whiteAtBottom: widget.whiteAtBottom,
          precomputedEvals: evals,
          precomputedBests: bests,
        ),
      ),
    );
  }

  Widget _row(String label, MoveTag tag, int white, int black) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(children: [
          SizedBox(
            width: 34,
            child: Text('$white',
                style: const TextStyle(color: kLime, fontSize: 13, fontWeight: FontWeight.w800)),
          ),
          Expanded(
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Image.asset(tag.asset, width: 18, height: 18),
              const SizedBox(width: 6),
              Text(label, style: const TextStyle(color: kTx2, fontSize: 12)),
            ]),
          ),
          SizedBox(
            width: 34,
            child: Text('$black',
                textAlign: TextAlign.right,
                style: const TextStyle(color: kCoral, fontSize: 13, fontWeight: FontWeight.w800)),
          ),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final accWhite = accuracyFor(evals, true);
    final accBlack = accuracyFor(evals, false);
    final white = countTags(evals, sacrifices, true);
    final black = countTags(evals, sacrifices, false);
    final total = widget.moves.length;
    final done = evals.length - 1;
    return FitScale(
      child: Scaffold(
      backgroundColor: kBg,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 8, 14, 10),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              GestureDetector(
                key: const Key('summary_back'),
                onTap: () => Navigator.pop(context),
                child: const Icon(Icons.arrow_forward, color: kTx, size: 22),
              ),
              const SizedBox(width: 12),
              const Text('مراجعة المباراة',
                  style: TextStyle(color: kTx, fontSize: 17, fontWeight: FontWeight.w900)),
              const Spacer(),
              const Icon(Icons.search_rounded, color: kTx2, size: 20),
              const SizedBox(width: 12),
              const Icon(Icons.settings_outlined, color: kTx2, size: 20),
            ]),
            const SizedBox(height: 10),
            Container(
              height: 104,
              decoration: cardDeco(r: 14),
              padding: const EdgeInsets.all(6),
              child: CustomPaint(painter: _GraphPainter(evals), size: Size.infinite),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: cardDeco(r: 16),
              child: Row(children: [
                Expanded(
                  child: Column(children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(2),
                      child: Image.asset('assets/avatars/${kAvatars[0]}.png',
                          width: 44, height: 44, fit: BoxFit.cover),
                    ),
                    const SizedBox(height: 6),
                    const Text('الأبيض', style: TextStyle(color: kTx2, fontSize: 11)),
                    const SizedBox(height: 3),
                    Text(accWhite.toStringAsFixed(1),
                        style: const TextStyle(color: kLime, fontSize: 20, fontWeight: FontWeight.w900)),
                  ]),
                ),
                Container(width: 1, height: 62, color: kLine),
                Expanded(
                  child: Column(children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(2),
                      child: Image.asset('assets/avatars/${kAvatars[2]}.png',
                          width: 44, height: 44, fit: BoxFit.cover),
                    ),
                    const SizedBox(height: 6),
                    const Text('الأسود', style: TextStyle(color: kTx2, fontSize: 11)),
                    const SizedBox(height: 3),
                    Text(accBlack.toStringAsFixed(1),
                        style: const TextStyle(color: kCoral, fontSize: 20, fontWeight: FontWeight.w900)),
                  ]),
                ),
              ]),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: cardDeco(r: 16),
                child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                    _row('Brilliant', kBrilliant, white['Brilliant'] ?? 0, black['Brilliant'] ?? 0),
                    _row('Great', kGreat, white['Great'] ?? 0, black['Great'] ?? 0),
                    _row('Best', kBest, white['Best'] ?? 0, black['Best'] ?? 0),
                    _row('Excellent', kExcellent, white['Excellent'] ?? 0, black['Excellent'] ?? 0),
                    _row('Good', kGood, white['Good'] ?? 0, black['Good'] ?? 0),
                    _row('Book', kBook, white['Book'] ?? 0, black['Book'] ?? 0),
                    _row('Inaccuracy', kInaccuracy, white['Inaccuracy'] ?? 0, black['Inaccuracy'] ?? 0),
                    _row('Mistake', kMistake, white['Mistake'] ?? 0, black['Mistake'] ?? 0),
                    _row('Miss', kMiss, white['Miss'] ?? 0, black['Miss'] ?? 0),
                    _row('Blunder', kBlunder, white['Blunder'] ?? 0, black['Blunder'] ?? 0),
                  ]),
              ),
            ),
            if (running) ...[
              const SizedBox(height: 8),
              Text('بيحلّل… $done من $total',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: kTx2, fontSize: 11.5)),
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(99),
                child: LinearProgressIndicator(
                  value: total == 0 ? null : (done / total).clamp(0.0, 1.0),
                  minHeight: 6,
                  backgroundColor: const Color(0x1AFFFFFF),
                  valueColor: const AlwaysStoppedAnimation<Color>(kLime),
                ),
              ),
            ],
            if (error != null) ...[
              const SizedBox(height: 8),
              Text(error!, textAlign: TextAlign.center, style: const TextStyle(color: kCoral, fontSize: 11.5)),
            ],
            const SizedBox(height: 10),
            bigButton(running ? 'بيحلّل…' : 'ابدأ المراجعة', onTap: running ? null : _openReview),
          ]),
        ),
      ),
    ));
  }
}

class _GraphPainter extends CustomPainter {
  final List<int?> evals;
  _GraphPainter(this.evals);
  @override
  void paint(Canvas canvas, Size size) {
    final bg = Paint()..color = const Color(0x332A2145);
    canvas.drawRRect(RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(10)), bg);
    final mid = size.height / 2;
    canvas.drawLine(Offset(0, mid), Offset(size.width, mid), Paint()..color = const Color(0x22FFFFFF));
    if (evals.length < 2) return;
    final n = evals.length - 1;
    final path = Path();
    var started = false;
    for (var i = 0; i < evals.length; i++) {
      final v = evals[i];
      if (v == null) continue;
      final clamped = v.clamp(-800, 800) / 800.0;
      final x = size.width * (i / n);
      final y = mid - clamped * (mid - 4);
      if (!started) {
        path.moveTo(x, y);
        started = true;
      } else {
        path.lineTo(x, y);
      }
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = kLime
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6,
    );
  }

  @override
  bool shouldRepaint(covariant _GraphPainter old) => old.evals.length != evals.length;
}

/// Keeps a page fully visible on small screens: below 780dp tall (or 340dp
/// wide) the whole page is scaled down instead of clipping or overflowing.
class FitScale extends StatelessWidget {
  final Widget child;
  const FitScale({super.key, required this.child});
  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (c, cons) {
        if (cons.maxHeight >= 720 && cons.maxWidth >= 340) return child;
        return FittedBox(
          fit: BoxFit.contain,
          alignment: Alignment.topCenter,
          child: SizedBox(width: 360, height: 720, child: child),
        );
      });
}
