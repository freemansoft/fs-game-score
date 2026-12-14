import 'package:flutter_test/flutter_test.dart';
// game.dart re-exports game_rules.dart (WinDirection).
import 'package:fs_score_card/model/game.dart';
import 'package:fs_score_card/model/players.dart';

void main() {
  group('leaderIndices', () {
    // Builds N players on a single round; null leaves that player's board empty.
    Players build(List<int?> firstRoundScores) {
      final players = Players(
        numPlayers: firstRoundScores.length,
        maxRounds: 1,
      );
      for (var i = 0; i < firstRoundScores.length; i++) {
        final score = firstRoundScores[i];
        if (score != null) players[i].scores.setScore(0, score);
      }
      return players;
    }

    test('empty board returns no leader', () {
      final players = build([null, null, null]);
      expect(players.leaderIndices(WinDirection.lowestWins), isEmpty);
      expect(players.leaderIndices(WinDirection.highestWins), isEmpty);
    });

    test('lowestWins picks the minimum total', () {
      final players = build([10, 3, 7]);
      expect(players.leaderIndices(WinDirection.lowestWins), [1]);
    });

    test('highestWins picks the maximum total', () {
      final players = build([10, 3, 7]);
      expect(players.leaderIndices(WinDirection.highestWins), [0]);
    });

    test('ties return every matching index', () {
      final players = build([5, 5, 9]);
      expect(players.leaderIndices(WinDirection.lowestWins), [0, 1]);
    });

    // Builds players over several rounds; rows are players, columns rounds,
    // and null leaves that player's round unscored.
    Players buildRounds(List<List<int?>> rows) {
      final players = Players(
        numPlayers: rows.length,
        maxRounds: rows.first.length,
      );
      for (var p = 0; p < rows.length; p++) {
        for (var r = 0; r < rows[p].length; r++) {
          final score = rows[p][r];
          if (score != null) players[p].scores.setScore(r, score);
        }
      }
      return players;
    }

    test('players with no scores do not lead a lowestWins game', () {
      // Golf hole 1: only P1 has entered a score.
      final players = buildRounds([
        [4, null],
        [null, null],
        [null, null],
      ]);
      expect(players.leaderIndices(WinDirection.lowestWins), isEmpty);
      expect(players.leaderIndices(WinDirection.highestWins), isEmpty);
    });

    test('a round counts only once every player has scored it', () {
      // Round 1 complete; round 2 only entered by P1 and P2.
      final players = buildRounds([
        [5, 9],
        [3, 9],
        [4, null],
      ]);
      // P3 has not entered round 2 yet, so the leader is decided by round 1.
      expect(players.leaderIndices(WinDirection.lowestWins), [1]);
      expect(players.leaderIndices(WinDirection.highestWins), [0]);
    });

    test('completed rounds need not be contiguous', () {
      final players = buildRounds([
        [2, null, 10],
        [3, 1, 3],
        [4, null, 6],
      ]);
      // Rounds 1 and 3 are complete: totals 12, 6, 10.
      expect(players.leaderIndices(WinDirection.lowestWins), [1]);
      expect(players.leaderIndices(WinDirection.highestWins), [0]);
    });
  });
}
