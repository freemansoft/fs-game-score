import 'package:flutter_test/flutter_test.dart';
import 'package:fs_score_card/model/bid_tricks_round_attributes.dart';
import 'package:fs_score_card/model/game.dart'; // re-exports BidScoring

void main() {
  group('BidScoring', () {
    test('Oh Hell: exact bid scores 10 + bid', () {
      expect(ohHellScoring.score(bid: 3, tricksTaken: 3), 13);
      expect(ohHellScoring.score(bid: 0, tricksTaken: 0), 10);
    });

    test('Oh Hell: any miss scores 0', () {
      expect(ohHellScoring.score(bid: 3, tricksTaken: 2), 0);
      expect(ohHellScoring.score(bid: 1, tricksTaken: 4), 0);
    });

    test('Wizard: exact bid scores 20 + 10*bid', () {
      expect(wizardScoring.score(bid: 2, tricksTaken: 2), 40);
      expect(wizardScoring.score(bid: 0, tricksTaken: 0), 20);
    });

    test('Wizard: miss scores -10 per trick over/under', () {
      expect(wizardScoring.score(bid: 3, tricksTaken: 5), -20);
      expect(wizardScoring.score(bid: 4, tricksTaken: 1), -30);
    });

    test('a new variant is just data', () {
      // e.g. a hypothetical 5 + 2*bid, -3 per trick off variant.
      const custom = BidScoring(exactBase: 5, exactPerBid: 2, missPerTrick: -3);
      expect(custom.score(bid: 4, tricksTaken: 4), 13);
      expect(custom.score(bid: 4, tricksTaken: 2), -6);
    });
  });

  group('bidTricksRoundScore', () {
    test('scores only when both bid and tricks are entered', () {
      expect(
        bidTricksRoundScore(
          wizardScoring,
          BidTricksRoundAttributes(bid: 2, tricksTaken: 2),
        ),
        40,
      );
      expect(
        bidTricksRoundScore(wizardScoring, BidTricksRoundAttributes(bid: 2)),
        isNull,
      );
      expect(
        bidTricksRoundScore(ohHellScoring, BidTricksRoundAttributes()),
        isNull,
      );
    });
  });

  group('BidTricksRoundAttributes', () {
    test('round-trips through JSON', () {
      final attrs = BidTricksRoundAttributes(bid: 3, tricksTaken: 2);
      final restored = BidTricksRoundAttributes.fromJson(attrs.toJson());
      expect(restored.bid, 3);
      expect(restored.tricksTaken, 2);
    });

    test('fromJson leaves missing fields unentered (null)', () {
      final restored = BidTricksRoundAttributes.fromJson(<String, dynamic>{});
      expect(restored.bid, isNull);
      expect(restored.tricksTaken, isNull);
      expect(restored.isComplete, isFalse);
    });
  });
}
