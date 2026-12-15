import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:shalla_games/analysis_page.dart';

/// The centipawn value that gives this many expected points.
int cpFor(double ep) => (math.log(ep / (1 - ep)) / 0.00368208).round();

/// Evaluations for one ply: the list is indexed by position, so the values that
/// matter sit at [index] (before the move) and [index + 1] (after it).
List<int?> evalsFor(int index, int before, int after) {
  final l = List<int?>.filled(index + 2, null);
  l[index] = before;
  l[index + 1] = after;
  return l;
}

void main() {
  test('expected points follow the win-probability curve', () {
    expect(expectedPoints(0), closeTo(0.5, 0.001));
    expect(expectedPoints(1000), greaterThan(0.95));
    expect(expectedPoints(-1000), lessThan(0.05));
  });

  test('opening theory is Book, even when the engine likes it', () {
    final evals = <int?>[20, 25, 30];
    expect(classify(0, evalsFor(0, 20, 25), 'e2e4').label, 'Book');
    expect(classify(1, evalsFor(1, 25, 30), 'e7e5').label, 'Book');
    // past the opening, the same move is scored normally
    expect(classify(14, evalsFor(14, 30, 30), 'e2e4').label, isNot('Book'));
  });

  test('every move gets a class, and the classes follow the chess.com cutoffs', () {
    // white to move, 200cp up, and each case loses a set number of points
    const start = 200;
    MoveTag tagFor(double loss) {
      final before = cpFor(0.60);
      final after = cpFor(0.60 - loss);
      return classify(14, evalsFor(14, before, after), 'h2h3');
    }

    expect(tagFor(0.0).label, 'Best');
    expect(tagFor(0.01).label, 'Excellent');
    expect(tagFor(0.03).label, 'Good');
    expect(tagFor(0.07).label, 'Inaccuracy');
    expect(tagFor(0.15).label, 'Mistake');
    expect(tagFor(0.35).label, 'Blunder');
    expect(start, isNot(0));
  });

  test('no move is left unclassified', () {
    // missing evaluations still produce a class, never nothing
    expect(classify(5, <int?>[], 'g1f3').label, isNotEmpty);
    expect(classify(5, evalsFor(5, 0, 0).map((e) => e).toList(), 'g1f3').label, isNotEmpty);
    for (var i = 0; i < 20; i++) {
      final t = classify(12 + i, evalsFor(12 + i, cpFor(0.5), cpFor(0.5 - i * 0.02)), 'b1c3');
      expect(t.label, isNotEmpty);
    }
  });

  test('a winning position that stops being winning is a Miss', () {
    final t = classify(14, evalsFor(14, cpFor(0.80), cpFor(0.50)), 'h2h3');
    expect(t.label, 'Miss');
  });

  test('a sound piece sacrifice that keeps the position is Brilliant', () {
    final t = classify(14, evalsFor(14, cpFor(0.55), cpFor(0.54)), 'd1h5', sacrifice: -3);
    expect(t.label, 'Brilliant');
  });

  test('a move that turns the game around is Great', () {
    final t = classify(14, evalsFor(14, cpFor(0.35), cpFor(0.60)), 'd1h5');
    expect(t.label, 'Great');
  });
}
