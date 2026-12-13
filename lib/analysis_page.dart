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
  const AnalysisPage({super.key, required this.moves, required this.sans, this.whiteAtBottom = true});

  @override
  State<AnalysisPage> createState() => _AnalysisPageState();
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
        final ev = await eng.analyse(ucis, movetimeMs: 220);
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
          final side = cons.maxWidth < cons.maxHeight - 300 ? cons.maxWidth : cons.maxHeight - 300;
          return Column(children: [
            if (error != null)
              Padding(
                padding: const EdgeInsets.all(8),
                child: Text(error!, style: const TextStyle(color: kCoral, fontSize: 12)),
              ),
            Center(child: _BoardView(chess: pos, cell: side / 8, whiteAtBottom: widget.whiteAtBottom)),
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
            Expanded(
              child: Container(
                margin: const EdgeInsets.fromLTRB(10, 4, 10, 10),
                decoration: cardDeco(r: 14),
                child: ListView.builder(
                  itemCount: widget.moves.length,
                  itemBuilder: (_, i) {
                    final ply = i + 1;
                    final selected = ply == cursor;
                    final evalBefore = i < evals.length ? evals[i] : null;
                    final evalAfter = ply < evals.length ? evals[ply] : null;
                    var mark = '';
                    if (evalBefore != null && evalAfter != null) {
                      final whiteMoved = i % 2 == 0;
                      final loss = whiteMoved ? evalBefore - evalAfter : evalAfter - evalBefore;
                      if (loss > 250) {
                        mark = '??';
                      } else if (loss > 120) {
                        mark = '?!';
                      }
                    }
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
                            width: 44,
                            child: Text(mark, style: const TextStyle(color: kCoral, fontSize: 12, fontWeight: FontWeight.w900)),
                          ),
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
        cells.add(SizedBox.square(
          dimension: cell,
          child: Container(
            color: dark ? const Color(0xFF7E6BA6) : const Color(0xFFE9E2F7),
            child: p == 0
                ? null
                : FractionallySizedBox(
                    widthFactor: .88,
                    heightFactor: .88,
                    child: Image.asset(
                      'assets/pieces/${isWhite(p) ? 'w' : 'b'}${String.fromCharCode(p).toUpperCase()}.png',
                      fit: BoxFit.contain,
                    ),
                  ),
          ),
        ));
      }
      rows.add(Row(mainAxisSize: MainAxisSize.min, children: cells));
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Column(mainAxisSize: MainAxisSize.min, children: rows),
      ),
    );
  }
}
