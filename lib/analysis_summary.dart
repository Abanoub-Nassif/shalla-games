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

  Widget _topBar() => SizedBox(
        height: 44,
        child: Row(children: [
          GestureDetector(
            key: const Key('summary_back'),
            onTap: () => Navigator.pop(context),
            child: const Padding(
              padding: EdgeInsets.symmetric(horizontal: 6),
              child: Icon(Icons.arrow_forward, color: kTx, size: 22),
            ),
          ),
          Expanded(
            child: Text('مراجعة المباراة',
                textAlign: TextAlign.center,
                style: const TextStyle(color: kTx, fontSize: 17, fontWeight: FontWeight.w900)),
          ),
          const Icon(Icons.search_rounded, color: kTx2, size: 20),
          const SizedBox(width: 14),
          const Icon(Icons.settings_outlined, color: kTx2, size: 20),
          const SizedBox(width: 6),
        ]),
      );

  /// One row of the classification table: the badge in the middle, the
  /// opponent's count on one side and the player's on the other.
  Widget _row(MoveTag tag, int mine, int theirs) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3.5),
        child: Row(children: [
          SizedBox(
            width: 34,
            child: Text('$theirs',
                textAlign: TextAlign.right,
                style: TextStyle(
                    color: tag.color.withValues(alpha: .55),
                    fontSize: 14,
                    fontWeight: FontWeight.w900)),
          ),
          Expanded(
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Image.asset(tag.asset, width: 20, height: 20),
              const SizedBox(width: 6),
              Text(tagArabic(tag.label),
                  style: const TextStyle(color: kTx2, fontSize: 12.5)),
            ]),
          ),
          SizedBox(
            width: 34,
            child: Text('$mine',
                style: TextStyle(
                    color: tag.color, fontSize: 14, fontWeight: FontWeight.w900)),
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
    final dots = <Color>[
      for (var i = 0; i + 1 < evals.length; i++)
        classify(i, evals, i < widget.moves.length ? widget.moves[i].uci : '',
                sacrifice: i < sacrifices.length ? sacrifices[i] : 0)
            .color,
    ];
    return FitScale(
      child: Scaffold(
        backgroundColor: kBg,
        body: Container(
          decoration: kScreenGradient,
          child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              _topBar(),
              const SizedBox(height: 4),
              // the coach says hello, chess.com style: white bubble + avatar
              SizedBox(
                height: 74,
                child: Stack(children: [
                  Positioned.fill(
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(12, 8, 56, 8),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        running
                            ? 'بحلّل المباراة… $done من $total'
                            : 'خلصت التحليل. شوف الدقة والتصنيفات، وبعدها ابدأ المراجعة.',
                        textAlign: TextAlign.right,
                        style: const TextStyle(
                            color: Color(0xFF312E2B), fontSize: 12.5, height: 1.35),
                      ),
                    ),
                  ),
                  Positioned(
                    right: 0,
                    bottom: 0,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(2),
                      child: Image.asset('assets/avatars/${kAvatars[0]}.png',
                          width: 40, height: 40, fit: BoxFit.cover),
                    ),
                  ),
                ]),
              ),
              const SizedBox(height: 8),
              // the evaluation graph, white like chess.com's card
              Container(
                height: 92,
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: CustomPaint(painter: _GraphPainter(evals, dots), size: Size.infinite),
              ),
              const SizedBox(height: 8),
              Row(children: [
                Expanded(
                  child: Column(children: [
                    const Text('الأسود',
                        style: TextStyle(color: kTx2, fontSize: 11, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 4),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(3),
                      child: Image.asset('assets/avatars/${kAvatars[2]}.png',
                          width: 46, height: 46, fit: BoxFit.cover),
                    ),
                  ]),
                ),
                Expanded(
                  child: Column(children: [
                    const Text('الأبيض',
                        style: TextStyle(color: kTx, fontSize: 11, fontWeight: FontWeight.w900)),
                    const SizedBox(height: 4),
                    Container(
                      padding: const EdgeInsets.all(2),
                      decoration: BoxDecoration(
                        border: Border.all(color: kLime, width: 2),
                        borderRadius: BorderRadius.circular(5),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(3),
                        child: Image.asset('assets/avatars/${kAvatars[0]}.png',
                            width: 46, height: 46, fit: BoxFit.cover),
                      ),
                    ),
                  ]),
                ),
              ]),
              const SizedBox(height: 8),
              Row(children: [
                Expanded(
                  child: Container(
                    height: 34,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: const Color(0x33FFFFFF),
                      borderRadius: BorderRadius.circular(5),
                    ),
                    child: Text(accBlack.toStringAsFixed(1),
                        style: const TextStyle(
                            color: kTx, fontSize: 16, fontWeight: FontWeight.w900)),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Container(
                    height: 34,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(5),
                    ),
                    child: Text(accWhite.toStringAsFixed(1),
                        style: const TextStyle(
                            color: Color(0xFF312E2B), fontSize: 16, fontWeight: FontWeight.w900)),
                  ),
                ),
              ]),
              const SizedBox(height: 6),
              Row(children: [
                const Text('المهارات',
                    style: TextStyle(color: kTx2, fontSize: 11.5, fontWeight: FontWeight.w700)),
                const Spacer(),
                Image.asset('assets/badges/best.png', width: 18, height: 18),
              ]),
              const SizedBox(height: 4),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    for (final tag in kAllTags)
                      _row(tag, white[tag.label] ?? 0, black[tag.label] ?? 0),
                  ],
                ),
              ),
              if (error != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Text(error!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: kCoral, fontSize: 11.5)),
                ),
              if (running)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(99),
                    child: LinearProgressIndicator(
                      value: total == 0 ? null : (done / total).clamp(0.0, 1.0),
                      minHeight: 5,
                      backgroundColor: const Color(0x1AFFFFFF),
                      valueColor: const AlwaysStoppedAnimation<Color>(kLime),
                    ),
                  ),
                ),
              SizedBox(
                height: 46,
                child: GestureDetector(
                  onTap: running ? null : _openReview,
                  child: Container(
                    decoration: BoxDecoration(
                      color: running ? const Color(0xFF5E7F3A) : const Color(0xFF81B64C),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    alignment: Alignment.center,
                    child: Text(running ? 'بيحلّل…' : 'ابدأ المراجعة',
                        style: const TextStyle(
                            color: Colors.white, fontSize: 15, fontWeight: FontWeight.w900)),
                  ),
                ),
              ),
              const SizedBox(height: 8),
            ]),
          ),
        ),
        ),
      ),
    );
  }
}


class _GraphPainter extends CustomPainter {
  final List<int?> evals;
  final List<Color> dots;
  _GraphPainter(this.evals, this.dots);
  @override
  void paint(Canvas canvas, Size size) {
    final mid = size.height / 2;
    canvas.drawLine(Offset(0, mid), Offset(size.width, mid),
        Paint()..color = const Color(0xFFE4E4E4));
    if (evals.length < 2) return;
    final n = evals.length - 1;
    final path = Path();
    var started = false;
    final pts = <Offset>[];
    for (var i = 0; i < evals.length; i++) {
      final v = evals[i];
      if (v == null) continue;
      final clamped = v.clamp(-800, 800) / 800.0;
      final x = size.width * (i / n);
      final y = mid - clamped * (mid - 3);
      pts.add(Offset(x, y));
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
        ..color = const Color(0xFF3B3A38)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6,
    );
    for (var i = 0; i < pts.length; i++) {
      final c = i < dots.length ? dots[i] : const Color(0xFF81B64C);
      canvas.drawCircle(pts[i], 2.6, Paint()..color = c);
    }
  }

  @override
  bool shouldRepaint(covariant _GraphPainter old) =>
      old.evals.length != evals.length || old.dots.length != dots.length;
}

/// Keeps a page fully visible on small screens: below 780dp tall (or 340dp
/// wide) the whole page is scaled down instead of clipping or overflowing.
class FitScale extends StatelessWidget {
  final Widget child;
  const FitScale({super.key, required this.child});
  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (c, cons) {
        if (cons.maxHeight >= 880 && cons.maxWidth >= 340) return child;
        return FittedBox(
          fit: BoxFit.contain,
          alignment: Alignment.topCenter,
          child: SizedBox(width: 360, height: 880, child: child),
        );
      });
}
