import 'package:flutter_test/flutter_test.dart';
// game.dart re-exports game_rules.dart (GameMode, GameRules, rulesFor, ...).
import 'package:fs_score_card/model/game.dart';
import 'package:fs_score_card/model/score_filters.dart';

void main() {
  group('rulesFor', () {
    test('every GameMode resolves to a descriptor', () {
      for (final mode in GameMode.values) {
        expect(rulesFor(mode), isA<GameRules>());
      }
    });

    test('standard mode rules match legacy behavior', () {
      final rules = rulesFor(GameMode.standard);
      expect(rules.roundInput, RoundInput.typedScore);
      expect(rules.allowNegativeScores, isFalse);
      expect(rules.enablePhases, isFalse);
      expect(rules.numPhases, 0);
      expect(rules.suggestedScoreFilter, ScoreFilters.none);
      expect(rules.suggestedEndGameScore, 0);
    });

    test('phase10 mode rules match legacy behavior', () {
      final rules = rulesFor(GameMode.phase10);
      expect(rules.roundInput, RoundInput.typedScore);
      expect(rules.allowNegativeScores, isFalse);
      expect(rules.enablePhases, isTrue);
      expect(rules.numPhases, 10);
      expect(rules.suggestedScoreFilter, ScoreFilters.endsWith0or5);
      expect(rules.suggestedEndGameScore, 0);
    });

    test('frenchDriving mode rules match legacy behavior', () {
      final rules = rulesFor(GameMode.frenchDriving);
      expect(rules.roundInput, RoundInput.calculatedFrenchDriving);
      expect(rules.allowNegativeScores, isFalse);
      expect(rules.enablePhases, isFalse);
      expect(rules.numPhases, 0);
      expect(rules.suggestedScoreFilter, ScoreFilters.endsWith0or5);
      expect(rules.suggestedEndGameScore, 5000);
    });

    test('skyjo mode rules match legacy behavior', () {
      final rules = rulesFor(GameMode.skyjo);
      expect(rules.roundInput, RoundInput.typedScore);
      expect(rules.allowNegativeScores, isTrue);
      expect(rules.enablePhases, isFalse);
      expect(rules.numPhases, 0);
      expect(rules.suggestedScoreFilter, ScoreFilters.none);
      expect(rules.suggestedEndGameScore, 100);
    });

    test('aggregation is sumPerPlayer for every mode', () {
      for (final mode in GameMode.values) {
        expect(rulesFor(mode).aggregation, ScoreAggregation.sumPerPlayer);
      }
    });

    test('reach-target modes use the reachTargetHighlight end condition', () {
      // Every mode except the Tier-2 loser-threshold modes (Hearts).
      for (final mode in [
        GameMode.standard,
        GameMode.phase10,
        GameMode.frenchDriving,
        GameMode.skyjo,
        GameMode.golf,
      ]) {
        expect(rulesFor(mode).endCondition, EndCondition.reachTargetHighlight);
      }
    });

    test('existing modes win on the highest total', () {
      for (final mode in [
        GameMode.standard,
        GameMode.phase10,
        GameMode.frenchDriving,
        GameMode.skyjo,
      ]) {
        expect(rulesFor(mode).winDirection, WinDirection.highestWins);
      }
    });

    test('EndCondition exposes a loserThreshold value', () {
      expect(EndCondition.values, contains(EndCondition.loserThreshold));
    });

    test('golf mode is typed low-score-wins with no threshold', () {
      final rules = rulesFor(GameMode.golf);
      expect(rules.roundInput, RoundInput.typedScore);
      expect(rules.winDirection, WinDirection.lowestWins);
      expect(rules.endCondition, EndCondition.reachTargetHighlight);
      expect(rules.suggestedEndGameScore, 0);
      expect(rules.allowNegativeScores, isFalse);
    });

    test('hearts mode is typed low-score-wins with a 100 loser threshold', () {
      final rules = rulesFor(GameMode.hearts);
      expect(rules.roundInput, RoundInput.typedScore);
      expect(rules.winDirection, WinDirection.lowestWins);
      expect(rules.endCondition, EndCondition.loserThreshold);
      expect(rules.suggestedEndGameScore, 100);
    });

    test('golf offers 9 and 18 rounds and defaults to 18', () {
      final rules = rulesFor(GameMode.golf);
      expect(rules.roundOptions, [9, 18]);
      expect(rules.suggestedMaxRounds, 18);
    });

    test('other modes offer 1..20 rounds and suggest 14', () {
      for (final mode in [
        GameMode.standard,
        GameMode.phase10,
        GameMode.frenchDriving,
        GameMode.skyjo,
        GameMode.hearts,
        GameMode.rummy,
        GameMode.uno,
        GameMode.farkle,
        GameMode.rummikub,
      ]) {
        final rules = rulesFor(mode);
        expect(rules.roundOptions, [for (var i = 1; i <= 20; i++) i]);
        expect(rules.suggestedMaxRounds, 14);
      }
    });

    test('rummy and uno are high-wins presets to 500', () {
      for (final mode in [GameMode.rummy, GameMode.uno]) {
        final rules = rulesFor(mode);
        expect(rules.roundInput, RoundInput.typedScore);
        expect(rules.winDirection, WinDirection.highestWins);
        expect(rules.allowNegativeScores, isFalse);
        expect(rules.suggestedScoreFilter, ScoreFilters.none);
        expect(rules.suggestedEndGameScore, 500);
      }
    });

    test('farkle is a high-wins preset to 10000 with a 0/5 filter', () {
      final rules = rulesFor(GameMode.farkle);
      expect(rules.winDirection, WinDirection.highestWins);
      expect(rules.suggestedScoreFilter, ScoreFilters.endsWith0or5);
      expect(rules.suggestedEndGameScore, 10000);
      expect(rules.allowNegativeScores, isFalse);
    });

    test('rummikub is a high-wins preset that allows negatives, no target', () {
      final rules = rulesFor(GameMode.rummikub);
      expect(rules.winDirection, WinDirection.highestWins);
      expect(rules.allowNegativeScores, isTrue);
      expect(rules.suggestedScoreFilter, ScoreFilters.none);
      expect(rules.suggestedEndGameScore, 0);
    });

    test(
      'oh hell is a calculated bid/tricks mode, high-wins, no negatives',
      () {
        final rules = rulesFor(GameMode.ohHell);
        expect(rules.roundInput, RoundInput.calculatedBidTricks);
        expect(rules.bidScoring, same(ohHellScoring));
        expect(rules.winDirection, WinDirection.highestWins);
        expect(rules.allowNegativeScores, isFalse);
        expect(rules.suggestedEndGameScore, 0);
      },
    );

    test('wizard is a calculated bid/tricks mode allowing negatives', () {
      final rules = rulesFor(GameMode.wizard);
      expect(rules.roundInput, RoundInput.calculatedBidTricks);
      expect(rules.bidScoring, same(wizardScoring));
      expect(rules.winDirection, WinDirection.highestWins);
      expect(rules.allowNegativeScores, isTrue);
      expect(rules.suggestedEndGameScore, 0);
    });
  });

  group('GameConfiguration getters delegate to rules', () {
    test(
      'numPhases, allowNegativeScores, enablePhases match the descriptor',
      () {
        for (final mode in GameMode.values) {
          final config = GameConfiguration(gameMode: mode);
          final rules = rulesFor(mode);
          expect(config.numPhases, rules.numPhases, reason: '$mode numPhases');
          expect(
            config.allowNegativeScores,
            rules.allowNegativeScores,
            reason: '$mode allowNegativeScores',
          );
          expect(
            config.enablePhases,
            rules.enablePhases,
            reason: '$mode enablePhases',
          );
          expect(config.rules, same(rules), reason: '$mode rules identity');
        }
      },
    );

    test('legacy per-mode expectations still hold', () {
      expect(GameConfiguration(gameMode: GameMode.phase10).numPhases, 10);
      // standard is the default mode; stated explicitly for test clarity.
      // ignore: avoid_redundant_argument_values
      expect(GameConfiguration(gameMode: GameMode.standard).numPhases, 0);
      expect(
        GameConfiguration(gameMode: GameMode.skyjo).allowNegativeScores,
        isTrue,
      );
      expect(
        // standard is the default mode; stated explicitly for test clarity.
        // ignore: avoid_redundant_argument_values
        GameConfiguration(gameMode: GameMode.standard).allowNegativeScores,
        isFalse,
      );
      expect(
        GameConfiguration(gameMode: GameMode.phase10).enablePhases,
        isTrue,
      );
      expect(
        GameConfiguration(gameMode: GameMode.frenchDriving).enablePhases,
        isFalse,
      );
    });
  });

  test('bidScoring is set exactly for bid/tricks round input', () {
    for (final mode in GameMode.values) {
      final rules = rulesFor(mode);
      expect(
        rules.bidScoring != null,
        rules.roundInput == RoundInput.calculatedBidTricks,
        reason: '$mode',
      );
    }
  });
}
