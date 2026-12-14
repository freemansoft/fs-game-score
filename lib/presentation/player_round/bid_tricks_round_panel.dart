import 'package:flutter/services.dart';
import 'package:fs_score_card/l10n/app_localizations.dart';
import 'package:fs_score_card/model/bid_tricks_round_attributes.dart';
import 'package:material_ui/material_ui.dart';

/// Round editor for bid/tricks trick-taking games (Oh Hell, Wizard).
///
/// Emits an updated [BidTricksRoundAttributes] whenever the bid or tricks
/// field changes. An empty field emits `null` for that value ("not entered"),
/// distinct from a typed `0`. The calculated round score is derived elsewhere
/// from the mode's `GameRules.bidScoring` (see `bidTricksRoundScore`), and stays `null`
/// until both values are entered.
class BidTricksRoundPanel extends StatefulWidget {
  const new({super.key, required this.attributes, required this.onChanged});

  final BidTricksRoundAttributes attributes;
  final ValueChanged<BidTricksRoundAttributes> onChanged;

  static const ValueKey<String> bidFieldKey = ValueKey<String>('bt_bid_field');
  static const ValueKey<String> tricksFieldKey = ValueKey<String>(
    'bt_tricks_field',
  );

  @override
  State<BidTricksRoundPanel> createState() => _BidTricksRoundPanelState();
}

class _BidTricksRoundPanelState extends State<BidTricksRoundPanel> {
  late final TextEditingController _bidController;
  late final TextEditingController _tricksController;

  @override
  void initState() {
    super.initState();
    _bidController = TextEditingController(
      text: widget.attributes.bid?.toString() ?? '',
    );
    _tricksController = TextEditingController(
      text: widget.attributes.tricksTaken?.toString() ?? '',
    );
  }

  @override
  void dispose() {
    _bidController.dispose();
    _tricksController.dispose();
    super.dispose();
  }

  /// Emits both fields' current values, so clearing one emits `null` for it.
  void _emit() {
    widget.onChanged(
      BidTricksRoundAttributes(
        bid: int.tryParse(_bidController.text),
        tricksTaken: int.tryParse(_tricksController.text),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Semantics(
                label: l10n.bidFieldSemanticsLabel,
                child: TextField(
                  key: BidTricksRoundPanel.bidFieldKey,
                  controller: _bidController,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: InputDecoration(labelText: l10n.bidLabel),
                  onChanged: (_) => _emit(),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Semantics(
                label: l10n.tricksTakenFieldSemanticsLabel,
                child: TextField(
                  key: BidTricksRoundPanel.tricksFieldKey,
                  controller: _tricksController,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: InputDecoration(labelText: l10n.tricksTakenLabel),
                  onChanged: (_) => _emit(),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
