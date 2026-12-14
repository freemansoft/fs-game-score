import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fs_score_card/model/bid_tricks_round_attributes.dart';
import 'package:fs_score_card/model/game.dart';
import 'package:fs_score_card/provider/game_provider.dart';
import 'package:fs_score_card/provider/players_provider.dart';
import 'package:fs_score_card/provider/prefs_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  Future<ProviderContainer> startGame(GameMode mode) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final container = ProviderContainer(
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
    );
    addTearDown(container.dispose);
    // Tear-downs run last-registered first: let the coalesced persist finish
    // before the container is disposed.
    addTearDown(() async {
      await pumpEventQueue();
      await pumpEventQueue();
    });
    await container
        .read(gameNotifierProvider.notifier)
        .newGame(gameMode: mode, numPlayers: 2, maxRounds: 3);
    return container;
  }

  void edit(ProviderContainer container, {int? bid, int? tricksTaken}) {
    container
        .read(playersNotifierProvider.notifier)
        .updateBidTricksAttributes(
          0,
          0,
          BidTricksRoundAttributes(bid: bid, tricksTaken: tricksTaken),
        );
  }

  int? roundScore(ProviderContainer container) =>
      container.read(playersNotifierProvider)[0].scores.getScore(0);

  test(
    'updateBidTricksAttributes writes the calculated Oh Hell score',
    () async {
      final container = await startGame(GameMode.ohHell);
      edit(container, bid: 3, tricksTaken: 3);

      // Exact bid -> 10 + 3 = 13 stored in scores.
      expect(roundScore(container), 13);
      expect(
        container.read(playersNotifierProvider)[0].bidTricksAttributes[0].bid,
        3,
      );
    },
  );

  test('writes the calculated Wizard score for a miss', () async {
    final container = await startGame(GameMode.wizard);
    edit(container, bid: 3, tricksTaken: 1);
    // Two tricks off -> -20.
    expect(roundScore(container), -20);
  });

  test('a made zero bid scores in Oh Hell and Wizard (D1)', () async {
    final ohHell = await startGame(GameMode.ohHell);
    edit(ohHell, bid: 0, tricksTaken: 0);
    expect(roundScore(ohHell), 10);

    final wizard = await startGame(GameMode.wizard);
    edit(wizard, bid: 0, tricksTaken: 0);
    expect(roundScore(wizard), 20);
  });

  test('a bid without tricks stores no round score', () async {
    final container = await startGame(GameMode.wizard);
    edit(container, bid: 3);
    expect(roundScore(container), isNull);
    // The bid itself is kept so tricks can be added later.
    expect(
      container.read(playersNotifierProvider)[0].bidTricksAttributes[0].bid,
      3,
    );
  });

  test('clearing a field returns the round score to null', () async {
    final container = await startGame(GameMode.ohHell);
    edit(container, bid: 2, tricksTaken: 2);
    expect(roundScore(container), 12);

    edit(container, bid: 2);
    expect(roundScore(container), isNull);

    edit(container);
    expect(roundScore(container), isNull);
  });
}
