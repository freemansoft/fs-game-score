import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fs_score_card/data/game_repository.dart';
import 'package:fs_score_card/data/players_repository.dart';
import 'package:fs_score_card/model/game.dart';
import 'package:fs_score_card/model/players.dart';
import 'package:fs_score_card/provider/game_provider.dart';
import 'package:fs_score_card/provider/players_provider.dart';
import 'package:fs_score_card/provider/prefs_provider.dart';
import 'package:fs_score_card/router/app_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('playersMatchConfiguration', () {
    test('accepts players matching standard game configuration', () {
      final config = GameConfiguration(
        numPlayers: 2,
        maxRounds: 5,
        // I like being explcit so tests work if defaults change
        // ignore: avoid_redundant_argument_values
        gameMode: GameMode.standard,
      );
      final players = Players(numPlayers: 2, maxRounds: 5);

      expect(playersMatchConfiguration(players, config), isTrue);
    });

    test('accepts players matching phase10 game configuration', () {
      final config = GameConfiguration(
        numPlayers: 3,
        maxRounds: 10,
        gameMode: GameMode.phase10,
      );
      final players = Players(numPlayers: 3, maxRounds: 10);

      expect(playersMatchConfiguration(players, config), isTrue);
    });

    test('accepts round-trip serialized players', () {
      final config = GameConfiguration(numPlayers: 4, maxRounds: 7);
      final players = Players(numPlayers: 4, maxRounds: 7);
      final restored = Players.fromJson(players.toJson());

      expect(playersMatchConfiguration(restored, config), isTrue);
    });

    test('rejects empty players', () {
      final config = GameConfiguration(numPlayers: 2, maxRounds: 5);
      final players = Players.fromJson('[]');

      expect(playersMatchConfiguration(players, config), isFalse);
    });

    test('rejects mismatched numPlayers', () {
      final config = GameConfiguration(numPlayers: 4, maxRounds: 5);
      final players = Players(numPlayers: 2, maxRounds: 5);

      expect(playersMatchConfiguration(players, config), isFalse);
    });

    test('rejects mismatched maxRounds', () {
      final config = GameConfiguration(numPlayers: 2, maxRounds: 10);
      final players = Players(numPlayers: 2, maxRounds: 5);

      expect(playersMatchConfiguration(players, config), isFalse);
    });
  });

  group('initialLocation', () {
    late SharedPreferences prefs;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      prefs = await SharedPreferences.getInstance();
      await prefs.clear();
    });

    test('returns splash when prefs are empty', () {
      expect(initialLocation(prefs), '/');
    });

    test('returns splash when only game state exists', () async {
      final game = Game(
        configuration: GameConfiguration(numPlayers: 2, maxRounds: 5),
      );
      await GameRepository(prefs).saveGame(game);

      expect(initialLocation(prefs), '/');
    });

    test('returns splash when only players state exists', () async {
      final players = Players(numPlayers: 2, maxRounds: 5);
      await PlayersRepository(prefs).savePlayers(players);

      expect(initialLocation(prefs), '/');
    });

    test('returns score table when game and players are restorable', () async {
      final config = GameConfiguration(numPlayers: 2, maxRounds: 5);
      await GameRepository(prefs).saveGame(Game(configuration: config));
      await PlayersRepository(prefs)
          .savePlayers(Players(numPlayers: 2, maxRounds: 5));

      expect(initialLocation(prefs), '/score-table');
    });

    test(
      'returns splash when keys exist but players do not match game',
      () async {
        await GameRepository(prefs).saveGame(
          Game(configuration: GameConfiguration(numPlayers: 4, maxRounds: 5)),
        );
        await PlayersRepository(prefs)
            .savePlayers(Players(numPlayers: 2, maxRounds: 5));

        expect(initialLocation(prefs), '/');
      },
    );

    test('returns splash when game key has invalid JSON', () async {
      await prefs.setString('game_state', 'not-json');
      await PlayersRepository(prefs)
          .savePlayers(Players(numPlayers: 2, maxRounds: 5));

      expect(initialLocation(prefs), '/');
    });
  });

  group('notifier restore of new 2.1 modes', () {
    test('restores a Wizard save that predates bidTricksAttributes', () async {
      // A 2.0-shaped players save: no bidTricksAttributes key per player.
      final players = Players(numPlayers: 2, maxRounds: 3);
      players[0].scores.setScore(0, 30);
      players[1].scores.setScore(0, -10);
      final legacyPlayers = (jsonDecode(players.toJson()) as List<dynamic>)
          .cast<Map<String, dynamic>>()
          .map((p) => p..remove('bidTricksAttributes'))
          .toList();

      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      await GameRepository(prefs).saveGame(
        Game(
          configuration: GameConfiguration(
            numPlayers: 2,
            maxRounds: 3,
            gameMode: GameMode.wizard,
          ),
        ),
      );
      await prefs.setString('players_state', jsonEncode(legacyPlayers));

      final container = ProviderContainer(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      );
      addTearDown(container.dispose);

      final game = container.read(gameNotifierProvider);
      expect(game.configuration.gameMode, GameMode.wizard);
      final restored = container.read(playersNotifierProvider);
      expect(restored[0].scores.getScore(0), 30);
      expect(restored[1].scores.getScore(0), -10);
      // Missing attributes are padded as "not entered" for every round.
      expect(restored[0].bidTricksAttributes.length, 3);
      expect(restored[0].bidTricksAttributes[0].bid, isNull);
      expect(restored[0].bidTricksAttributes[0].tricksTaken, isNull);
    });

    test('restores a Golf game with its 9-round board', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final config = GameConfiguration(
        numPlayers: 3,
        maxRounds: 9,
        gameMode: GameMode.golf,
      );
      final players = Players(numPlayers: 3, maxRounds: 9);
      players[2].scores.setScore(8, 4);
      await GameRepository(prefs).saveGame(Game(configuration: config));
      await PlayersRepository(prefs).savePlayers(players);

      final container = ProviderContainer(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      );
      addTearDown(container.dispose);

      expect(
        container.read(gameNotifierProvider).configuration.gameMode,
        GameMode.golf,
      );
      final restored = container.read(playersNotifierProvider);
      expect(restored[2].scores.roundScores.length, 9);
      expect(restored[2].scores.getScore(8), 4);
    });
  });
}
