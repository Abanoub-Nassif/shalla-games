import 'dart:math';
import 'package:flutter_test/flutter_test.dart';
import 'package:shalla_games/bakasa_game.dart';

void main() {
  test('outsider counts scale with table size', () {
    expect(outsidersFor(3), 1);
    expect(outsidersFor(6), 1);
    expect(outsidersFor(7), 2);
    expect(outsidersFor(9), 3);
  });

  test('round assigns exactly N outsiders and one shared word', () {
    final players = ['a', 'b', 'c', 'd', 'e', 'f', 'g'];
    for (var i = 0; i < 50; i++) {
      final r = makeRound(players, Random(i));
      expect(r.outsiders.length, outsidersFor(players.length));
      expect(r.players.length, players.length);
      expect(r.outsiders.length, lessThan(players.length));
      expect(r.word.isNotEmpty, true);
      expect(kBakasaPacks[r.category]!.contains(r.word), true);
    }
  });

  test('tally picks the majority and returns null on a tie', () {
    final players = ['a', 'b', 'c', 'd'];
    expect(tallyVotes({'a': 'b', 'b': 'b', 'c': 'd'}, players), 'b');
    expect(tallyVotes({'a': 'b', 'b': 'c'}, players), isNull);
    expect(tallyVotes({}, players), isNull);
  });
}
