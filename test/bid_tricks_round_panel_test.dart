import 'package:flutter_test/flutter_test.dart';
import 'package:fs_score_card/l10n/app_localizations.dart';
import 'package:fs_score_card/model/bid_tricks_round_attributes.dart';
import 'package:fs_score_card/presentation/player_round/bid_tricks_round_panel.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  Widget wrap(
    ValueChanged<BidTricksRoundAttributes> onChanged, {
    BidTricksRoundAttributes? attributes,
  }) {
    return MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: const [Locale('en')],
      home: Scaffold(
        body: BidTricksRoundPanel(
          attributes: attributes ?? BidTricksRoundAttributes(),
          onChanged: onChanged,
        ),
      ),
    );
  }

  String fieldText(WidgetTester tester, Key key) =>
      tester.widget<TextField>(find.byKey(key)).controller!.text;

  testWidgets('entering a bid emits updated attributes', (tester) async {
    BidTricksRoundAttributes? latest;
    await tester.pumpWidget(wrap((a) => latest = a));

    await tester.enterText(find.byKey(BidTricksRoundPanel.bidFieldKey), '3');
    await tester.pump();
    expect(latest?.bid, 3);
    expect(latest?.tricksTaken, isNull);

    await tester.enterText(find.byKey(BidTricksRoundPanel.tricksFieldKey), '2');
    await tester.pump();
    expect(latest?.bid, 3);
    expect(latest?.tricksTaken, 2);
  });

  testWidgets('an untouched round starts with empty fields', (tester) async {
    await tester.pumpWidget(wrap((_) {}));
    expect(fieldText(tester, BidTricksRoundPanel.bidFieldKey), isEmpty);
    expect(fieldText(tester, BidTricksRoundPanel.tricksFieldKey), isEmpty);
  });

  testWidgets('re-editing shows the entered bid and tricks', (tester) async {
    await tester.pumpWidget(
      wrap(
        (_) {},
        attributes: BidTricksRoundAttributes(bid: 0, tricksTaken: 0),
      ),
    );
    expect(fieldText(tester, BidTricksRoundPanel.bidFieldKey), '0');
    expect(fieldText(tester, BidTricksRoundPanel.tricksFieldKey), '0');
  });

  testWidgets('clearing a field emits null for it', (tester) async {
    BidTricksRoundAttributes? latest;
    await tester.pumpWidget(
      wrap(
        (a) => latest = a,
        attributes: BidTricksRoundAttributes(bid: 2, tricksTaken: 2),
      ),
    );

    await tester.enterText(find.byKey(BidTricksRoundPanel.tricksFieldKey), '');
    await tester.pump();
    expect(latest?.bid, 2);
    expect(latest?.tricksTaken, isNull);
  });

  testWidgets('bid and tricks fields expose semantics labels', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(wrap((_) {}));
    expect(
      find.bySemanticsLabel(RegExp('Number of tricks bid')),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel(RegExp('Number of tricks taken')),
      findsOneWidget,
    );
    handle.dispose();
  });
}
