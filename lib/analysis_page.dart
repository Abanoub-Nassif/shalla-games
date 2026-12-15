import 'package:flutter/material.dart';
import 'chess.dart';
import 'engine.dart';
import 'main.dart';

/// Review screen: every move with the engine's evaluation, and a board you can
/// step through move by move.
class AnalysisPage extends StatefulWidget {
  final List<Move> moves;
  final List<String> sans;
  final bool whiteAtBottom;
  final List<int?>? demoEvals;
  const AnalysisPage({super.key, required this.moves, required this.sans, this.whiteAtBottom = true, this.demoEvals});

  @override
  State<AnalysisPage> createState() => _AnalysisPageState();
}


class MoveTag {
  final String label;
  /// The badge art shipped in assets/badges. Real images instead of emoji.
  final String asset;
  final Color color;
  const MoveTag(this.label, this.asset, this.color);
}

const kBook = MoveTag('Book', 'assets/badges/book.png', Color(0xFFB08968));
const kBrilliant = MoveTag('Brilliant', 'assets/badges/brilliant.png', Color(0xFF26C6DA));
const kGreat = MoveTag('Great', 'assets/badges/great.png', Color(0xFF4A9BFF));
const kBest = MoveTag('Best', 'assets/badges/best.png', Color(0xFF7BC950));
const kExcellent = MoveTag('Excellent', 'assets/badges/excellent.png', Color(0xFFA5D66B));
const kGood = MoveTag('Good', 'assets/badges/good.png', Color(0xFF9AA5B1));
const kInaccuracy = MoveTag('Inaccuracy', 'assets/badges/inaccuracy.png', Color(0xFFE8C547));
const kMistake = MoveTag('Mistake', 'assets/badges/mistake.png', Color(0xFFF08A3C));
const kBlunder = MoveTag('Blunder', 'assets/badges/blunder.png', Color(0xFFE5484D));

const _bookMoves = <String>{
  'e2e4','d2d4','c2c4','g1f3','e7e5','c7c5','e7e6','c7c6','d7d5','g8f6','b8c6','b1c3',
  'd2d3','d7d6','f1c4','f8c5','c1e3','c8e6','e1g1','e8g8','a2a3','h2h3'
};

MoveTag classify(int index, List<int?> evals, String uci) {
  if (index < 6 && _bookMoves.contains(uci)) return kBook;
  final before = index < evals.length ? evals[index] : null;
  final after = index + 1 < evals.length ? evals[index + 1] : null;
  if (before == null || after == null) return kGood;
  final whiteMoved = index.isEven;
  final loss = whiteMoved ? before - after : after - before;
  final gain = -loss;
  if (loss <= 10 && gain >= 150) return kBrilliant;
  if (loss <= 15) return kBest;
  if (loss <= 40) return kExcellent;
  if (loss <= 70) return kGood;
  if (loss <= 120) return kInaccuracy;
  if (loss <= 250) return kMistake;
  return kBlunder;
}

class _AnalysisPageState extends State<AnalysisPage> {
  final List<int?> evals = <int?>[]; // white pov centipawns after each ply
  final List<int?> depths = <int?>[];
  int cursor = 0;
  bool running = true;
  String? error;

  @override
  void initState() {
    super.initState();
    evals.add(0);
    depths.add(null);
    final demo = widget.demoEvals;
    if (demo != null) {
      for (var i = 0; i < widget.moves.length; i++) {
        evals.add(i < demo.length ? demo[i] : null);
        depths.add(14);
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
    } catch (e) {
      if (mounted) setState(() { running = false; error = 'المحرك مش متاح'; });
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
      } catch (_) {
        evals.add(null);
        depths.add(null);
      }
      if (mounted) setState(() {});
    }
    if (mounted) setState(() => running = false);
  }

  Chess _positionAt(int ply) {
    final c = Chess();
    for (var i = 0; i < ply && i < widget.moves.length; i++) {
      c.apply(widget.moves[i]);
    }
    return c;
  }

  String _evalText(int ply) {
    if (ply >= evals.length) return '…';
    final v = evals[ply];
    if (v == null) return '؟';
    final s = (v / 100).toStringAsFixed(1);
    final d = ply < depths.length ? depths[ply] : null;
    return d == null ? s : '$s · d$d';
  }

  @override
  Widget build(BuildContext context) {
    final pos = _positionAt(cursor);
    return Scaffold(
      backgroundColor: kBg,
      appBar: AppBar(
        backgroundColor: kBg,
        title: const Text('مراجعة المباراة', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 17)),
        actions: [
          if (running)
            const Padding(
              padding: EdgeInsets.only(right: 16),
              child: Center(child: Text('بيحلّل…', style: TextStyle(color: kTx2, fontSize: 12))),
            ),
        ],
      ),
      body: SafeArea(
        child: LayoutBuilder(builder: (ctx, cons) {
          final side = cons.maxWidth < cons.maxHeight - 340 ? cons.maxWidth : cons.maxHeight - 340;
          return Column(children: [
            if (error != null)
              Padding(
                padding: const EdgeInsets.all(8),
                child: Text(error!, style: const TextStyle(color: kCoral, fontSize: 12)),
              ),
            Center(child: _BoardView(chess: pos, cell: (side / 8).floorToDouble(), whiteAtBottom: widget.whiteAtBottom)),
            const SizedBox(height: 8),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              IconButton(onPressed: cursor > 0 ? () => setState(() => cursor = 0) : null, icon: const Icon(Icons.first_page)),
              IconButton(onPressed: cursor > 0 ? () => setState(() => cursor--) : null, icon: const Icon(Icons.chevron_left)),
              Text('$cursor / ${widget.moves.length}',
                  style: const TextStyle(color: kTx, fontWeight: FontWeight.w900, fontSize: 13)),
              IconButton(
                  onPressed: cursor < widget.moves.length ? () => setState(() => cursor++) : null,
                  icon: const Icon(Icons.chevron_right)),
              IconButton(
                  onPressed: cursor < widget.moves.length ? () => setState(() => cursor = widget.moves.length) : null,
                  icon: const Icon(Icons.last_page)),
            ]),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 0, 10, 0),
              child: SizedBox(
                height: 64,
                child: CustomPaint(painter: _EvalGraphPainter(evals), size: Size.infinite),
              ),
            ),
            Expanded(
              child: Container(
                margin: const EdgeInsets.fromLTRB(10, 4, 10, 10),
                decoration: cardDeco(r: 14),
                child: ListView.builder(
                  itemCount: widget.moves.length,
                  itemBuilder: (_, i) {
                    final ply = i + 1;
                    final selected = ply == cursor;
                    final evalAfter = ply < evals.length ? evals[ply] : null;
                    final tag = classify(i, evals, widget.moves[i].uci);
                    return InkWell(
                      onTap: () => setState(() => cursor = ply),
                      child: Container(
                        color: selected ? kLime.withValues(alpha: .12) : null,
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                        child: Row(children: [
                          SizedBox(
                            width: 34,
                            child: Text('${(i ~/ 2) + 1}${i.isEven ? '.' : '…'}',
                                style: TextStyle(color: kTx2.withValues(alpha: .7), fontSize: 12)),
                          ),
                          Expanded(
                            child: Text(widget.sans.length > i ? widget.sans[i] : widget.moves[i].uci,
                                style: const TextStyle(color: kTx, fontSize: 13.5, fontWeight: FontWeight.w700)),
                          ),
                          SizedBox(
                            width: 22,
                            height: 22,
                            child: Semantics(
                              label: tag.label,
                              child: Image.asset(tag.asset, fit: BoxFit.contain),
                            ),
                          ),
                          const SizedBox(width: 6),
                          SizedBox(
                            width: 84,
                            child: Text(_evalText(ply),
                                textAlign: TextAlign.right,
                                style: TextStyle(
                                    color: evalAfter == null ? kTx2 : (evalAfter >= 0 ? kTx : kCoral),
                                    fontSize: 12.5,
                                    fontFeatures: const [FontFeature.tabularFigures()])),
                          ),
                        ]),
                      ),
                    );
                  },
                ),
              ),
            ),
          ]);
        }),
      ),
    );
  }
}

class _BoardView extends StatelessWidget {
  final Chess chess;
  final double cell;
  final bool whiteAtBottom;
  const _BoardView({required this.chess, required this.cell, required this.whiteAtBottom});

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    for (var r = 0; r < 8; r++) {
      final cells = <Widget>[];
      for (var c = 0; c < 8; c++) {
        final vi = r * 8 + c;
        final i = whiteAtBottom ? vi : 63 - vi;
        final dark = ((i ~/ 8) + (i % 8)) % 2 == 1;
        final p = chess.at(i);
        final file = String.fromCharCode(97 + (i % 8));
        final rank = '${8 - (i ~/ 8)}';
        final showFile = r == 7;
        final showRank = c == 0;
        cells.add(SizedBox.square(
          dimension: cell,
          child: Container(
            color: dark ? const Color(0xFF7E6BA6) : const Color(0xFFE9E2F7),
            child: Stack(children: [
              if (p != 0)
                Padding(
                  padding: EdgeInsets.all(cell * .06),
                  child: Image.asset(
                    'assets/pieces/${isWhite(p) ? 'w' : 'b'}${String.fromCharCode(p).toUpperCase()}.png',
                    fit: BoxFit.contain,
                  ),
                ),
              if (showFile)
                Positioned(
                  right: 2,
                  bottom: 0,
                  child: Text(file, style: TextStyle(fontSize: cell * .2, color: const Color(0x99000000), fontWeight: FontWeight.w700)),
                ),
              if (showRank)
                Positioned(
                  left: 2,
                  top: 0,
                  child: Text(rank, style: TextStyle(fontSize: cell * .2, color: const Color(0x99000000), fontWeight: FontWeight.w700)),
                ),
            ]),
          ),
        ));
      }
      rows.add(Row(mainAxisSize: MainAxisSize.min, children: cells));
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(6),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Column(mainAxisSize: MainAxisSize.min, children: rows),
      ),
    );
  }
}


class _EvalGraphPainter extends CustomPainter {
  final List<int?> evals;
  _EvalGraphPainter(this.evals);
  @override
  void paint(Canvas canvas, Size size) {
    final bg = Paint()..color = const Color(0xFF221A38);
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
        ..color = const Color(0xFFB8F04A)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6,
    );
  }

  @override
  bool shouldRepaint(covariant _EvalGraphPainter old) => old.evals.length != evals.length;
}
