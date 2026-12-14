import 'package:flutter_test/flutter_test.dart';
import 'package:fs_score_card/l10n/app_localizations.dart';
import 'package:fs_score_card/model/score_filters.dart';
import 'package:fs_score_card/presentation/player_round/round_score_field.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  final l10n = lookupAppLocalizations(const Locale('en'));

  /// Values passed to `onChanged`, in order.
  late List<int?> changes;

  /// Number of times `onSubmitted` fired.
  late int submits;

  setUp(() {
    changes = [];
    submits = 0;
  });

  Widget createTestWidget({
    String scoreFilter = ScoreFilters.none,
    bool allowNegative = false,
  }) {
    return MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: const [Locale('en')],
      home: Scaffold(
        body: RoundScoreField(
          score: null,
          onChanged: changes.add,
          onSubmitted: () => submits++,
          scoreFilter: scoreFilter,
          allowNegative: allowNegative,
        ),
      ),
    );
  }

  Finder errorText() => find.text(l10n.invalidScoreForRound);

  bool fieldHasFocus(WidgetTester tester) =>
      tester.widget<EditableText>(find.byType(EditableText)).focusNode.hasFocus;

  group('RoundScoreField score filter validation', () {
    testWidgets('no filter accepts any number without an error', (
      tester,
    ) async {
      await tester.pumpWidget(createTestWidget());

      await tester.enterText(find.byType(TextFormField), '7');
      await tester.pump();

      expect(errorText(), findsNothing);
      expect(changes, [7]);
    });

    testWidgets(
      'invalid value shows the error and skips onChanged; valid value clears '
      'it and reports the score',
      (tester) async {
        await tester.pumpWidget(
          createTestWidget(scoreFilter: ScoreFilters.endsWith0or5),
        );

        await tester.enterText(find.byType(TextFormField), '7');
        await tester.pump();

        expect(errorText(), findsOneWidget);
        expect(changes, isEmpty);

        await tester.enterText(find.byType(TextFormField), '10');
        await tester.pump();

        expect(errorText(), findsNothing);
        expect(changes, [10]);
      },
    );

    testWidgets('clearing an invalid value removes the error', (tester) async {
      await tester.pumpWidget(
        createTestWidget(scoreFilter: ScoreFilters.endsWith0or5),
      );

      await tester.enterText(find.byType(TextFormField), '7');
      await tester.pump();
      expect(errorText(), findsOneWidget);

      await tester.enterText(find.byType(TextFormField), '');
      await tester.pump();

      expect(errorText(), findsNothing);
      expect(changes, isEmpty);
    });

    testWidgets('submitting an invalid value keeps focus and skips callbacks', (
      tester,
    ) async {
      await tester.pumpWidget(
        createTestWidget(scoreFilter: ScoreFilters.endsWith0or5),
      );

      await tester.enterText(find.byType(TextFormField), '7');
      await tester.pump();
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();

      expect(submits, 0);
      expect(changes, isEmpty);
      expect(fieldHasFocus(tester), isTrue);
      expect(errorText(), findsWidgets);

      // Let the "invalid score" SnackBar time out.
      await tester.pumpAndSettle(const Duration(seconds: 3));
    });

    testWidgets('submitting a valid value reports it and calls onSubmitted', (
      tester,
    ) async {
      await tester.pumpWidget(
        createTestWidget(scoreFilter: ScoreFilters.endsWith0or5),
      );

      await tester.enterText(find.byType(TextFormField), '15');
      await tester.pump();
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();

      expect(submits, 1);
      // Once from typing, once from submit.
      expect(changes, [15, 15]);
      expect(fieldHasFocus(tester), isFalse);
    });

    testWidgets('leaving a field with an invalid value refocuses it and shows '
        'a SnackBar', (tester) async {
      await tester.pumpWidget(
        createTestWidget(scoreFilter: ScoreFilters.endsWith0or5),
      );

      await tester.enterText(find.byType(TextFormField), '7');
      await tester.pump();

      FocusManager.instance.primaryFocus!.unfocus();
      await tester.pump(); // focus listener's post-frame callback
      await tester.pump(); // SnackBar is built

      expect(fieldHasFocus(tester), isTrue);
      expect(
        find.descendant(
          of: find.byType(SnackBar),
          matching: find.text(l10n.invalidScoreForRound),
        ),
        findsOneWidget,
      );

      await tester.pumpAndSettle(const Duration(seconds: 3));
    });
  });

  group('RoundScoreField negative input', () {
    testWidgets('accepts negative scores when allowNegative is true', (
      tester,
    ) async {
      await tester.pumpWidget(createTestWidget(allowNegative: true));

      await tester.enterText(find.byType(TextFormField), '-10');
      await tester.pump();

      expect(find.text('-10'), findsOneWidget);
      expect(changes, [-10]);
    });

    testWidgets('accepts a lone minus sign while typing', (tester) async {
      await tester.pumpWidget(createTestWidget(allowNegative: true));

      await tester.enterText(find.byType(TextFormField), '-');
      await tester.pump();

      // The partial input stays and is not reported as a score.
      expect(find.text('-'), findsOneWidget);
      expect(changes, isEmpty);
    });

    testWidgets('filters out the minus sign by default', (tester) async {
      await tester.pumpWidget(createTestWidget());

      await tester.enterText(find.byType(TextFormField), '-25');
      await tester.pump();

      expect(find.text('25'), findsOneWidget);
      expect(changes, [25]);
    });
  });
}
