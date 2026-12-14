import 'package:flutter_test/flutter_test.dart';
import 'package:fs_score_card/model/bid_tricks_round_attributes.dart';
import 'package:fs_score_card/model/game.dart';
import 'package:fs_score_card/model/players.dart';
import 'package:fs_score_card/sync/game_sync_mapper.dart';

void main() {
  test('snapshot round-trip preserves game and players', () {
    final game = Game(
      configuration: GameConfiguration(numPlayers: 2, maxRounds: 3),
      gameId: 'test-game-id',
    );
    final players = Players(numPlayers: 2, maxRounds: 3);
    final snapshot = snapshotFromGame(
      game: game,
      players: players,
      revision: 1,
      hostDeviceName: 'Test Host',
    );
    final restored = gameAndPlayersFromSnapshot(snapshot);
    expect(restored.game.gameId, 'test-game-id');
    expect(restored.game.configuration.maxRounds, 3);
    expect(restored.players.length, 2);
    expect(restored.players[0].name, 'Player 1');
  });

  test('snapshot round-trip keeps a Wizard game with bid/tricks rounds', () {
    final game = Game(
      configuration: GameConfiguration(
        numPlayers: 2,
        maxRounds: 3,
        gameMode: GameMode.wizard,
      ),
      gameId: 'wizard-game',
    );
    final players = Players(numPlayers: 2, maxRounds: 3);
    // Round 1: P1 bid 3, took 1 (miss, -20); P2 bid 0, took 0 (made, 20).
    players[0].bidTricksAttributes[0] = BidTricksRoundAttributes(
      bid: 3,
      tricksTaken: 1,
    );
    players[0].scores.setScore(0, -20);
    players[1].bidTricksAttributes[0] = BidTricksRoundAttributes(
      bid: 0,
      tricksTaken: 0,
    );
    players[1].scores.setScore(0, 20);
    // Round 2: P1 has bid but not yet taken tricks.
    players[0].bidTricksAttributes[1] = BidTricksRoundAttributes(bid: 2);

    final restored = gameAndPlayersFromSnapshot(
      snapshotFromGame(
        game: game,
        players: players,
        revision: 1,
        hostDeviceName: 'Host',
      ),
    );

    expect(restored.game.configuration.gameMode, GameMode.wizard);
    expect(restored.players[0].scores.getScore(0), -20);
    expect(restored.players[1].scores.getScore(0), 20);
    expect(restored.players[0].totalScore, -20);
    expect(restored.players[0].bidTricksAttributes[0].bid, 3);
    expect(restored.players[0].bidTricksAttributes[0].tricksTaken, 1);
    expect(restored.players[0].bidTricksAttributes[1].bid, 2);
    expect(restored.players[0].bidTricksAttributes[1].tricksTaken, isNull);
    expect(restored.players[0].scores.getScore(1), isNull);
  });

  test('snapshot round-trip keeps each 2.1 game mode', () {
    for (final mode in [
      GameMode.golf,
      GameMode.hearts,
      GameMode.rummy,
      GameMode.uno,
      GameMode.farkle,
      GameMode.rummikub,
      GameMode.ohHell,
      GameMode.wizard,
    ]) {
      final game = Game(
        configuration: GameConfiguration(
          numPlayers: 2,
          maxRounds: 9,
          gameMode: mode,
        ),
      );
      final restored = gameAndPlayersFromSnapshot(
        snapshotFromGame(
          game: game,
          players: Players(numPlayers: 2, maxRounds: 9),
          revision: 1,
          hostDeviceName: 'Host',
        ),
      );
      expect(restored.game.configuration.gameMode, mode, reason: '$mode');
    }
  });

  test('snapshot carries a negative Rummikub round score', () {
    final game = Game(
      configuration: GameConfiguration(
        numPlayers: 2,
        maxRounds: 2,
        gameMode: GameMode.rummikub,
      ),
    );
    final players = Players(numPlayers: 2, maxRounds: 2);
    players[0].scores.setScore(0, -35);
    final restored = gameAndPlayersFromSnapshot(
      snapshotFromGame(
        game: game,
        players: players,
        revision: 1,
        hostDeviceName: 'Host',
      ),
    );
    expect(restored.players[0].scores.getScore(0), -35);
  });
}
