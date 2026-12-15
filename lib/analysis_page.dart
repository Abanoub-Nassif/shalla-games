import 'dart:math' as math;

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

// Chess.com's classification colours.
const kBook = MoveTag('Book', 'assets/badges/book.png', Color(0xFFA88865));
const kBrilliant = MoveTag('Brilliant', 'assets/badges/brilliant.png', Color(0xFF26C2A3));
const kGreat = MoveTag('Great', 'assets/badges/great.png', Color(0xFF749BBF));
const kBest = MoveTag('Best', 'assets/badges/best.png', Color(0xFF81B64C));
const kExcellent = MoveTag('Excellent', 'assets/badges/excellent.png', Color(0xFF96BC4B));
const kGood = MoveTag('Good', 'assets/badges/good.png', Color(0xFF96AF8B));
const kInaccuracy = MoveTag('Inaccuracy', 'assets/badges/inaccuracy.png', Color(0xFFF7C631));
const kMistake = MoveTag('Mistake', 'assets/badges/mistake.png', Color(0xFFFFA459));
const kMiss = MoveTag('Miss', 'assets/badges/miss.png', Color(0xFFFF7769));
const kBlunder = MoveTag('Blunder', 'assets/badges/blunder.png', Color(0xFFFA412D));

/// Opening moves that are still theory. Inside the first twelve plies these
/// are shown as Book, like chess.com does, instead of scoring the move.
const _bookMoves = <String>{
  'e2e4','d2d4','c2c4','g1f3','b1c3','f2f4','b2b3','g2g3',
  'e7e5','c7c5','e7e6','c7c6','d7d5','g8f6','b8c6','d7d6','g7g6','f7f5',
  'd2d3','f1c4','f1b5','f1d3','c1e3','c1f4','c1g5','b1d2','b1a3',
  'f8c5','f8b4','f8e7','f8d6','c8e6','c8f5','c8g4','b8d7','b8a6','f8g7',
  'e1g1','e8g8','e1c1','e8c8','h2h3','a2a3','h7h6','a7a6','a2a4','h2h4',
  'c2c3','e2e3','f1e2','f1g2'
};

/// A centipawn evaluation turned into expected points (winning chances), the
/// same logistic curve the public chess tools use. 1.0 is winning, 0.5 is even.
double expectedPoints(int cp) {
  final c = cp.clamp(-1500, 1500).toDouble();
  return 1.0 / (1.0 + math.exp(-0.00368208 * c));
}

const _pieceValue = <int, int>{
  80: 1, 78: 3, 66: 3, 82: 5, 81: 9, 75: 0, // P N B R Q K (white, uppercase)
  112: 1, 110: 3, 98: 3, 114: 5, 113: 9, 107: 0, // black, lowercase
};

/// Material for one side, in pawns.
int materialFor(Chess c, bool white) {
  var sum = 0;
  for (var i = 0; i < 64; i++) {
    final p = c.at(i);
    if (p == 0) continue;
    final v = _pieceValue[p] ?? 0;
    sum += isWhite(p) ? v : -v;
  }
  return white ? sum : -sum;
}

/// Chess.com classifies a move by how many expected points it costs, not by
/// raw centipawns: Best 0, Excellent up to .02, Good up to .05, Inaccuracy up
/// to .10, Mistake up to .20, Blunder above that. Every move gets a class, so
/// there is no unclassified grey dot.
MoveTag classify(int index, List<int?> evals, String uci, {int sacrifice = 0}) {
  if (index < 12 && _bookMoves.contains(uci)) return kBook;
  final before = index < evals.length ? evals[index] : null;
  final after = index + 1 < evals.length ? evals[index + 1] : null;
  if (before == null || after == null) return kGood;
  final whiteMoved = index.isEven;
  final epBefore = expectedPoints(whiteMoved ? before : -before);
  final epAfter = expectedPoints(whiteMoved ? after : -after);
  final loss = (epBefore - epAfter).clamp(0.0, 1.0);
  final gain = epAfter - epBefore;
  // a good piece sacrifice that keeps the position: brilliant
  if (loss <= 0.02 && sacrifice <= -2 && epAfter >= 0.35) return kBrilliant;
  // a move that turns the game around
  if (loss <= 0.02 && gain >= 0.15) return kGreat;
  if (loss <= 0.002) return kBest;
  if (loss <= 0.02) return kExcellent;
  if (loss <= 0.05) return kGood;
  // you were winning and are not any more: a missed win
  if (epBefore >= 0.65 && epAfter < 0.55 && loss >= 0.10) return kMiss;
  if (loss <= 0.10) return kInaccuracy;
  if (loss <= 0.20) return kMistake;
  return kBlunder;
}

class _AnalysisPageState extends State<AnalysisPage> {
  final List<int?> evals = <int?>[]; // white pov centipawns after each ply
  final List<int?> depths = <int?>[];
  /// How much material the mover gave up with each move, in pawns.
  late final List<int> sacrifices = _materialDeltas();
  int cursor = 0;

  List<int> _materialDeltas() {
    final out = <int>[];
    for (var i = 0; i < widget.moves.length; i++) {
      final white = i.isEven;
      final before = materialFor(_positionAt(i), white);
      final after = materialFor(_positionAt(i + 1), white);
      out.add(after - before);
    }
    return out;
  }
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
                    final tag = classify(i, evals, widget.moves[i].uci,
                        sacrifice: i < sacrifices.length ? sacrifices[i] : 0);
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
