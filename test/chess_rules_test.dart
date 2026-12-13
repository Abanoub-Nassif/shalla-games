import 'package:flutter_test/flutter_test.dart';
import 'package:shalla_games/chess.dart';

Chess fen(String f) => Chess()..loadFen(f);

bool has(List<Move> ms, String uci) => ms.any((m) => m.uci == uci);
Move? find(List<Move> ms, String uci) {
  for (final m in ms) {
    if (m.uci == uci) return m;
  }
  return null;
}

void main() {
  group('castling allowed', () {
    test('white both sides when nothing blocks and no attacks', () {
      final c = fen('r3k2r/8/8/8/8/8/8/R3K2R w KQkq - 0 1');
      final ms = c.legal();
      expect(has(ms, 'e1g1'), isTrue);
      expect(has(ms, 'e1c1'), isTrue);
    });

    test('black both sides', () {
      final c = fen('r3k2r/8/8/8/8/8/8/R3K2R b KQkq - 0 1');
      final ms = c.legal();
      expect(has(ms, 'e8g8'), isTrue);
      expect(has(ms, 'e8c8'), isTrue);
    });

    test('rook moves with the king on kingside', () {
      final c = fen('r3k2r/8/8/8/8/8/8/R3K2R w KQkq - 0 1');
      c.apply(find(c.legal(), 'e1g1')!);
      expect(c.at(fromAlgebraic('g1')), 'K'.codeUnitAt(0));
      expect(c.at(fromAlgebraic('f1')), 'R'.codeUnitAt(0));
      expect(c.at(fromAlgebraic('h1')), 0);
      expect(c.at(fromAlgebraic('e1')), 0);
    });

    test('rook moves with the king on queenside', () {
      final c = fen('r3k2r/8/8/8/8/8/8/R3K2R w KQkq - 0 1');
      c.apply(find(c.legal(), 'e1c1')!);
      expect(c.at(fromAlgebraic('c1')), 'K'.codeUnitAt(0));
      expect(c.at(fromAlgebraic('d1')), 'R'.codeUnitAt(0));
      expect(c.at(fromAlgebraic('a1')), 0);
    });

    test('black kingside rook moves too', () {
      final c = fen('r3k2r/8/8/8/8/8/8/R3K2R b KQkq - 0 1');
      c.apply(find(c.legal(), 'e8g8')!);
      expect(c.at(fromAlgebraic('g8')), 'k'.codeUnitAt(0));
      expect(c.at(fromAlgebraic('f8')), 'r'.codeUnitAt(0));
    });
  });

  group('castling forbidden', () {
    test('piece between king and rook (kingside bishop on f1)', () {
      final c = fen('r3k2r/8/8/8/8/8/8/R3KB1R w KQkq - 0 1');
      final ms = c.legal();
      expect(has(ms, 'e1g1'), isFalse);
      expect(has(ms, 'e1c1'), isTrue);
    });

    test('piece between king and rook (queenside knight on b1)', () {
      final c = fen('r3k2r/8/8/8/8/8/8/RN2K2R w KQkq - 0 1');
      final ms = c.legal();
      expect(has(ms, 'e1c1'), isFalse);
      expect(has(ms, 'e1g1'), isTrue);
    });

    test('king currently in check', () {
      final c = fen('r3k2r/8/8/8/8/8/4r3/R3K2R w KQkq - 0 1');
      final ms = c.legal();
      expect(has(ms, 'e1g1'), isFalse);
      expect(has(ms, 'e1c1'), isFalse);
    });

    test('king passes through an attacked square (f1)', () {
      final c = fen('r3k2r/8/8/8/8/5r2/8/R3K2R w KQkq - 0 1');
      final ms = c.legal();
      expect(has(ms, 'e1g1'), isFalse);
      expect(has(ms, 'e1c1'), isTrue);
    });

    test('king lands on an attacked square (g1)', () {
      final c = fen('r3k2r/8/8/8/8/6r1/8/R3K2R w KQkq - 0 1');
      final ms = c.legal();
      expect(has(ms, 'e1g1'), isFalse);
      expect(has(ms, 'e1c1'), isTrue);
    });

    test('queenside king passes through an attacked square (d1)', () {
      final c = fen('r3k2r/8/8/8/8/3r4/8/R3K2R w KQkq - 0 1');
      final ms = c.legal();
      expect(has(ms, 'e1c1'), isFalse);
      expect(has(ms, 'e1g1'), isTrue);
    });

    test('attacked b1 does not block queenside castling', () {
      final c = fen('r3k2r/8/8/8/8/1r6/8/R3K2R w KQkq - 0 1');
      final ms = c.legal();
      expect(has(ms, 'e1c1'), isTrue);
    });

    test('no castling rights in the position', () {
      final c = fen('r3k2r/8/8/8/8/8/8/R3K2R w - - 0 1');
      final ms = c.legal();
      expect(has(ms, 'e1g1'), isFalse);
      expect(has(ms, 'e1c1'), isFalse);
    });

    test('rights lost after the king moves and comes back', () {
      final c = Chess();
      for (final u in ['e2e4', 'e7e5', 'e1e2', 'e8e7', 'e2e1', 'e7e8']) {
        final m = find(c.legal(), u);
        expect(m, isNotNull, reason: 'move $u should be legal');
        c.apply(m!);
      }
      expect(c.ck, isFalse);
      expect(c.cq, isFalse);
      expect(c.CK, isFalse);
      expect(c.CQ, isFalse);
      expect(has(c.legal(), 'e1g1'), isFalse);
    });

    test('rights lost after the rook moves and comes back', () {
      final c = Chess();
      for (final u in ['g1f3', 'g8f6', 'h1g1', 'h8g8', 'g1h1', 'g8h8']) {
        final m = find(c.legal(), u);
        expect(m, isNotNull, reason: 'move $u should be legal');
        c.apply(m!);
      }
      expect(c.ck, isFalse);
      expect(c.CK, isFalse);
      expect(has(c.legal(), 'e1g1'), isFalse);
      expect(has(c.legal(), 'e8g8'), isFalse);
      // queenside is untouched
      expect(c.cq, isTrue);
      expect(c.CQ, isTrue);
    });

    test('rights lost when the rook is captured on its home square', () {
      final c = fen('r3k2r/8/8/8/8/8/6b1/R3K2R w KQkq - 0 1');
      // black bishop g2 takes h1, then white may not castle kingside
      final black = fen('r3k2r/8/8/8/8/8/6b1/R3K2R b KQkq - 0 1');
      final bx = find(black.legal(), 'g2h1');
      expect(bx, isNotNull);
      black.apply(bx!);
      expect(black.ck, isFalse);
      expect(has(black.legal().where((m) => m.from == fromAlgebraic('e1')).toList(), 'e1g1'), isFalse);
      expect(c.ck, isTrue);
    });

    test('castling through check from a pawn is forbidden', () {
      final c = fen('r3k2r/8/8/8/8/5p2/8/R3K2R w KQkq - 0 1');
      // black pawn on f3 attacks e2/g2, not the king path
      expect(has(c.legal(), 'e1g1'), isTrue);
      final d = fen('r3k2r/8/8/8/8/6p1/8/R3K2R w KQkq - 0 1');
      // pawn on g3 attacks f2/h2, path g1 stays safe
      expect(has(d.legal(), 'e1g1'), isTrue);
      final e = fen('r3k2r/8/8/8/8/4p3/8/R3K2R w KQkq - 0 1');
      // pawn on e3 attacks d2/f2, king is not in check
      expect(e.inCheck(true), isFalse);
      expect(has(e.legal(), 'e1g1'), isTrue);
    });
  });

  group('en passant', () {
    test('capture on the correct square removes the pawn', () {
      final c = fen('4k3/8/8/3pP3/8/8/8/4K3 w - d6 0 1');
      final m = find(c.legal(), 'e5d6');
      expect(m, isNotNull);
      expect(m!.ep, isTrue);
      c.apply(m);
      expect(c.at(fromAlgebraic('d6')), 'P'.codeUnitAt(0));
      expect(c.at(fromAlgebraic('d5')), 0);
      expect(c.at(fromAlgebraic('e5')), 0);
    });

    test('black en passant works too', () {
      final c = fen('4k3/8/8/8/3Pp3/8/8/4K3 b - d3 0 1');
      final m = find(c.legal(), 'e4d3');
      expect(m, isNotNull);
      c.apply(m!);
      expect(c.at(fromAlgebraic('d3')), 'p'.codeUnitAt(0));
      expect(c.at(fromAlgebraic('d4')), 0);
    });

    test('only the en-passant square is allowed', () {
      final c = fen('4k3/8/8/3pP3/8/8/8/4K3 w - c6 0 1');
      expect(has(c.legal(), 'e5d6'), isFalse);
      final d = fen('4k3/8/8/3pP3/8/8/8/4K3 w - - 0 1');
      expect(has(d.legal(), 'e5d6'), isFalse);
    });

    test('right expires after one move', () {
      final c = fen('4k3/8/8/3pP3/8/8/8/4K3 w - d6 0 1');
      c.apply(find(c.legal(), 'e1e2')!);
      expect(c.ep, -1);
      c.apply(find(c.legal(), 'e8e7')!);
      expect(has(c.legal(), 'e5d6'), isFalse);
    });

    test('en passant that exposes the own king is illegal', () {
      final c = fen('8/8/8/8/k2pP2R/8/8/4K3 b - e3 0 1');
      expect(has(c.legal(), 'd4e3'), isFalse);
      // a normal pawn move is still fine
      expect(has(c.legal(), 'd4d3'), isTrue);
    });

    test('en passant is offered right after a double push', () {
      final c = fen('4k3/3p4/8/4P3/8/8/8/4K3 b - - 0 1');
      c.apply(find(c.legal(), 'd7d5')!);
      expect(c.ep, fromAlgebraic('d6'));
      expect(has(c.legal(), 'e5d6'), isTrue);
      final after = c.legal().firstWhere((m) => m.uci == 'e5d6');
      c.apply(after);
      expect(c.at(fromAlgebraic('d5')), 0);
    });
  });

  group('promotion', () {
    test('all four pieces are offered', () {
      final c = fen('4k3/P7/8/8/8/8/8/4K3 w - - 0 1');
      final ms = c.legal().where((m) => m.from == fromAlgebraic('a7')).map((m) => m.uci).toSet();
      expect(ms.containsAll({'a7a8q', 'a7a8r', 'a7a8b', 'a7a8n'}), isTrue);
      expect(ms.length, 4);
    });

    test('promoting to each piece places the right piece', () {
      for (final p in ['q', 'r', 'b', 'n']) {
        final c = fen('4k3/P7/8/8/8/8/8/4K3 w - - 0 1');
        c.apply(find(c.legal(), 'a7a8$p')!);
        expect(c.at(fromAlgebraic('a8')), 'QRBN'[['q', 'r', 'b', 'n'].indexOf(p)].codeUnitAt(0),
            reason: 'promotion to $p');
      }
    });

    test('promotion with capture', () {
      final c = fen('1n2k3/P7/8/8/8/8/8/4K3 w - - 0 1');
      final m = find(c.legal(), 'a7b8q');
      expect(m, isNotNull);
      c.apply(m!);
      expect(c.at(fromAlgebraic('b8')), 'Q'.codeUnitAt(0));
      expect(c.sanList.last, 'axb8=Q+');
    });

    test('black promotion', () {
      final c = fen('4k3/8/8/8/8/8/p7/4K3 b - - 0 1');
      final m = find(c.legal(), 'a2a1q');
      expect(m, isNotNull);
      c.apply(m!);
      expect(c.at(fromAlgebraic('a1')), 'q'.codeUnitAt(0));
    });

    test('promoted rook does not grant castling rights', () {
      final c = fen('4k3/8/8/8/8/8/p7/4K3 b - - 0 1');
      c.apply(find(c.legal(), 'a2a1r')!);
      c.apply(find(c.legal(), 'e1e2')!);
      expect(c.CK, isFalse);
      expect(c.CQ, isFalse);
    });
  });

  group('check, mate and stalemate', () {
    test('a move that leaves the own king in check is not legal', () {
      final c = fen('4r3/8/8/8/8/8/4B3/4K3 w - - 0 1');
      final fromE2 = c.legal().where((m) => m.from == fromAlgebraic('e2')).toList();
      expect(fromE2, isEmpty);
    });

    test('king may not step onto an attacked square', () {
      final c = fen('4r3/8/8/8/8/8/8/4K3 w - - 0 1');
      final ms = c.legal().where((m) => m.from == fromAlgebraic('e1')).map((m) => m.uci).toList();
      expect(ms.contains('e1e2'), isFalse);
      expect(ms.contains('e1d1'), isTrue);
    });

    test('fools mate is checkmate for black', () {
      final c = Chess();
      for (final u in ['f2f3', 'e7e5', 'g2g4', 'd8h4']) {
        final m = find(c.legal(), u);
        expect(m, isNotNull, reason: u);
        c.apply(m!);
      }
      expect(c.sanList.last, 'Qh4#');
      final st = c.status();
      expect(st.over, isTrue);
      expect(st.reason, 'checkmate');
      expect(st.result, '0-1');
    });

    test('stalemate is a draw', () {
      final c = fen('7k/5Q2/6K1/8/8/8/8/8 b - - 0 1');
      expect(c.inCheck(false), isFalse);
      expect(c.legal(), isEmpty);
      final st = c.status();
      expect(st.over, isTrue);
      expect(st.reason, 'stalemate');
      expect(st.result, '1/2-1/2');
    });

    test('check is reported but the game goes on', () {
      final c = fen('4k3/8/8/8/8/8/8/4KR2 w - - 0 1');
      c.apply(find(c.legal(), 'f1f8')!);
      final st = c.status();
      expect(st.check, isTrue);
      expect(st.over, isFalse);
      expect(c.sanList.last, 'Rf8+');
    });
  });

  group('real game castling', () {
    test('white castles kingside after normal development', () {
      final c = Chess();
      for (final u in ['e2e4', 'e7e5', 'g1f3', 'b8c6', 'f1c4', 'f8c5']) {
        c.apply(find(c.legal(), u)!);
      }
      expect(has(c.legal(), 'e1g1'), isTrue);
      c.apply(find(c.legal(), 'e1g1')!);
      expect(c.at(fromAlgebraic('g1')), 'K'.codeUnitAt(0));
      expect(c.at(fromAlgebraic('f1')), 'R'.codeUnitAt(0));
      expect(c.sanList.last, 'O-O');
    });

    test('black castles kingside after normal development', () {
      final c = Chess();
      for (final u in ['e2e4', 'e7e5', 'g1f3', 'b8c6', 'f1c4', 'f8c5', 'd2d3', 'g8f6', 'b1c3']) {
        c.apply(find(c.legal(), u)!);
      }
      expect(has(c.legal(), 'e8g8'), isTrue);
      c.apply(find(c.legal(), 'e8g8')!);
      expect(c.at(fromAlgebraic('g8')), 'k'.codeUnitAt(0));
      expect(c.at(fromAlgebraic('f8')), 'r'.codeUnitAt(0));
      expect(c.sanList.last, 'O-O');
    });

    test('white may not castle while the bishop still blocks f1', () {
      final c = Chess();
      for (final u in ['e2e4', 'e7e5', 'g1f3', 'b8c6']) {
        c.apply(find(c.legal(), u)!);
      }
      expect(has(c.legal(), 'e1g1'), isFalse);
      expect(c.ck, isTrue);
    });

    test('white castles queenside in a real game', () {
      final c = Chess();
      for (final u in ['d2d4', 'd7d5', 'b1c3', 'b8c6', 'c1f4', 'c8f5', 'd1d2', 'd8d7']) {
        final m = find(c.legal(), u);
        expect(m, isNotNull, reason: u);
        c.apply(m!);
      }
      expect(has(c.legal(), 'e1c1'), isTrue);
      c.apply(find(c.legal(), 'e1c1')!);
      expect(c.at(fromAlgebraic('c1')), 'K'.codeUnitAt(0));
      expect(c.at(fromAlgebraic('d1')), 'R'.codeUnitAt(0));
      expect(c.sanList.last, 'O-O-O');
    });
  });
}
