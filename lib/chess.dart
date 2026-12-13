/// Chess rules: full legality, castling, en passant, promotion, draw detection.
/// Board index 0 = a8 ... 63 = h1. Uppercase = white.
class Move {
  final int from, to;
  final int promo; // 0 or 'Q','R','B','N'
  final bool ep, castle;
  const Move(this.from, this.to, {this.promo = 0, this.ep = false, this.castle = false});
  String get uci =>
      sq(from) + sq(to) + (promo == 0 ? '' : String.fromCharCode(promo).toLowerCase());
  @override
  String toString() => uci;
}

String sq(int i) => '${String.fromCharCode(97 + (i % 8))}${8 - (i ~/ 8)}';
int fromAlgebraic(String s) {
  if (s.length < 2) return -1;
  final c = s.codeUnitAt(0) - 97, r = s.codeUnitAt(1) - 49;
  if (c < 0 || c > 7 || r < 0 || r > 7) return -1;
  return (7 - r) * 8 + c;
}
bool isWhite(int p) => p >= 65 && p <= 90;
bool isBlack(int p) => p >= 97 && p <= 122;
int colorOf(int p) => p == 0 ? 0 : (isWhite(p) ? 1 : -1); // 1 white, -1 black

class Status {
  final bool over;
  final String? result; // '1-0','0-1','1/2-1/2'
  final String? reason;
  final bool check;
  const Status(this.over, {this.result, this.reason, this.check = false});
}

class Chess {
  final List<int> b = List<int>.filled(64, 0);
  bool whiteToMove = true;
  bool ck = false, cq = false, CK = false, CQ = false;
  int ep = -1;
  int half = 0, full = 1;
  final List<String> sanList = [];

  Chess() {
    _setup();
  }

  void _setup() {
    const back = 'rnbqkbnr';
    for (var i = 0; i < 8; i++) {
      b[i] = back.codeUnitAt(i);
      b[8 + i] = 'p'.codeUnitAt(0);
      b[48 + i] = 'P'.codeUnitAt(0);
      b[56 + i] = back.toUpperCase().codeUnitAt(i);
    }
    whiteToMove = true;
    ck = cq = CK = CQ = true;
    ep = -1;
    half = 0;
    full = 1;
    sanList.clear();
  }

  /// Load a FEN position (board, side, castling rights, en-passant square).
  void loadFen(String fen) {
    final parts = fen.trim().split(RegExp(r'\s+'));
    for (var i = 0; i < 64; i++) {
      b[i] = 0;
    }
    var idx = 0;
    for (final ch in parts[0].split('')) {
      if (ch == '/') continue;
      final digit = int.tryParse(ch);
      if (digit != null) {
        idx += digit;
      } else {
        b[idx++] = ch.codeUnitAt(0);
      }
    }
    whiteToMove = parts.length < 2 || parts[1] == 'w';
    final rights = parts.length < 3 ? '-' : parts[2];
    ck = rights.contains('K');
    cq = rights.contains('Q');
    CK = rights.contains('k');
    CQ = rights.contains('q');
    ep = (parts.length < 4 || parts[3] == '-') ? -1 : fromAlgebraic(parts[3]);
    half = parts.length < 5 ? 0 : (int.tryParse(parts[4]) ?? 0);
    full = parts.length < 6 ? 1 : (int.tryParse(parts[5]) ?? 1);
    sanList.clear();
  }

  Chess clone() {
    final c = Chess();
    for (var i = 0; i < 64; i++) c.b[i] = b[i];
    c.whiteToMove = whiteToMove;
    c.ck = ck; c.cq = cq; c.CK = CK; c.CQ = CQ;
    c.ep = ep; c.half = half; c.full = full;
    return c;
  }

  int at(int i) => b[i];
  bool get white => whiteToMove;

  static int rowOf(int i) => i ~/ 8;
  static int colOf(int i) => i % 8;

  bool inCheck(bool whiteSide) {
    final king = whiteSide ? 'K'.codeUnitAt(0) : 'k'.codeUnitAt(0);
    var k = -1;
    for (var i = 0; i < 64; i++) {
      if (b[i] == king) { k = i; break; }
    }
    if (k < 0) return false;
    return attacked(k, whiteSide ? -1 : 1);
  }

  bool attacked(int sqi, int byWhite) {
    final r = rowOf(sqi), c = colOf(sqi);
    // pawns
    final pr = r + (byWhite == 1 ? 1 : -1);
    if (pr >= 0 && pr < 8) {
      for (final dc in [-1, 1]) {
        final cc = c + dc;
        if (cc < 0 || cc > 7) continue;
        final p = b[pr * 8 + cc];
        if (p != 0 && colorOf(p) == byWhite && (p | 32) == 'p'.codeUnitAt(0)) return true;
      }
    }
    // knights
    const kn = [[-2, -1], [-2, 1], [-1, -2], [-1, 2], [1, -2], [1, 2], [2, -1], [2, 1]];
    for (final d in kn) {
      final rr = r + d[0], cc = c + d[1];
      if (rr < 0 || rr > 7 || cc < 0 || cc > 7) continue;
      final p = b[rr * 8 + cc];
      if (p != 0 && colorOf(p) == byWhite && (p | 32) == 'n'.codeUnitAt(0)) return true;
    }
    // king
    for (var dr = -1; dr <= 1; dr++) {
      for (var dc = -1; dc <= 1; dc++) {
        if (dr == 0 && dc == 0) continue;
        final rr = r + dr, cc = c + dc;
        if (rr < 0 || rr > 7 || cc < 0 || cc > 7) continue;
        final p = b[rr * 8 + cc];
        if (p != 0 && colorOf(p) == byWhite && (p | 32) == 'k'.codeUnitAt(0)) return true;
      }
    }
    // sliding
    const diag = [[-1, -1], [-1, 1], [1, -1], [1, 1]];
    for (final d in diag) {
      var rr = r + d[0], cc = c + d[1];
      while (rr >= 0 && rr < 8 && cc >= 0 && cc < 8) {
        final p = b[rr * 8 + cc];
        if (p != 0) {
          if (colorOf(p) == byWhite) {
            final t = p | 32;
            if (t == 'b'.codeUnitAt(0) || t == 'q'.codeUnitAt(0)) return true;
          }
          break;
        }
        rr += d[0]; cc += d[1];
      }
    }
    const orth = [[-1, 0], [1, 0], [0, -1], [0, 1]];
    for (final d in orth) {
      var rr = r + d[0], cc = c + d[1];
      while (rr >= 0 && rr < 8 && cc >= 0 && cc < 8) {
        final p = b[rr * 8 + cc];
        if (p != 0) {
          if (colorOf(p) == byWhite) {
            final t = p | 32;
            if (t == 'r'.codeUnitAt(0) || t == 'q'.codeUnitAt(0)) return true;
          }
          break;
        }
        rr += d[0]; cc += d[1];
      }
    }
    return false;
  }

  List<Move> _pseudo() {
    final out = <Move>[];
    final me = whiteToMove ? 1 : -1;
    for (var i = 0; i < 64; i++) {
      final p = b[i];
      if (p == 0 || colorOf(p) != me) continue;
      final t = p | 32;
      final r = rowOf(i), c = colOf(i);
      if (t == 'p'.codeUnitAt(0)) {
        final dir = me == 1 ? -1 : 1;
        final startRow = me == 1 ? 6 : 1;
        final lastRow = me == 1 ? 0 : 7;
        final r1 = r + dir;
        if (r1 >= 0 && r1 < 8 && b[r1 * 8 + c] == 0) {
          _addPawn(out, i, r1 * 8 + c, r1 == lastRow);
          final r2 = r + 2 * dir;
          if (r == startRow && b[r2 * 8 + c] == 0) out.add(Move(i, r2 * 8 + c));
        }
        for (final dc in [-1, 1]) {
          final cc = c + dc;
          if (cc < 0 || cc > 7 || r1 < 0 || r1 > 7) continue;
          final to = r1 * 8 + cc;
          final q = b[to];
          if (q != 0 && colorOf(q) != me) _addPawn(out, i, to, r1 == lastRow);
          else if (q == 0 && to == ep) out.add(Move(i, to, ep: true));
        }
      } else if (t == 'n'.codeUnitAt(0)) {
        const kn = [[-2, -1], [-2, 1], [-1, -2], [-1, 2], [1, -2], [1, 2], [2, -1], [2, 1]];
        for (final d in kn) {
          final rr = r + d[0], cc = c + d[1];
          if (rr < 0 || rr > 7 || cc < 0 || cc > 7) continue;
          final to = rr * 8 + cc;
          if (b[to] == 0 || colorOf(b[to]) != me) out.add(Move(i, to));
        }
      } else if (t == 'k'.codeUnitAt(0)) {
        for (var dr = -1; dr <= 1; dr++) {
          for (var dc = -1; dc <= 1; dc++) {
            if (dr == 0 && dc == 0) continue;
            final rr = r + dr, cc = c + dc;
            if (rr < 0 || rr > 7 || cc < 0 || cc > 7) continue;
            final to = rr * 8 + cc;
            if (b[to] == 0 || colorOf(b[to]) != me) out.add(Move(i, to));
          }
        }
        // castling: king and rook untouched, squares empty, king not through check
        final homeRow = me == 1 ? 7 : 0;
        final base = homeRow * 8; // a1 = 56 for white, a8 = 0 for black
        if (i == base + 4) {
          final canK = me == 1 ? ck : CK;
          final canQ = me == 1 ? cq : CQ;
          final kingOk = !attacked(base + 4, -me);
          if (canK && b[base + 5] == 0 && b[base + 6] == 0 &&
              (b[base + 7] | 32) == 'r'.codeUnitAt(0) &&
              kingOk && !attacked(base + 5, -me) && !attacked(base + 6, -me)) {
            out.add(Move(i, base + 6, castle: true));
          }
          if (canQ && b[base + 3] == 0 && b[base + 2] == 0 && b[base + 1] == 0 &&
              (b[base] | 32) == 'r'.codeUnitAt(0) &&
              kingOk && !attacked(base + 3, -me) && !attacked(base + 2, -me)) {
            out.add(Move(i, base + 2, castle: true));
          }
        }
      } else {
        final dirs = t == 'b'.codeUnitAt(0)
            ? [[-1, -1], [-1, 1], [1, -1], [1, 1]]
            : t == 'r'.codeUnitAt(0)
                ? [[-1, 0], [1, 0], [0, -1], [0, 1]]
                : [[-1, -1], [-1, 1], [1, -1], [1, 1], [-1, 0], [1, 0], [0, -1], [0, 1]];
        for (final d in dirs) {
          var rr = r + d[0], cc = c + d[1];
          while (rr >= 0 && rr < 8 && cc >= 0 && cc < 8) {
            final to = rr * 8 + cc;
            if (b[to] != 0) {
              if (colorOf(b[to]) != me) out.add(Move(i, to));
              break;
            }
            out.add(Move(i, to));
            rr += d[0]; cc += d[1];
          }
        }
      }
    }
    return out;
  }

  void _addPawn(List<Move> out, int from, int to, bool last) {
    if (last) {
      for (final p in ['Q', 'R', 'B', 'N']) out.add(Move(from, to, promo: p.codeUnitAt(0)));
    } else {
      out.add(Move(from, to));
    }
  }

  List<Move> legal() {
    final me = whiteToMove ? 1 : -1;
    final res = <Move>[];
    for (final m in _pseudo()) {
      final c = clone();
      c.applyRaw(m);
      if (!c.inCheck(me == 1)) res.add(m);
    }
    return res;
  }

  void applyRaw(Move m) {
    final p = b[m.from];
    final me = colorOf(p);
    final wasPawn = (p | 32) == 'p'.codeUnitAt(0);
    if (wasPawn && (rowOf(m.from) - rowOf(m.to)).abs() == 2) {
      ep = (rowOf(m.from) + rowOf(m.to)) ~/ 2 * 8 + colOf(m.from);
    } else {
      ep = -1;
    }
    b[m.to] = m.promo != 0 ? (me == 1 ? m.promo : m.promo + 32) : p;
    b[m.from] = 0;
    if (m.ep) b[(rowOf(m.to) + (me == 1 ? 1 : -1)) * 8 + colOf(m.to)] = 0;
    if (m.castle) {
      if (m.to == 62) { b[61] = b[63]; b[63] = 0; }
      if (m.to == 58) { b[59] = b[56]; b[56] = 0; }
      if (m.to == 6) { b[5] = b[7]; b[7] = 0; }
      if (m.to == 2) { b[3] = b[0]; b[0] = 0; }
    }
    if (p == 75) { ck = cq = false; }           // 'K'
    if (p == 107) { CK = CQ = false; }          // 'k'
    if (m.from == 63 || m.to == 63) ck = false;
    if (m.from == 56 || m.to == 56) cq = false;
    if (m.from == 7 || m.to == 7) CK = false;
    if (m.from == 0 || m.to == 0) CQ = false;
    half = (wasPawn || b[m.to] != 0) ? 0 : half + 1;
    if (!whiteToMove) full++;
    whiteToMove = !whiteToMove;
  }

  String apply(Move m) {
    final san = sanFor(m);
    applyRaw(m);
    sanList.add(san);
    return san;
  }

  String fenKey() {
    final sb = StringBuffer();
    for (final p in b) sb.write(p == 0 ? '.' : String.fromCharCode(p));
    sb.write(whiteToMove ? 'w' : 'b');
    sb.write('${ck ? 1 : 0}${cq ? 1 : 0}${CK ? 1 : 0}${CQ ? 1 : 0}');
    sb.write(ep);
    return sb.toString();
  }

  String sanFor(Move m) {
    final p = b[m.from];
    final t = (p | 32);
    if (m.castle) {
      final base = m.to == 62 || m.to == 6 ? 'O-O' : 'O-O-O';
      final c = clone();
      c.applyRaw(m);
      return base + (c.inCheck(c.whiteToMove) ? (c.legal().isEmpty ? '#' : '+') : '');
    }
    final cap = b[m.to] != 0 || m.ep;
    final sb = StringBuffer();
    if (t == 'p'.codeUnitAt(0)) {
      if (cap) sb.write('${String.fromCharCode(97 + colOf(m.from))}x');
      sb.write(sq(m.to));
      if (m.promo != 0) sb.write('=${String.fromCharCode(m.promo)}');
    } else {
      sb.write(String.fromCharCode(t).toUpperCase());
      final amb = _pseudo().where((o) => o.to == m.to && o.from != m.from && (b[o.from] | 32) == t).toList();
      if (amb.isNotEmpty) {
        var sameFile = false, sameRank = false;
        for (final o in amb) {
          if (colOf(o.from) == colOf(m.from)) sameFile = true;
          if (rowOf(o.from) == rowOf(m.from)) sameRank = true;
        }
        if (!sameFile) sb.write(String.fromCharCode(97 + colOf(m.from)));
        else if (!sameRank) sb.write('${8 - rowOf(m.from)}');
        else sb.write(sq(m.from));
      }
      if (cap) sb.write('x');
      sb.write(sq(m.to));
    }
    final c = clone();
    c.applyRaw(m);
    if (c.inCheck(c.whiteToMove)) sb.write(c.legal().isEmpty ? '#' : '+');
    return sb.toString();
  }

  Status status({int repetition = 0}) {
    final has = legal().isNotEmpty;
    final chk = inCheck(whiteToMove);
    if (!has) {
      if (chk) return Status(true, result: whiteToMove ? '0-1' : '1-0', reason: 'checkmate', check: true);
      return const Status(true, result: '1/2-1/2', reason: 'stalemate');
    }
    if (half >= 100) return const Status(true, result: '1/2-1/2', reason: 'fifty-move');
    if (repetition >= 3) return const Status(true, result: '1/2-1/2', reason: 'repetition');
    return Status(false, check: chk);
  }

  /// Simple material+mobility evaluation from white's point of view, used for
  /// the after-game review when the Stockfish engine is not bundled.
  int evaluate() {
    const val = {'p': 100, 'n': 320, 'b': 330, 'r': 500, 'q': 900, 'k': 0};
    var score = 0;
    for (final p in b) {
      if (p == 0) continue;
      final t = String.fromCharCode(p | 32);
      score += colorOf(p) * (val[t] ?? 0);
    }
    return score;
  }

  /// best reply by 2-ply search: returns [uci, scoreCp] for the side to move
  List<Object> bestMove({int depth = 2}) {
    final moves = legal();
    if (moves.isEmpty) return ['', 0];
    Move best = moves.first;
    var bestScore = whiteToMove ? -100000 : 100000;
    for (final m in moves) {
      final c = clone();
      c.applyRaw(m);
      final s = -_negamax(c, depth - 1, -100000, 100000);
      if (whiteToMove ? s > bestScore : s < bestScore) {
        bestScore = s;
        best = m;
      }
    }
    return [best.uci, bestScore];
  }

  int _negamax(Chess c, int depth, int alpha, int beta) {
    if (depth == 0) return c.whiteToMove ? c.evaluate() : -c.evaluate();
    final moves = c.legal();
    if (moves.isEmpty) return c.inCheck(c.whiteToMove) ? -99000 : 0;
    var best = c.whiteToMove ? -100000 : 100000;
    for (final m in moves) {
      final n = c.clone();
      n.applyRaw(m);
      final s = -_negamax(n, depth - 1, -beta, -alpha);
      if (c.whiteToMove ? s > best : s < best) best = s;
    }
    return best;
  }
}
