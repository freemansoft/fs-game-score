import 'package:fs_score_card/model/game_rules.dart';

/// Per-round inputs for a bid/tricks trick-taking game (Oh Hell, Wizard).
///
/// `null` means the value has not been entered, which is distinct from a
/// typed `0` (a zero bid or zero tricks). A round is scored only once both
/// values are entered; see [isComplete].
class BidTricksRoundAttributes {
  new({this.bid, this.tricksTaken});

  factory fromJson(Map<String, dynamic> json) {
    return BidTricksRoundAttributes(
      bid: (json['bid'] as num?)?.toInt(),
      tricksTaken: (json['tricksTaken'] as num?)?.toInt(),
    );
  }

  final int? bid;
  final int? tricksTaken;

  /// True when both the bid and the tricks taken have been entered.
  bool get isComplete => bid != null && tricksTaken != null;

  Map<String, dynamic> toJson() => {'bid': bid, 'tricksTaken': tricksTaken};

  /// Copies these attributes. Pass `null` explicitly through the constructor
  /// to clear a value; `copyWith` keeps the existing value for omitted ones.
  BidTricksRoundAttributes copyWith({int? bid, int? tricksTaken}) {
    return BidTricksRoundAttributes(
      bid: bid ?? this.bid,
      tricksTaken: tricksTaken ?? this.tricksTaken,
    );
  }
}

/// Round score for [attributes] under [scoring], or `null` while the bid or
/// the tricks taken is still unentered, so a partly entered round shows as
/// not played.
int? bidTricksRoundScore(
  BidScoring scoring,
  BidTricksRoundAttributes attributes,
) {
  final bid = attributes.bid;
  final tricksTaken = attributes.tricksTaken;
  if (bid == null || tricksTaken == null) return null;
  return scoring.score(bid: bid, tricksTaken: tricksTaken);
}
