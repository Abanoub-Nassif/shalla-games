import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'chess.dart';
import 'engine.dart';
import 'avatar_picker.dart' show kAvatars;
import 'main.dart';

/// Review screen: every move with the engine's evaluation, and a board you can
/// step through move by move.
class AnalysisPage extends StatefulWidget {
  final List<Move> moves;
  final List<String> sans;
  final bool whiteAtBottom;
  final List<int?>? demoEvals;
  /// Evaluations the summary screen already computed, so the review opens
  /// instantly instead of running the engine a second time.
  final List<int?>? precomputedEvals;
  final List<String?>? precomputedBests;
  const AnalysisPage({
    super.key,
    required this.moves,
    required this.sans,
    this.whiteAtBottom = true,
    this.demoEvals,
    this.precomputedEvals,
    this.precomputedBests,
  });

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
const kBook = MoveTag('Book', 'assets/badges/book.png', Color(0xFFD5A47D));
const kBrilliant = MoveTag('Brilliant', 'assets/badges/brilliant.png', Color(0xFF26C2A3));
const kGreat = MoveTag('Great', 'assets/badges/great.png', Color(0xFF749BBF));
const kBest = MoveTag('Best', 'assets/badges/best.png', Color(0xFF81B64C));
const kExcellent = MoveTag('Excellent', 'assets/badges/excellent.png', Color(0xFF81B64C));
const kGood = MoveTag('Good', 'assets/badges/good.png', Color(0xFF95B776));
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

/// Accuracy from the average centipawn loss, the same curve lichess uses.
double accuracyFromLoss(double avgLoss) {
  final acc = 103.1668 * math.exp(-0.04354 * avgLoss.clamp(0.0, 1000.0)) - 3.1669;
  return acc.clamp(0.0, 100.0);
}

/// How accurately one side played, in percent.
double accuracyFor(List<int?> evals, bool white) {
  var total = 0.0;
  var n = 0;
  for (var i = 0; i + 1 < evals.length; i++) {
    if (i.isEven != white) continue;
    final before = evals[i];
    final after = evals[i + 1];
    if (before == null || after == null) continue;
    final loss = white ? before - after : after - before;
    total += loss.clamp(0, 1000);
    n++;
  }
  if (n == 0) return 0;
  return accuracyFromLoss(total / n);
}

/// How many of each class one side got.
Map<String, int> countTags(List<int?> evals, List<int> sacrifices, bool white) {
  final out = <String, int>{};
  for (var i = 0; i + 1 < evals.length; i++) {
    if (i.isEven != white) continue;
    final tag = classify(i, evals, '', sacrifice: i < sacrifices.length ? sacrifices[i] : 0);
    out[tag.label] = (out[tag.label] ?? 0) + 1;
  }
  return out;
}

/// How much material the mover gave up with each move, in pawns.
List<int> materialDeltas(List<Move> moves) {
  final out = <int>[];
  final board = Chess();
  var previous = [materialFor(board, true), materialFor(board, false)];
  for (final m in moves) {
    board.apply(m);
    final now = [materialFor(board, true), materialFor(board, false)];
    final white = out.length.isEven;
    out.add(now[white ? 0 : 1] - previous[white ? 0 : 1]);
    previous = now;
  }
  return out;
}

/// The SAN name of a UCI move played from the position after [plies] moves.
/// The engine talks in coordinates (g8f6); the screen must say Nf6.
String sanFromUci(List<Move> moves, int plies, String uci) {
  if (uci.length < 4) return uci;
  final board = Chess();
  for (var i = 0; i < plies && i < moves.length; i++) {
    board.applyRaw(moves[i]);
  }
  final from = fromAlgebraic(uci.substring(0, 2));
  final to = fromAlgebraic(uci.substring(2, 4));
  if (from < 0 || to < 0) return uci;
  final piece = board.b[from] | 32;
  final castle = piece == 'k'.codeUnitAt(0) && (to - from).abs() == 2;
  final ep = piece == 'p'.codeUnitAt(0) && board.b[to] == 0 && (from % 8) != (to % 8);
  final promo = uci.length > 4 ? uci[4].toUpperCase().codeUnitAt(0) : 0;
  return board.sanFor(Move(from, to, promo: promo, ep: ep, castle: castle));
}

class _AnalysisPageState extends State<AnalysisPage> {
  final List<int?> evals = <int?>[]; // white pov centipawns after each ply
  final List<int?> depths = <int?>[];
  /// The engine's favourite move in the position after each ply.
  final List<String?> bests = <String?>[];
  /// How much material the mover gave up with each move, in pawns.
  late final List<int> sacrifices = _materialDeltas();
  int cursor = 0;
  bool showLine = true;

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
    bests.add(null);
    final ready = widget.precomputedEvals;
    if (ready != null) {
      for (var i = 0; i < widget.moves.length; i++) {
        evals.add(i + 1 < ready.length ? ready[i + 1] : null);
        depths.add(14);
        bests.add(widget.precomputedBests != null && i + 1 < widget.precomputedBests!.length
            ? widget.precomputedBests![i + 1]
            : null);
      }
      running = false;
      return;
    }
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

  Chess _positionAt(int ply) {
    final c = Chess();
    for (var i = 0; i < ply && i < widget.moves.length; i++) {
      c.apply(widget.moves[i]);
    }
    return c;
  }

  MoveTag? get _tag {
    if (cursor == 0) return null;
    return classify(cursor - 1, evals, widget.moves[cursor - 1].uci,
        sacrifice: cursor - 1 < sacrifices.length ? sacrifices[cursor - 1] : 0);
  }

  String get _evalText {
    final v = cursor < evals.length ? evals[cursor] : null;
    if (v == null) return '—';
    final sign = v >= 0 ? '+' : '';
    return '$sign${(v / 100).toStringAsFixed(1)}';
  }

  void _jumpToImportant() {
    for (var i = cursor + 1; i <= widget.moves.length; i++) {
      final t = classify(i - 1, evals, widget.moves[i - 1].uci,
          sacrifice: i - 1 < sacrifices.length ? sacrifices[i - 1] : 0);
      if (t.label == 'Mistake' || t.label == 'Blunder' || t.label == 'Miss' || t.label == 'Inaccuracy') {
        setState(() => cursor = i);
        return;
      }
    }
    if (cursor < widget.moves.length) setState(() => cursor = widget.moves.length);
  }

  void _jumpToBest() {
    for (var i = cursor + 1; i <= widget.moves.length; i++) {
      final t = classify(i - 1, evals, widget.moves[i - 1].uci,
          sacrifice: i - 1 < sacrifices.length ? sacrifices[i - 1] : 0);
      if (t.label == 'Best' || t.label == 'Brilliant' || t.label == 'Great') {
        setState(() => cursor = i);
        return;
      }
    }
  }

  Widget _moveChip(String text, {bool current = false, MoveTag? tag}) => Container(
        margin: const EdgeInsets.symmetric(horizontal: 5),
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
        decoration: BoxDecoration(
          color: current ? kLime.withValues(alpha: .14) : const Color(0x14FFFFFF),
          borderRadius: BorderRadius.circular(7),
          border: current ? const Border(bottom: BorderSide(color: kLime, width: 2)) : null,
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (tag != null) ...[
            Image.asset(tag.asset, width: 14, height: 14),
            const SizedBox(width: 4),
          ],
          Text(text,
              style: TextStyle(
                  color: current ? kLime : kTx,
                  fontSize: current ? 13.5 : 12.5,
                  fontWeight: current ? FontWeight.w900 : FontWeight.w600)),
        ]),
      );

  Widget _action(IconData icon, String label, VoidCallback? onTap, {bool primary = false}) => Expanded(
        child: GestureDetector(
          onTap: onTap,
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
                      color: primary ? const Color(0xFF12100F) : kTx2,
                      fontSize: 10,
                      fontWeight: FontWeight.w800)),
            ]),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final pos = _positionAt(cursor);
    final tag = _tag;
    final white = cursor.isEven;
    final shown = cursor < evals.length ? evals[cursor] : null;
    final barFraction = shown == null ? 0.5 : expectedPoints(shown).clamp(0.05, 0.95);
    final best = cursor < bests.length ? bests[cursor] : null;
    final acc = <bool, double>{
      true: accuracyFor(evals, true),
      false: accuracyFor(evals, false),
    };
    final counts = <bool, Map<String, int>>{
      true: countTags(evals, sacrifices, true),
      false: countTags(evals, sacrifices, false),
    };
    return FitScale(
      child: Scaffold(
      backgroundColor: kBg,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 8, 14, 10),
          child: LayoutBuilder(builder: (ctx, cons) {
            // the board is the full width of the screen, like chess.com, and
            // every square is a perfect square whatever the phone size is
            final cell =
                ((MediaQuery.of(context).size.width - 16) / 8).floorToDouble();
            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                GestureDetector(
                  key: const Key('review_back'),
                  onTap: () => Navigator.pop(context),
                  child: const Icon(Icons.arrow_forward, color: kTx, size: 22),
                ),
                const SizedBox(width: 12),
                const Text('مراجعة المباراة',
                    style: TextStyle(color: kTx, fontSize: 17, fontWeight: FontWeight.w900)),
                const Spacer(),
                if (running) const Text('بيحلّل…', style: TextStyle(color: kTx2, fontSize: 11)),
                const SizedBox(width: 8),
                Icon(showLine ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                    color: kTx2, size: 20),
              ]),
              const SizedBox(height: 8),
              Row(children: [
                Text(_evalText, style: const TextStyle(color: kTx, fontSize: 12, fontWeight: FontWeight.w900)),
                const SizedBox(width: 8),
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(99),
                    child: SizedBox(
                      height: 9,
                      child: Row(children: [
                        Expanded(
                          flex: (barFraction * 1000).round(),
                          child: Container(color: white ? kTx : kTx2),
                        ),
                        Expanded(
                          flex: 1000 - (barFraction * 1000).round(),
                          child: Container(color: const Color(0x33FFFFFF)),
                        ),
                      ]),
                    ),
                  ),
                ),
              ]),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(11),
                decoration: cardDeco(r: 16),
                child: Row(children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(2),
                    child: Image.asset('assets/avatars/${kAvatars[0]}.png',
                        width: 48, height: 48, fit: BoxFit.cover),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        if (tag != null) ...[
                          Image.asset(tag.asset, width: 17, height: 17),
                          const SizedBox(width: 5),
                        ],
                        Text(cursor == 0 ? 'بداية المباراة' : '${(cursor + 1) ~/ 2}. ${widget.sans.length >= cursor ? widget.sans[cursor - 1] : widget.moves[cursor - 1].uci}',
                            style: const TextStyle(color: kTx, fontSize: 13.5, fontWeight: FontWeight.w900)),
                        const SizedBox(width: 6),
                        pill(_evalText, kLime),
                      ]),
                      const SizedBox(height: 2),
                      Text(_coachLine(tag, cursor),
                          style: const TextStyle(color: kTx2, fontSize: 11, height: 1.4)),
                    ]),
                  ),
                ]),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                height: cell * 8,
                child: OverflowBox(
                  minWidth: 0,
                  maxWidth: double.infinity,
                  alignment: Alignment.center,
                  child: _BoardView(chess: pos, cell: cell, whiteAtBottom: widget.whiteAtBottom),
                ),
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(vertical: 6),
                decoration: BoxDecoration(
                  color: const Color(0xFF1D1B1A),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: kLine),
                ),
                child: Row(children: [
                  IconButton(
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
                    onPressed: cursor > 0 ? () => setState(() => cursor--) : null,
                    icon: const Icon(Icons.chevron_left, color: kTx2, size: 20),
                  ),
                  Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                        for (var i = math.max(0, cursor - 2);
                            i <= math.min(widget.moves.length - 1, cursor + 1);
                            i++)
                          _moveChip('${(i + 2) ~/ 2}. ${widget.sans[i]}',
                              current: i == cursor - 1,
                              tag: i == cursor - 1 ? tag : null),
                      ]),
                    ),
                  ),
                  IconButton(
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
                    onPressed: cursor < widget.moves.length ? () => setState(() => cursor++) : null,
                    icon: const Icon(Icons.chevron_right, color: kTx2, size: 20),
                  ),
                ]),
              ),
              const SizedBox(height: 8),
              Expanded(
                child: SingleChildScrollView(
                  child: Column(children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
                      decoration: cardDeco(r: 16),
                      child: Column(children: [
                        Row(children: [
                          const Text('الدقة', style: TextStyle(color: kTx2, fontSize: 11)),
                          const Spacer(),
                          Text(acc[true]!.toStringAsFixed(1),
                              style: const TextStyle(color: kLime, fontSize: 15, fontWeight: FontWeight.w900)),
                          const SizedBox(width: 10),
                          Text(acc[false]!.toStringAsFixed(1),
                              style: const TextStyle(color: kCoral, fontSize: 15, fontWeight: FontWeight.w900)),
                        ]),
                        const SizedBox(height: 7),
                        Row(children: [
                          _count('أفضل', counts, 'Best', kBest),
                          _count('ممتاز', counts, 'Excellent', kExcellent),
                          _count('جيد', counts, 'Good', kGood),
                          _count('خطأ', counts, 'Mistake', kMistake),
                          _count('فادح', counts, 'Blunder', kBlunder),
                        ]),
                      ]),
                    ),
                    if (showLine) ...[
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.all(11),
                        decoration: cardDeco(r: 16),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Row(children: [
                            const Text('أفضل خط',
                                style: TextStyle(color: kTx, fontSize: 12.5, fontWeight: FontWeight.w800)),
                            const Spacer(),
                            if (cursor < depths.length && depths[cursor] != null)
                              pill('عمق ${depths[cursor]}', kTx2),
                          ]),
                          const SizedBox(height: 7),
                          Row(children: [
                            if (best != null)
                              Text(sanFromUci(widget.moves, cursor, best),
                                  style: const TextStyle(color: kTx, fontSize: 12.5))
                            else
                              const Text('مفيش خط محسوب',
                                  style: TextStyle(color: kTx2, fontSize: 12)),
                            const SizedBox(width: 8),
                            pill(_evalText, kLime),
                          ]),
                        ]),
                      ),
                    ],
                  ]),
                ),
              ),
              Row(children: [
                _action(Icons.visibility_outlined, 'عرض',
                    () => setState(() => showLine = !showLine)),
                _action(Icons.star_border_rounded, 'أفضل نقلة', _jumpToBest),
                _action(Icons.replay_rounded, 'إعادة', () => setState(() => cursor = 0)),
                _action(Icons.chevron_left, 'التالي', _jumpToImportant, primary: true),
              ]),
            ]);
          }),
        ),
      ),
    ));
  }

  String _coachLine(MoveTag? tag, int at) {
    if (at == 0) return 'اضغط «التالي» عشان تروح على أول نقلة مهمة.';
    switch (tag?.label) {
      case 'Book':
        return 'نقلة من كتب الافتتاحيات.';
      case 'Best':
        return 'أفضل نقلة في الوضع.';
      case 'Excellent':
        return 'قريبة جدًا من الأفضل.';
      case 'Good':
        return 'نقلة معقولة ومش خسرت حاجة.';
      case 'Great':
        return 'نقلة غيّرت مسار المباراة.';
      case 'Brilliant':
        return 'تضحية سليمة والمكسب بتاعها واضح.';
      case 'Inaccuracy':
        return 'نقلة ضعيفة شوية — كان فيه أحسن.';
      case 'Mistake':
        return 'غلطة بتوحّل الوضع عليك.';
      case 'Miss':
        return 'فاتتك فرصة كانت هتكسبك.';
      case 'Blunder':
        return 'غلطة كبيرة — بتخسر مادة أو المباراة.';
      default:
        return '';
    }
  }

  Widget _count(String label, Map<bool, Map<String, int>> counts, String key, MoveTag tag) {
    final w = counts[true]![key] ?? 0;
    final b = counts[false]![key] ?? 0;
    return Expanded(
      child: Column(children: [
        Text(label, style: const TextStyle(color: kTx2, fontSize: 9)),
        const SizedBox(height: 3),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          Image.asset(tag.asset, width: 15, height: 15),
          const SizedBox(width: 3),
          Text('$w/$b', style: const TextStyle(color: kTx, fontSize: 12, fontWeight: FontWeight.w800)),
        ]),
      ]),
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
