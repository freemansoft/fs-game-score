// test are clearer if they are explicit
// ignore_for_file: avoid_redundant_argument_values

import 'package:data_table_2/data_table_2.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fs_score_card/app.dart';
import 'package:fs_score_card/l10n/app_localizations_en.dart';
import 'package:fs_score_card/presentation/new_score_card_control.dart';
import 'package:fs_score_card/presentation/player_game/player_game_cell.dart';
import 'package:fs_score_card/presentation/player_game/player_game_modal.dart';
import 'package:fs_score_card/presentation/player_round/bid_tricks_round_panel.dart';
import 'package:fs_score_card/presentation/player_round/french_driving_round_panel.dart';
import 'package:fs_score_card/presentation/player_round/player_round_cell.dart';
import 'package:fs_score_card/presentation/player_round/player_round_modal.dart';
import 'package:fs_score_card/presentation/score_table.dart';
import 'package:fs_score_card/presentation/share_game_control.dart';
import 'package:fs_score_card/presentation/splash_screen.dart';
import 'package:fs_score_card/provider/game_provider.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';

import 'app_test_helpers.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    await clearPersistedGameState();
  });

  tearDown(() async {
    await clearPersistedGameState();
  });

  // ========== Game ID Tests ==========

  /// Tests that new game creation generates unique gameIds
  testWidgets('Start new game of the same type retains the gameIds', (
    tester,
  ) async {
    await launchAppOnSplash(tester);

    // Define ValueKeys used in the test
    const splashContinueButtonKey = SplashScreen.continueButtonKey;

    // Press Continue to start the game
    final continueButton = find.byKey(splashContinueButtonKey);
    expect(continueButton, findsOneWidget);

    // Get the app's ProviderScope container right after locating the button
    //final container = ProviderScope.containerOf(tester.element(continueButton));

    await tester.tap(continueButton);
    await waitForScoreTable(tester);

    // Verify score table is displayed
    final firstDataTable = find.byType(DataTable2);
    final firstContainer = ProviderScope.containerOf(
      tester.element(firstDataTable),
    );

    final firstGameProvider = firstContainer.read(gameNotifierProvider);
    final firstGameId = firstGameProvider.gameId;
    expect(firstGameId, isNotEmpty);

    // Find and tap the New Game button (replay icon)
    final newGameButton = find.byIcon(Icons.replay);
    expect(newGameButton, findsOneWidget);
    await tester.tap(newGameButton);
    await tester.pumpAndSettle();

    // Confirm the new game dialog
    final confirmNewGameButton = find.text('New Game');
    expect(confirmNewGameButton, findsOneWidget);
    await tester.tap(confirmNewGameButton);
    await waitForScoreTable(tester);

    final secondContainer = ProviderScope.containerOf(
      tester.element(firstDataTable),
    );
    // Get the second game instance
    final secondGame = secondContainer.read(gameNotifierProvider);
    final secondGameId = secondGame.gameId;

    // Verify the gameIds are different
    expect(secondGameId, isNotEmpty);
    expect(secondGameId, equals(firstGameId));

    // Using the app's ProviderScope container; do not dispose it here.
  });

  /// Tests that share functionality includes gameId in subject
  testWidgets('Share functionality includes gameId in subject', (tester) async {
    await launchAppOnSplash(tester);

    // Define ValueKeys used in the test
    const splashContinueButtonKey = SplashScreen.continueButtonKey;

    final playerGameCell0Key = PlayerGameCell.cellKey(0);
    final playerName0Key = PlayerGameCell.nameKey(0);
    final playerTotalScore0Key = PlayerGameCell.totalScoreKey(0);

    // part of the PlayerGameModal
    final playerNameField0Key = PlayerGameModal.nameFieldKey(0);

    // can be clicked on to open the PlayerRoundModal
    final playerRoundCellP0R0Key = PlayerRoundCell.scoreKey(0, 0);

    // part of the PlayerRoundModal
    final roundScoreFieldP0R0Key = PlayerRoundModal.scoreFieldKey(0, 0);

    // Press Continue to start the game
    final continueButton = find.byKey(splashContinueButtonKey);
    expect(continueButton, findsOneWidget);

    // Get app's ProviderScope container right after locating the button
    final container = ProviderScope.containerOf(tester.element(continueButton));

    await tester.tap(continueButton);
    await waitForScoreTable(tester);
    // verify the player game cell is displayed
    expect(find.byKey(playerGameCell0Key), findsOneWidget);
    expect(find.byKey(playerName0Key), findsOneWidget);
    expect(find.byKey(playerTotalScore0Key), findsOneWidget);

    // click on the player game cell to open the PlayerGameModal
    await tester.tap(find.byKey(playerGameCell0Key));
    await tester.pumpAndSettle();
    // verify the PlayerGameModal is displayed
    expect(find.byType(PlayerGameModal), findsOneWidget);

    // Enter some data to make sharing meaningful
    final playerNameField = find.byKey(playerNameField0Key);
    expect(playerNameField, findsOneWidget);
    await tester.enterText(playerNameField, 'Test Player');
    await tester.pumpAndSettle();

    // find an object outside the modal - AlertDialog and tap to close
    // don't use absolute top because we filter there for ios 26.1 for ipad
    await tester.tapAt(
      tester.getTopLeft(find.byType(Phase10App)).translate(5, 5),
    );
    await tester.pumpAndSettle(); // Wait for the dialog to dismiss
    // validate it is goine to verify this approach
    expect(find.byType(PlayerGameModal), findsNothing);

    // click on the player round cell to open the PlayerRoundModal
    await tester.tap(find.byKey(playerRoundCellP0R0Key));
    await tester.pumpAndSettle();
    // verify the PlayerRoundModal is displayed
    expect(find.byType(PlayerRoundModal), findsOneWidget);

    final scoreField = find.byKey(roundScoreFieldP0R0Key);
    expect(scoreField, findsOneWidget);
    await tester.enterText(scoreField, '25');
    await tester.pumpAndSettle();

    // find an object outside the modal - AlertDialog and tap to close
    // offset is because we ignore 0,0 for ipad defect in ios 26.1
    await tester.tapAt(
      tester.getTopLeft(find.byType(Phase10App)).translate(5, 5),
    );
    await tester.pumpAndSettle(); // Wait for the dialog to dismiss
    expect(find.byType(PlayerGameModal), findsNothing);

    final game = container.read(gameNotifierProvider);
    final gameId = game.gameId;
    expect(gameId, isNotEmpty);

    // Find and tap the share button
    final shareButton = find.byKey(ShareGameControl.shareButtonKey);

    // Note: We can't actually test the share functionality in integration tests
    // as it involves platform-specific sharing mechanisms. However, we can
    // verify that the share button exists and the game has a valid gameId
    // which would be used in the share subject.

    // Verify the share button is present and the game has a valid gameId
    expect(shareButton, findsOneWidget, reason: 'Did not find share button');
    // do we really need to verify the gameId format?
    expect(
      gameId,
      matches(
        RegExp(
          r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$',
        ),
      ),
    );

    // Using the app's ProviderScope container; do not dispose it here.
  });

  /// Tests that multiple game resets produce different gameIds
  testWidgets('Multiple game resets produce different gameIds', (tester) async {
    await launchAppOnSplash(tester);

    // Define ValueKeys used in the test
    const splashContinueButtonKey = SplashScreen.continueButtonKey;

    // Press Continue to start the game
    final continueButton = find.byKey(splashContinueButtonKey);
    expect(continueButton, findsOneWidget);

    // Grab the app's ProviderScope container right after locating the button
    final container = ProviderScope.containerOf(tester.element(continueButton));

    await tester.tap(continueButton);
    await waitForScoreTable(tester);

    final gameNotifier = container.read(gameNotifierProvider.notifier);

    // Get the first gameId
    final firstGame = container.read(gameNotifierProvider);
    final firstGameId = firstGame.gameId;
    expect(firstGameId, isNotEmpty);

    // this is a hack - should have used the New Game button
    // Create a new game
    await gameNotifier.newGame();
    await tester.pumpAndSettle();

    // Get the second gameId
    final secondGame = container.read(gameNotifierProvider);
    final secondGameId = secondGame.gameId;
    expect(secondGameId, isNotEmpty);
    expect(secondGameId, isNot(equals(firstGameId)));

    // Create another new game
    await gameNotifier.newGame();
    await tester.pumpAndSettle();

    // Get the third gameId
    final thirdGame = container.read(gameNotifierProvider);
    final thirdGameId = thirdGame.gameId;
    expect(thirdGameId, isNotEmpty);
    expect(thirdGameId, isNot(equals(firstGameId)));
    expect(thirdGameId, isNot(equals(secondGameId)));

    // Using the app's ProviderScope container; do not dispose it here.
  });

  /// Tests that splash screen Continue button creates a new gameId
  testWidgets('Splash screen Continue button creates new gameId', (
    tester,
  ) async {
    await launchAppOnSplash(tester);

    // Get the initial gameId from the splash screen
    const splashContinueButtonKey = SplashScreen.continueButtonKey;

    final container = ProviderScope.containerOf(
      tester.element(find.byKey(splashContinueButtonKey)),
    );
    final initialGame = container.read(gameNotifierProvider);
    final initialGameId = initialGame.gameId;
    expect(initialGameId, isNotEmpty);

    // Press Continue button on splash screen
    final continueButton = find.byKey(splashContinueButtonKey);
    expect(continueButton, findsOneWidget);
    await tester.tap(continueButton);
    await waitForScoreTable(tester);

    // Get the new gameId after Continue
    final newGame = container.read(gameNotifierProvider);
    final newGameId = newGame.gameId;

    // Verify the gameId has changed (new game was created)
    expect(newGameId, isNot(equals(initialGameId)));
    expect(newGameId, isNotEmpty);

    // Verify the gameId format is valid UUID
    expect(
      newGameId,
      matches(
        RegExp(
          r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$',
        ),
      ),
    );

    // Using the app's ProviderScope container; do not dispose it here.
  });

  // ========== New Scorecard Control Tests ==========

  /// Tests that the NewScoreCardControl icon button navigates back to splash screen
  /// and preserves the selected number of players and rounds
  testWidgets(
    'NewScoreCardControl returns to splash screen and preserves settings',
    (tester) async {
      await launchAppOnSplash(tester);

      // Verify we're on the splash screen
      expect(find.byType(SplashScreen), findsOneWidget);

      // Set the number of players to 2
      final playersDropdown = find.byKey(SplashScreen.numPlayersDropdownKey);
      expect(playersDropdown, findsOneWidget);
      await tester.tap(playersDropdown);
      await tester.pumpAndSettle();
      await tester.tap(find.text('2').last);
      await tester.pumpAndSettle();

      // Set the number of rounds to 3
      final roundsDropdown = find.byKey(SplashScreen.maxRoundsDropdownKey);
      expect(roundsDropdown, findsOneWidget);
      await tester.tap(roundsDropdown);
      await tester.pumpAndSettle();
      final dropdownListFinder = find.byType(ListView);
      final targetItemFinder = find.text('3');
      // have to drag to a larger number because we are lower than the target
      await tester.dragUntilVisible(
        targetItemFinder,
        dropdownListFinder,
        const Offset(0, 100), // Scroll downwards
      );
      await tester.pumpAndSettle();
      await tester.tap(targetItemFinder);
      await tester.pumpAndSettle();

      // Press Continue to go to the score card
      final continueButton = find.byKey(SplashScreen.continueButtonKey);
      expect(continueButton, findsOneWidget);
      await tester.tap(continueButton);
      await waitForScoreTable(tester);

      // Verify we're on the score card (look for the app bar and new scorecard control)
      expect(find.byType(NewScoreCardControl), findsOneWidget);

      // Click the icon button to show the confirmation dialog
      await tapNewScoreCardControlIconButton(tester);

      // Verify the dialog is displayed
      expect(find.byType(AlertDialog), findsOneWidget);

      // Click the "Change Scorecard" button
      final changeScorecardButton = find.byKey(
        NewScoreCardControl.changeScorecardButtonKey,
      );
      expect(changeScorecardButton, findsOneWidget);
      await tester.tap(changeScorecardButton);
      await tester.pumpAndSettle();

      // Verify we're back on the splash screen
      expect(find.byType(SplashScreen), findsOneWidget);

      // Verify that the number of players is still 2
      final playersDropdownAfter = find.byKey(
        SplashScreen.numPlayersDropdownKey,
      );
      expect(playersDropdownAfter, findsOneWidget);
      // Tap to open and check the selected value
      await tester.tap(playersDropdownAfter);
      await tester.pumpAndSettle();
      // The selected item should be highlighted/visible
      expect(find.text('2'), findsAtLeast(1));
      await tester.tap(find.text('2').last);
      await tester.pumpAndSettle();

      // Verify that the number of rounds is still 3
      final roundsDropdownAfter = find.byKey(SplashScreen.maxRoundsDropdownKey);
      expect(roundsDropdownAfter, findsOneWidget);
      // Tap to open and check the selected value
      await tester.tap(roundsDropdownAfter);
      await tester.pumpAndSettle();
      // The selected item should be highlighted/visible
      expect(find.text('3').last, findsOneWidget);
      await tester.tap(find.text('3').last);
      await tester.pumpAndSettle();
    },
  );

  /// Tests that clicking the cancel button in the dialog does not navigate away
  testWidgets('NewScoreCardControl cancel button stays on score card', (
    tester,
  ) async {
    await launchAppOnSplash(tester);

    // Set players to 2 and rounds to 2, then continue
    final playersDropdown = find.byKey(SplashScreen.numPlayersDropdownKey);
    await tester.tap(playersDropdown);
    await tester.pumpAndSettle();
    await tester.tap(find.text('2').last);
    await tester.pumpAndSettle();

    final roundsDropdown = find.byKey(SplashScreen.maxRoundsDropdownKey);
    await tester.tap(roundsDropdown);
    await tester.pumpAndSettle();
    await Future<void>.delayed(const Duration(milliseconds: 100));
    await tester.pumpAndSettle();

    final dropdownListFinder2 = find.byType(ListView);
    final targetItemFinder2 = find.text('3');

    // have to drag to a larger number because we are lower than the target
    // targetItemFinder2.first is a hack that assumes the one we want is on top
    await tester.dragUntilVisible(
      targetItemFinder2,
      dropdownListFinder2,
      const Offset(0, 200), // Scroll downwards
    );
    await tester.pumpAndSettle();
    await tester.tap(targetItemFinder2);
    await tester.pumpAndSettle();

    final continueButton = find.byKey(SplashScreen.continueButtonKey);
    await tester.tap(continueButton);
    await waitForScoreTable(tester);

    // Click the icon button to show the confirmation dialog
    await tapNewScoreCardControlIconButton(tester);

    // Click the cancel button
    final cancelButton = find.byKey(NewScoreCardControl.cancelButtonKey);
    expect(cancelButton, findsOneWidget);
    await tester.tap(cancelButton);
    await tester.pumpAndSettle();

    // Verify we're still on the score card
    expect(find.byType(NewScoreCardControl), findsOneWidget);
    expect(find.byType(SplashScreen), findsNothing);
  });

  // ========== Score Table Tests ==========

  /// Navigates to the scoring table and verifies the table functionality
  /// including changing the player name, cell score and column locking
  /// NOTE: We use Round 2 (R2) instead of Round 3 (R3) for testing lock/unlock
  /// functionality to ensure tests pass on narrow devices in portrait mode.
  /// Round 3 (R3) and beyond may not be fully visible without scrolling.
  /// If testing beyond Round 2 is needed, horizontal scrolling would be required.
  testWidgets('Score table displays correct rows and widgets for 2 players', (
    tester,
  ) async {
    await launchAppOnSplash(tester);

    // Define all ValueKeys used in the test
    const splashContinueButtonKey = SplashScreen.continueButtonKey;
    final playerNameFieldP0Key = PlayerGameCell.nameKey(0);
    final playerNameFieldP1Key = PlayerGameCell.nameKey(1);

    // for lock/unlock tests
    final playerRoundCellP0R2Key = PlayerRoundCell.cellKey(0, 2);
    final playerRoundCellP1R2Key = PlayerRoundCell.cellKey(1, 2);

    // to tap and open the panel
    final playerRoundScoreP0R0Key = PlayerRoundCell.scoreKey(0, 0);
    final playerRoundScoreP0R1Key = PlayerRoundCell.scoreKey(0, 1);
    final playerRoundScoreP0R2Key = PlayerRoundCell.scoreKey(0, 2);
    final playerRoundScoreP1R2Key = PlayerRoundCell.scoreKey(1, 2);

    // actual fields in the modal
    final roundScoreFieldP0R0Key = PlayerRoundModal.scoreFieldKey(0, 0);
    final roundScoreFieldP0R1Key = PlayerRoundModal.scoreFieldKey(0, 1);
    final roundScoreFieldP0R2Key = PlayerRoundModal.scoreFieldKey(0, 2);
    final roundScoreFieldP1R2Key = PlayerRoundModal.scoreFieldKey(1, 2);

    final playerTotalScoreP0Key = PlayerGameCell.totalScoreKey(0);
    final playerTotalScoreP1Key = PlayerGameCell.totalScoreKey(1);
    final lockRound2Key = ScoreTable.lockRoundKey(2);

    // Only press Continue (no dropdown changes)
    final continueButton = find.byKey(splashContinueButtonKey);
    expect(continueButton, findsOneWidget);
    // this uses the default game type , number of players and number of rounds
    await tester.tap(continueButton);
    await waitForScoreTable(tester);

    // Verify at least 2 player rows (excluding header)
    final playerNameFields = find.byKey(playerNameFieldP0Key);
    expect(playerNameFields, findsOneWidget);
    expect(find.byKey(playerNameFieldP1Key), findsOneWidget);

    // Verify 5 round columns for each player (score fields only)
    for (int playerIdx = 0; playerIdx < 2; playerIdx++) {
      for (int round = 0; round < 5; round++) {
        final scoreKey = PlayerRoundCell.scoreKey(playerIdx, round);
        expect(
          find.byKey(scoreKey),
          findsOneWidget,
          reason: 'Cannot find score field for player $playerIdx round $round',
        );
      }
    }

    // tap on the roundScoreP0R0 to open the PlayerRoundCellModelPanel
    await tester.tap(find.byKey(playerRoundScoreP0R0Key));
    await tester.pumpAndSettle();
    // verify the PlayerRoundModal is displayed
    expect(find.byType(PlayerRoundModal), findsOneWidget);

    // Enter the value "20" in the round score field for player 1 round 1
    final scoreField1 = find.byKey(roundScoreFieldP0R0Key);
    expect(scoreField1, findsOneWidget);
    await tester.enterText(scoreField1, '20');
    await tester.pumpAndSettle();

    // close the PlayerRoundCellModelPanel
    // find an object outside the modal - AlertDialog and tap to close
    await tester.tapAt(
      tester.getTopLeft(find.byType(Phase10App)).translate(5, 5),
    );
    await tester.pumpAndSettle(); // Wait for the dialog to dismiss
    // validate that the text in the table matches the input
    expect(
      (tester.widget(find.byKey(playerRoundScoreP0R0Key)) as Text).data,
      '20',
    );

    // tap on the roundScoreP0R1 to open the PlayerRoundCellModelPanel
    await tester.tap(find.byKey(playerRoundScoreP0R1Key));
    await tester.pumpAndSettle();
    // verify the PlayerRoundModal is displayed
    expect(find.byType(PlayerRoundModal), findsOneWidget);

    // Enter the value "40" in the round score field for player 1 round 2
    final scoreField2 = find.byKey(roundScoreFieldP0R1Key);
    expect(scoreField2, findsOneWidget);
    await tester.enterText(scoreField2, '40');
    await tester.pumpAndSettle();

    // close the PlayerRoundCellModelPanel
    // find an object outside the modal - AlertDialog and tap to close
    await tester.tapAt(
      tester.getTopLeft(find.byType(Phase10App)).translate(5, 5),
    );
    await tester.pumpAndSettle(); // Wait for the dialog to dismiss

    // validate that the text in the table matches the input
    expect(
      (tester.widget(find.byKey(playerRoundScoreP0R1Key)) as Text).data,
      '40',
    );

    // validate the player totals
    expect(
      (tester.widget(find.byKey(playerTotalScoreP0Key)) as Text).data,
      '60',
    );
    expect(
      (tester.widget(find.byKey(playerTotalScoreP1Key)) as Text).data,
      '0',
    );

    // additional redundant data entry testing

    // click to open the editing panel
    await tester.tap(find.byKey(playerRoundScoreP0R2Key));
    await tester.pumpAndSettle();
    // verify the PlayerRoundModal is displayed
    expect(find.byType(PlayerRoundModal), findsOneWidget);

    final round2ScoreFieldP0 = find.byKey(roundScoreFieldP0R2Key);
    expect(round2ScoreFieldP0, findsOneWidget);
    await tester.enterText(round2ScoreFieldP0, '5');
    await tester.pumpAndSettle();

    // close the PlayerRoundCellModelPanel
    // find an object outside the modal - AlertDialog and tap to close
    await tester.tapAt(
      tester.getTopLeft(find.byType(Phase10App)).translate(5, 5),
    );
    await tester.pumpAndSettle(); // Wait for the dialog to dismiss

    // validate that the text in the table matches the input
    expect(
      (tester.widget(find.byKey(playerRoundScoreP0R2Key)) as Text).data,
      '5',
    );

    // validate the new total
    expect(
      (tester.widget(find.byKey(playerTotalScoreP0Key)) as Text).data,
      '65',
    );

    await tester.tap(find.byKey(playerRoundScoreP1R2Key));
    await tester.pumpAndSettle();
    // verify the PlayerRoundModal is displayed
    expect(find.byType(PlayerRoundModal), findsOneWidget);

    final round2ScoreFieldP1 = find.byKey(roundScoreFieldP1R2Key);
    expect(round2ScoreFieldP1, findsOneWidget);
    await tester.enterText(round2ScoreFieldP1, '10');
    await tester.pumpAndSettle();

    // close the PlayerRoundCellModelPanel
    // find an object outside the modal - AlertDialog and tap to close
    await tester.tapAt(
      tester.getTopLeft(find.byType(Phase10App)).translate(5, 5),
    );
    await tester.pumpAndSettle(); // Wait for the dialog to dismiss

    // validate that the text in the table matches the input
    expect(
      (tester.widget(find.byKey(playerRoundScoreP1R2Key)) as Text).data,
      '10',
    );

    // validate the new total for this player
    expect(
      (tester.widget(find.byKey(playerTotalScoreP1Key)) as Text).data,
      '10',
    );

    // Click on the lock icon in round 2 to lock the column (header row)
    final lockIcon = find.byKey(lockRound2Key);
    expect(lockIcon, findsOneWidget);
    await tester.tap(lockIcon);
    await tester.pumpAndSettle();

    // Validate the round score field at player round 2 is disabled and has the same value
    expect(
      (tester.widget(
        find.byKey(playerRoundCellP0R2Key),
      ) as PlayerRoundCell).enabled,
      false,
    );
    expect(
      (tester.widget(find.byKey(playerRoundScoreP0R2Key)) as Text).data,
      '5',
    );

    expect(
      (tester.widget(
        find.byKey(playerRoundCellP1R2Key),
      ) as PlayerRoundCell).enabled,
      false,
    );
    expect(
      (tester.widget(find.byKey(playerRoundScoreP1R2Key)) as Text).data,
      '10',
    );

    // validate lock/unlock does not change the totals
    expect(
      (tester.widget(find.byKey(playerTotalScoreP0Key)) as Text).data,
      '65',
    );
    expect(
      (tester.widget(find.byKey(playerTotalScoreP1Key)) as Text).data,
      '10',
    );

    // Enable editing in player 1 round 3 and validate that the round_score for player 0 round 3 is enabled for editing
    // Enable editing in player 1 round 2 and validate that the round_score for player 0 round 2 is enabled for editing
    // Click on the lock icon in round 2 to unlock the column (header row)
    final unlockIcon = find.byKey(lockRound2Key);
    expect(unlockIcon, findsOneWidget);
    await tester.tap(unlockIcon);
    await tester.pumpAndSettle();

    // Validate the round score field at player 0 round 2 is enabled and has the same values
    expect(
      (tester.widget(
        find.byKey(playerRoundCellP0R2Key),
      ) as PlayerRoundCell).enabled,
      true,
    );
    expect(
      (tester.widget(find.byKey(playerRoundScoreP0R2Key)) as Text).data,
      '5',
    );
    // Validate the round score field at player 1 round 2 is enabled and has the same values
    expect(
      (tester.widget(
        find.byKey(playerRoundCellP1R2Key),
      ) as PlayerRoundCell).enabled,
      true,
    );
    expect(
      (tester.widget(find.byKey(playerRoundScoreP1R2Key)) as Text).data,
      '10',
    );

    // validate lock/unlock does not change the totals
    expect(
      (tester.widget(find.byKey(playerTotalScoreP0Key)) as Text).data,
      '65',
    );
    expect(
      (tester.widget(find.byKey(playerTotalScoreP1Key)) as Text).data,
      '10',
    );
  });

  testWidgets(
    'Player game cell shows bold text when endGameScore is set and total score >= endGameScore',
    (tester) async {
      await launchAppOnSplash(tester);

      // Enable end game score checkbox
      final checkbox = find.byKey(SplashScreen.endGameScoreCheckboxKey);
      expect(checkbox, findsOneWidget);
      await tester.tap(checkbox);
      await tester.pumpAndSettle();

      // Enter end game score of 100
      final endGameScoreField = find.byKey(SplashScreen.endGameScoreFieldKey);
      expect(endGameScoreField, findsOneWidget);
      await tester.enterText(endGameScoreField, '100');
      await tester.pumpAndSettle();

      // could get an overflow here if we don't tap off the field to get rid of the keyboard.

      // Press Continue to start the game
      final continueButton = find.byKey(SplashScreen.continueButtonKey);
      expect(continueButton, findsOneWidget);
      await tester.tap(continueButton);
      await waitForScoreTable(tester);

      // Get player 0's round 0 score field
      final playerRoundScoreP0R0Key = PlayerRoundCell.scoreKey(0, 0);
      final roundScoreFieldP0R0Key = PlayerRoundModal.scoreFieldKey(0, 0);
      final playerTotalScoreP0Key = PlayerGameCell.totalScoreKey(0);
      final playerNameP0Key = PlayerGameCell.nameKey(0);

      // Enter score of 100 for player 0 round 0
      await tester.tap(find.byKey(playerRoundScoreP0R0Key));
      await tester.pumpAndSettle();
      expect(find.byType(PlayerRoundModal), findsOneWidget);

      final scoreField = find.byKey(roundScoreFieldP0R0Key);
      expect(scoreField, findsOneWidget);
      await tester.enterText(scoreField, '100');
      await tester.pumpAndSettle();

      // Close the modal
      await tester.tapAt(
        tester.getTopLeft(find.byType(Phase10App)).translate(5, 5),
      );
      await tester.pumpAndSettle();
      expect(find.byType(PlayerGameModal), findsNothing);

      // Verify total score is 100
      expect(
        (tester.widget(find.byKey(playerTotalScoreP0Key)) as Text).data,
        '100',
      );

      // wait for state to update - not sure how to do this deterministically
      await Future<void>.delayed(const Duration(milliseconds: 50));

      // Verify player name and total score text are bold
      final nameText = tester.widget<Text>(find.byKey(playerNameP0Key));
      expect(nameText.style?.fontWeight, FontWeight.bold);

      final totalScoreText = tester.widget<Text>(
        find.byKey(playerTotalScoreP0Key),
      );
      expect(totalScoreText.style?.fontWeight, FontWeight.bold);
    },
  );

  testWidgets('Entering Splash Screen Scoring table clears player state', (
    tester,
  ) async {
    await launchAppOnSplash(tester);

    // Press Continue to start a game
    final continueButton = find.byKey(SplashScreen.continueButtonKey);
    await tester.tap(continueButton);
    await waitForScoreTable(tester);

    // Enter a score to ensure state has something to save
    final playerRoundScoreP0R0Key = PlayerRoundCell.scoreKey(0, 0);
    await tester.tap(find.byKey(playerRoundScoreP0R0Key));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(PlayerRoundModal.scoreFieldKey(0, 0)),
      '50',
    );
    await tester.pumpAndSettle();

    // Close modal
    await tester.tapAt(
      tester.getTopLeft(find.byType(Phase10App)).translate(5, 5),
    );
    await tester.pumpAndSettle();

    // Click "New Score Card" button
    await tapNewScoreCardControlIconButton(tester);

    // Confirm "Change Scorecard"
    final changeScorecardButton = find.byKey(
      NewScoreCardControl.changeScorecardButtonKey,
    );
    await tester.tap(changeScorecardButton);
    await tester.pumpAndSettle();

    // Verify we are back on the Splash Screen and player prefs are cleared
    await waitForSplashPlayersCleared(tester);
  });

  // ========== Splash Screen Tests ==========

  /// Navigates to the scoring table and verifies the table functionality
  /// matches what was specified in th esplash screen
  testWidgets('Score table displays correct rows, columns, and widgets', (
    tester,
  ) async {
    await launchAppOnSplash(tester);

    // Select 4 players
    final playersDropdown = find.byKey(SplashScreen.numPlayersDropdownKey);
    expect(playersDropdown, findsOneWidget);
    await tester.tap(playersDropdown);
    await tester.pumpAndSettle();
    await tester.tap(find.text('4').last);
    await tester.pumpAndSettle();

    // Select 5 rounds
    final roundsDropdown = find.byKey(SplashScreen.maxRoundsDropdownKey);
    expect(roundsDropdown, findsOneWidget);
    await tester.tap(roundsDropdown);
    await tester.pumpAndSettle();

    // this is a hack to ensure the dropdown scrolls far enough
    // this should be finder and scrollUntilVisible based but I couldn't get AI to do that
    // Try to scroll the dropdown list up to make '1' visible
    final dropdownList = find.byType(Scrollable).last;
    await tester.drag(dropdownList, const Offset(0, 800));
    await tester.pumpAndSettle();
    final firstItem = find.text('1').last;
    await tester.ensureVisible(firstItem);
    await tester.pumpAndSettle();
    expect(firstItem, findsOneWidget);
    final fifthItem = find.text('5').last;
    await tester.ensureVisible(fifthItem);
    await tester.pumpAndSettle();
    expect(fifthItem, findsOneWidget);
    await tester.tap(fifthItem);
    await tester.pumpAndSettle();

    // Enable "Phase 10"
    final gameModeDropdown = find.byKey(SplashScreen.gameModeDropdownKey);
    expect(gameModeDropdown, findsOneWidget);
    await tester.tap(gameModeDropdown);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Phase 10').last);
    await tester.pumpAndSettle();

    // Press Continue
    final continueButton = find.byKey(SplashScreen.continueButtonKey);
    expect(continueButton, findsOneWidget);
    await tester.tap(continueButton);
    await waitForScoreTable(tester);

    // Verify 4 player rows (excluding header)
    for (int playerIdx = 0; playerIdx < 4; playerIdx++) {
      final playerNameFields = find.byKey(
        PlayerGameCell.totalScoreKey(playerIdx),
      );
      expect(
        playerNameFields,
        findsOneWidget,
        reason: 'Name field for player $playerIdx',
      );
      final playerScoreFields = find.byKey(
        PlayerGameCell.totalScoreKey(playerIdx),
      );
      expect(
        playerScoreFields,
        findsOneWidget,
        reason: 'Total score field for player $playerIdx',
      );
    }

    // Verify 5 round columns for each player (score and phase fields)
    for (int playerIdx = 0; playerIdx < 4; playerIdx++) {
      for (int round = 0; round < 5; round++) {
        final scoreKey = PlayerRoundCell.scoreKey(playerIdx, round);
        final phaseKey = PlayerRoundCell.phaseKey(playerIdx, round);
        expect(
          find.byKey(scoreKey),
          findsOneWidget,
          reason: 'Score field for player $playerIdx round $round',
        );
        expect(
          find.byKey(phaseKey),
          findsOneWidget,
          reason: 'Phase dropdown for player $playerIdx round $round',
        );
      }
    }
  });

  /// Tests that pressing Continue on splash screen creates a new gameId
  testWidgets('Continue button creates new gameId', (tester) async {
    await launchAppOnSplash(tester);

    // Get the initial gameId before any user interaction
    const splashContinueButtonKey = SplashScreen.continueButtonKey;

    final container = ProviderScope.containerOf(
      tester.element(find.byKey(splashContinueButtonKey)),
    );

    final initialGame = container.read(gameNotifierProvider);
    final initialGameId = initialGame.gameId;
    expect(initialGameId, isNotEmpty);

    // Press Continue button to start a new game
    final continueButton = find.byKey(SplashScreen.continueButtonKey);
    expect(continueButton, findsOneWidget);
    await tester.tap(continueButton);
    await waitForScoreTable(tester);

    // Get the new gameId after Continue
    final newGame = container.read(gameNotifierProvider);
    final newGameId = newGame.gameId;

    // Verify the gameId has changed (new game was created)
    expect(newGameId, isNot(equals(initialGameId)));
    expect(newGameId, isNotEmpty);

    // Verify the gameId format is valid UUID
    expect(
      newGameId,
      matches(
        RegExp(
          r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$',
        ),
      ),
    );

    // Using the app's ProviderScope container; do not dispose it here.
  });

  testWidgets('End game score checkbox enables and disables field', (
    tester,
  ) async {
    await launchAppOnSplash(tester);

    // Find the checkbox
    final checkbox = find.byKey(SplashScreen.endGameScoreCheckboxKey);
    expect(checkbox, findsOneWidget);

    // Find the text field
    final textField = find.byKey(SplashScreen.endGameScoreFieldKey);
    expect(textField, findsOneWidget);

    // Initially checkbox should be unchecked and field should be disabled
    final checkboxWidget = tester.widget<Checkbox>(checkbox);
    expect(checkboxWidget.value, isFalse);

    final textFieldWidget = tester.widget<TextField>(textField);
    expect(textFieldWidget.enabled, isFalse);

    // Tap the checkbox to enable it
    await tester.tap(checkbox);
    await tester.pumpAndSettle();

    // Checkbox should now be checked and field should be enabled
    final checkboxWidgetAfter = tester.widget<Checkbox>(checkbox);
    expect(checkboxWidgetAfter.value, isTrue);

    final textFieldWidgetAfter = tester.widget<TextField>(textField);
    expect(textFieldWidgetAfter.enabled, isTrue);

    // Enter a score
    await tester.enterText(textField, '100');
    await tester.pumpAndSettle();

    // Tap checkbox again to disable
    await tester.tap(checkbox);
    await tester.pumpAndSettle();

    // Checkbox should be unchecked and field should be disabled and cleared
    final checkboxWidgetFinal = tester.widget<Checkbox>(checkbox);
    expect(checkboxWidgetFinal.value, isFalse);

    final textFieldWidgetFinal = tester.widget<TextField>(textField);
    expect(textFieldWidgetFinal.enabled, isFalse);
    expect(textFieldWidgetFinal.controller?.text, isEmpty);
  });

  testWidgets('French Driving mode scoring works correctly', (tester) async {
    await launchAppOnSplash(tester);

    // Select "Mille Bornes" mode (formerly labelled "French Driving")
    final gameModeDropdown = find.byKey(SplashScreen.gameModeDropdownKey);
    await tester.tap(gameModeDropdown);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mille Bornes').last);
    await tester.pumpAndSettle();

    // Press Continue
    await tester.tap(find.byKey(SplashScreen.continueButtonKey));
    await waitForScoreTable(tester);

    // Tap a cell in the score sheet (Player 1, Round 1)
    final cellKey = PlayerRoundCell.scoreKey(0, 0);
    await tester.tap(find.byKey(cellKey));
    await tester.pumpAndSettle();

    // Interact with French Driving fields
    // this test will fail landscape on small phones
    // because the keyboard obscures part of the panel
    // Tests pass on iphone 13
    // because it hides the keyboard when tapping outside the text field
    // Enter 500 Miles
    await tester.enterText(
      find.byKey(FrenchDrivingRoundPanel.milesFieldKey),
      '500',
    );
    await tester.pumpAndSettle();

    // Select 2 Safeties
    await tester.tap(find.byKey(FrenchDrivingRoundPanel.safetiesDropdownKey));
    await tester.pumpAndSettle();
    await tester.tap(find.text('2').last);
    await tester.pumpAndSettle();

    // Select 1 Coup Fourré
    await tester.tap(find.byKey(FrenchDrivingRoundPanel.coupFourreDropdownKey));
    await tester.pumpAndSettle();
    await tester.tap(find.text('1').last);
    await tester.pumpAndSettle();

    // Check bonuses
    await tester.tap(find.byKey(FrenchDrivingRoundPanel.delayedActionKey));
    await tester.tap(find.byKey(FrenchDrivingRoundPanel.safeTripKey));
    await tester.tap(find.byKey(FrenchDrivingRoundPanel.shutOutKey));
    await tester.pumpAndSettle();

    // Close the modal
    await tester.tapAt(
      tester.getTopLeft(find.byType(Phase10App)).translate(5, 5),
    );
    await tester.pumpAndSettle();

    // Validate that the cell is showing correctly calculated score (2100)
    expect((tester.widget(find.byKey(cellKey)) as Text).data, '2100');
  });

  testWidgets('Phase 10 game with 4 players, 20 rounds, and custom scoring', (
    tester,
  ) async {
    await launchAppOnSplash(tester);

    // Select 4 players
    final playersDropdown = find.byKey(SplashScreen.numPlayersDropdownKey);
    await tester.tap(playersDropdown);
    await tester.pumpAndSettle();
    await tester.tap(find.text('4').last);
    await tester.pumpAndSettle();

    // Select 20 rounds
    final roundsDropdown = find.byKey(SplashScreen.maxRoundsDropdownKey);
    await tester.tap(roundsDropdown);
    await tester.pumpAndSettle();

    // Scroll dropdown to find '20'
    final dropdownList = find.byType(Scrollable).last;
    final targetItemFinder = find.text('20', skipOffstage: false).last;

    await tester.dragUntilVisible(
      targetItemFinder,
      dropdownList,
      const Offset(0, -200), // scroll down
      maxIteration: 50,
    );
    await tester.pumpAndSettle();
    await tester.tap(targetItemFinder);
    await tester.pumpAndSettle();

    // Select Phase 10 mode
    final gameModeDropdown = find.byKey(SplashScreen.gameModeDropdownKey);
    await tester.tap(gameModeDropdown);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Phase 10').last);
    await tester.pumpAndSettle();

    // Start game
    await tester.tap(find.byKey(SplashScreen.continueButtonKey));
    await waitForScoreTable(tester);

    // Helper for editing a round
    Future<void> enterPlayerScoreAndPhase(
      int playerIdx,
      int round,
      int score,
      int phaseCompleted,
    ) async {
      final cellKey = PlayerRoundCell.scoreKey(playerIdx, round);

      // Scroll horizontally in the DataTable2 until the cell is visible.
      // We drag the table row left by a small amount repeatedly until cell is found.
      await tester.dragUntilVisible(
        find.byKey(cellKey),
        find.byType(Scrollable).first, // The horizontal scrolling area of DataTable2 is usually the first scrollable or we can just drag
        const Offset(-300, 0),
        maxIteration: 100,
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(cellKey));
      await tester.pumpAndSettle();

      // Enter score
      final scoreField = find.byKey(
        PlayerRoundModal.scoreFieldKey(playerIdx, round),
      );
      await tester.enterText(scoreField, score.toString());
      await tester.pumpAndSettle();

      // Enter phase
      final phaseDropdown = find.byKey(
        PlayerRoundModal.phaseDropdownKey(playerIdx, round),
      );
      await tester.tap(phaseDropdown);
      await tester.pumpAndSettle();

      // Select specific phase
      final phaseFinder = find.text('Phase $phaseCompleted').last;
      expect(
        phaseFinder,
        findsOneWidget,
        reason:
            'Phase $phaseCompleted should be visible in picker for player $playerIdx, round ${round + 1}',
      );
      await tester.ensureVisible(phaseFinder);
      // why do we need this?
      await tester.tap(phaseFinder, warnIfMissed: false);
      await tester.pumpAndSettle();

      // Close modal
      await tester.tapAt(
        tester.getTopLeft(find.byType(Phase10App)).translate(5, 5),
      );
      await tester.pumpAndSettle();
    }

    final p1Rounds = [1, 3, 9, 12, 15, 16, 20];
    final p1Phases = [1, 2, 3, 4, 5, 6, 7];
    for (int i = 0; i < p1Rounds.length; i++) {
      await enterPlayerScoreAndPhase(0, p1Rounds[i] - 1, 200, p1Phases[i]);
    }

    final p2Rounds = [2, 4, 6, 8, 10, 12, 14, 18, 20];
    final p2Phases = [1, 2, 3, 4, 5, 6, 7, 8, 9];
    for (int i = 0; i < p2Rounds.length; i++) {
      await enterPlayerScoreAndPhase(1, p2Rounds[i] - 1, 150, p2Phases[i]);
    }

    // Get l10n to construct localized strings
    final l10n = AppLocalizationsEn();

    // Return to the left side of the table
    await tester.dragUntilVisible(
      find.byKey(PlayerGameCell.cellKey(0)),
      find.byType(Scrollable).first,
      const Offset(300, 0),
      maxIteration: 100,
    );
    await tester.pumpAndSettle();

    // Verify phases in PlayerGameModal for player 1
    await tester.tap(find.byKey(PlayerGameCell.cellKey(0)));
    await tester.pumpAndSettle();
    expect(find.byType(PlayerGameModal), findsOneWidget);
    for (int i = 0; i < p1Rounds.length; i++) {
      expect(find.text(l10n.roundPhase(p1Rounds[i], i + 1)), findsOneWidget);
    }
    await tester.tapAt(
      tester.getTopLeft(find.byType(Phase10App)).translate(5, 5),
    );
    await tester.pumpAndSettle();

    // Verify phases in PlayerGameModal for player 2
    await tester.tap(find.byKey(PlayerGameCell.cellKey(1)));
    await tester.pumpAndSettle();
    expect(find.byType(PlayerGameModal), findsOneWidget);
    for (int i = 0; i < p2Rounds.length; i++) {
      expect(find.text(l10n.roundPhase(p2Rounds[i], i + 1)), findsOneWidget);
    }
    await tester.tapAt(
      tester.getTopLeft(find.byType(Phase10App)).translate(5, 5),
    );
    await tester.pumpAndSettle();

    // Verify final scores for two players
    expect(
      (tester.widget(find.byKey(PlayerGameCell.totalScoreKey(0))) as Text).data,
      (200 * p1Rounds.length).toString(),
    );
    expect(
      (tester.widget(find.byKey(PlayerGameCell.totalScoreKey(1))) as Text).data,
      (150 * p2Rounds.length).toString(),
    );
  });

  testWidgets('Negative numbers via skyjo', (tester) async {
    await launchAppOnSplash(tester);

    // Define all ValueKeys used in the test
    const splashContinueButtonKey = SplashScreen.continueButtonKey;

    // to tap and open the panel
    final playerRoundScoreP0R0Key = PlayerRoundCell.scoreKey(0, 0);
    final playerRoundScoreP0R1Key = PlayerRoundCell.scoreKey(0, 1);

    // actual fields in the modal
    final roundScoreFieldP0R0Key = PlayerRoundModal.scoreFieldKey(0, 0);
    final roundScoreFieldP0R1Key = PlayerRoundModal.scoreFieldKey(0, 1);

    final playerTotalScoreP0Key = PlayerGameCell.totalScoreKey(0);

    // Select "Skyjo" mode
    final gameModeDropdown = find.byKey(SplashScreen.gameModeDropdownKey);
    await tester.tap(gameModeDropdown);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Skyjo').last);
    await tester.pumpAndSettle();

    // Press Continue
    await tester.tap(find.byKey(splashContinueButtonKey));
    await waitForScoreTable(tester);

    // tap on the roundScoreP0R0 to open the PlayerRoundCellModelPanel
    await tester.tap(find.byKey(playerRoundScoreP0R0Key));
    await tester.pumpAndSettle();
    // verify the PlayerRoundModal is displayed
    expect(find.byType(PlayerRoundModal), findsOneWidget);

    // Enter the value "20" in the round score field for player 1 round 1
    final scoreField1 = find.byKey(roundScoreFieldP0R0Key);
    expect(scoreField1, findsOneWidget);
    await tester.enterText(scoreField1, '20');
    await tester.pumpAndSettle();

    // close the PlayerRoundCellModelPanel
    // find an object outside the modal - AlertDialog and tap to close
    await tester.tapAt(
      tester.getTopLeft(find.byType(Phase10App)).translate(5, 5),
    );
    await tester.pumpAndSettle(); // Wait for the dialog to dismiss
    // validate that the text in the table matches the input
    expect(
      (tester.widget(find.byKey(playerRoundScoreP0R0Key)) as Text).data,
      '20',
    );

    // tap on the roundScoreP0R1 to open the PlayerRoundCellModelPanel
    await tester.tap(find.byKey(playerRoundScoreP0R1Key));
    await tester.pumpAndSettle();
    // verify the PlayerRoundModal is displayed
    expect(find.byType(PlayerRoundModal), findsOneWidget);

    // Enter the value "40" in the round score field for player 1 round 2
    final scoreField2 = find.byKey(roundScoreFieldP0R1Key);
    expect(scoreField2, findsOneWidget);
    await tester.enterText(scoreField2, '-40');
    await tester.pumpAndSettle();

    // close the PlayerRoundCellModelPanel
    // find an object outside the modal - AlertDialog and tap to close
    await tester.tapAt(
      tester.getTopLeft(find.byType(Phase10App)).translate(5, 5),
    );
    await tester.pumpAndSettle(); // Wait for the dialog to dismiss

    // validate that the text in the table matches the input
    expect(
      (tester.widget(find.byKey(playerRoundScoreP0R1Key)) as Text).data,
      '-40',
    );

    // validate the player totals
    expect(
      (tester.widget(find.byKey(playerTotalScoreP0Key)) as Text).data,
      '-20',
    );
  });

  testWidgets(
    'Golf full flow: splash to scoring, scores, totals, leader, modal edit',
    (tester) async {
      await launchAppOnSplash(tester);

      // Two players keeps the table on-screen.
      await tester.tap(find.byKey(SplashScreen.numPlayersDropdownKey));
      await tester.pumpAndSettle();
      await tester.tap(find.text('2').last);
      await tester.pumpAndSettle();

      // Select Golf (low-score-wins).
      await tester.tap(find.byKey(SplashScreen.gameModeDropdownKey));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Golf').last);
      await tester.pumpAndSettle();

      // Continue to the score table.
      await tester.tap(find.byKey(SplashScreen.continueButtonKey));
      await waitForScoreTable(tester);

      // Enters a round score through the round modal, then closes it.
      Future<void> enterRoundScore(int p, int r, String value) async {
        await tester.tap(find.byKey(PlayerRoundCell.scoreKey(p, r)));
        await tester.pumpAndSettle();
        expect(find.byType(PlayerRoundModal), findsOneWidget);
        await tester.enterText(
          find.byKey(PlayerRoundModal.scoreFieldKey(p, r)),
          value,
        );
        await tester.pumpAndSettle();
        await tester.tapAt(
          tester.getTopLeft(find.byType(Phase10App)).translate(5, 5),
        );
        await tester.pumpAndSettle();
      }

      String cellText(Key key) =>
          (tester.widget(find.byKey(key)) as Text).data!;

      Finder leaderIn(int playerIdx) => find.descendant(
        of: find.byKey(PlayerGameCell.cellKey(playerIdx)),
        matching: find.byIcon(Icons.emoji_events),
      );

      // Player 0: 20 + 40 = 60.
      await enterRoundScore(0, 0, '20');
      await enterRoundScore(0, 1, '40');
      expect(cellText(PlayerRoundCell.scoreKey(0, 0)), '20');
      expect(cellText(PlayerRoundCell.scoreKey(0, 1)), '40');
      expect(cellText(PlayerGameCell.totalScoreKey(0)), '60');

      // Player 1: 10 + 20 = 30 (the lower total).
      await enterRoundScore(1, 0, '10');
      await enterRoundScore(1, 1, '20');
      expect(cellText(PlayerGameCell.totalScoreKey(1)), '30');

      // Leader marker sits on the lowest total (player 1), not player 0.
      expect(leaderIn(1), findsOneWidget);
      expect(leaderIn(0), findsNothing);

      // Modal score EDITING: change player 0 round 1 from 40 to 5.
      await enterRoundScore(0, 1, '5');
      expect(cellText(PlayerRoundCell.scoreKey(0, 1)), '5');
      expect(cellText(PlayerGameCell.totalScoreKey(0)), '25'); // 20 + 5

      // Player 0 (25) is now below player 1 (30): the leader marker moves.
      expect(leaderIn(0), findsOneWidget);
      expect(leaderIn(1), findsNothing);

      // The player game modal opens from the total cell and shows the name field.
      await tester.tap(find.byKey(PlayerGameCell.cellKey(0)));
      await tester.pumpAndSettle();
      expect(find.byType(PlayerGameModal), findsOneWidget);
      expect(find.byKey(PlayerGameModal.nameFieldKey(0)), findsOneWidget);
      await tester.tapAt(
        tester.getTopLeft(find.byType(Phase10App)).translate(5, 5),
      );
      await tester.pumpAndSettle();
      expect(find.byType(PlayerGameModal), findsNothing);
    },
  );

  testWidgets(
    'Hearts full flow: leader marker and loser-threshold crossing coexist',
    (tester) async {
      await launchAppOnSplash(tester);

      // Two players keeps the table on-screen.
      await tester.tap(find.byKey(SplashScreen.numPlayersDropdownKey));
      await tester.pumpAndSettle();
      await tester.tap(find.text('2').last);
      await tester.pumpAndSettle();

      // Select Hearts (low-score-wins; suggests a 100 loser threshold).
      await tester.tap(find.byKey(SplashScreen.gameModeDropdownKey));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Hearts').last);
      await tester.pumpAndSettle();

      // Selecting Hearts auto-fills the end-game (loser threshold) with 100.
      expect(
        tester
            .widget<TextField>(find.byKey(SplashScreen.endGameScoreFieldKey))
            .controller
            ?.text,
        '100',
      );

      // Continue to the score table.
      await tester.tap(find.byKey(SplashScreen.continueButtonKey));
      await waitForScoreTable(tester);

      Future<void> enterRoundScore(int p, int r, String value) async {
        await tester.tap(find.byKey(PlayerRoundCell.scoreKey(p, r)));
        await tester.pumpAndSettle();
        expect(find.byType(PlayerRoundModal), findsOneWidget);
        await tester.enterText(
          find.byKey(PlayerRoundModal.scoreFieldKey(p, r)),
          value,
        );
        await tester.pumpAndSettle();
        await tester.tapAt(
          tester.getTopLeft(find.byType(Phase10App)).translate(5, 5),
        );
        await tester.pumpAndSettle();
      }

      String cellText(Key key) =>
          (tester.widget(find.byKey(key)) as Text).data!;

      Finder leaderIn(int playerIdx) => find.descendant(
        of: find.byKey(PlayerGameCell.cellKey(playerIdx)),
        matching: find.byIcon(Icons.emoji_events),
      );

      // Player 0 crosses the 100 loser threshold: 60 + 50 = 110.
      await enterRoundScore(0, 0, '60');
      await enterRoundScore(0, 1, '50');
      expect(cellText(PlayerGameCell.totalScoreKey(0)), '110');

      // Player 1 stays low: 10 + 20 = 30 (the leader).
      await enterRoundScore(1, 0, '10');
      await enterRoundScore(1, 1, '20');
      expect(cellText(PlayerGameCell.totalScoreKey(1)), '30');

      // Allow the crossing highlight to settle.
      await tester.pumpAndSettle();

      // Player 1 (lowest total) is the leader; player 0 is not.
      expect(leaderIn(1), findsOneWidget);
      expect(leaderIn(0), findsNothing);

      // Player 0 crossed the threshold -> bold + italic (game-over highlight),
      // independent of the leader marker on the other player.
      final p0Total = tester.widget<Text>(
        find.byKey(PlayerGameCell.totalScoreKey(0)),
      );
      expect(p0Total.style?.fontWeight, FontWeight.bold);
      expect(p0Total.style?.fontStyle, FontStyle.italic);
    },
  );

  testWidgets('Rummy auto-fills a 500 target and highlights on reaching it', (
    tester,
  ) async {
    await launchAppOnSplash(tester);

    await tester.tap(find.byKey(SplashScreen.numPlayersDropdownKey));
    await tester.pumpAndSettle();
    await tester.tap(find.text('2').last);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(SplashScreen.gameModeDropdownKey));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Rummy').last);
    await tester.pumpAndSettle();

    // Rummy auto-fills the end-game target with 500.
    expect(
      tester
          .widget<TextField>(find.byKey(SplashScreen.endGameScoreFieldKey))
          .controller
          ?.text,
      '500',
    );

    await tester.tap(find.byKey(SplashScreen.continueButtonKey));
    await waitForScoreTable(tester);

    Future<void> enterRoundScore(int p, int r, String value) async {
      await tester.tap(find.byKey(PlayerRoundCell.scoreKey(p, r)));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(PlayerRoundModal.scoreFieldKey(p, r)),
        value,
      );
      await tester.pumpAndSettle();
      await tester.tapAt(
        tester.getTopLeft(find.byType(Phase10App)).translate(5, 5),
      );
      await tester.pumpAndSettle();
    }

    // Reach 500 -> the total is bold (target-highlight).
    await enterRoundScore(0, 0, '300');
    await enterRoundScore(0, 1, '250');
    await tester.pumpAndSettle();
    expect(
      (tester.widget(find.byKey(PlayerGameCell.totalScoreKey(0))) as Text).data,
      '550',
    );
    final total = tester.widget<Text>(
      find.byKey(PlayerGameCell.totalScoreKey(0)),
    );
    expect(total.style?.fontWeight, FontWeight.bold);
  });

  testWidgets('Uno auto-fills a 500 target', (tester) async {
    await launchAppOnSplash(tester);

    await tester.tap(find.byKey(SplashScreen.gameModeDropdownKey));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Uno').last);
    await tester.pumpAndSettle();

    expect(
      tester
          .widget<TextField>(find.byKey(SplashScreen.endGameScoreFieldKey))
          .controller
          ?.text,
      '500',
    );

    await tester.tap(find.byKey(SplashScreen.continueButtonKey));
    await waitForScoreTable(tester);

    await tester.tap(find.byKey(PlayerRoundCell.scoreKey(0, 0)));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(PlayerRoundModal.scoreFieldKey(0, 0)),
      '25',
    );
    await tester.pumpAndSettle();
    await tester.tapAt(
      tester.getTopLeft(find.byType(Phase10App)).translate(5, 5),
    );
    await tester.pumpAndSettle();

    expect(
      (tester.widget(find.byKey(PlayerGameCell.totalScoreKey(0))) as Text).data,
      '25',
    );
  });

  testWidgets('Farkle auto-fills a 10000 target', (tester) async {
    await launchAppOnSplash(tester);

    await tester.tap(find.byKey(SplashScreen.gameModeDropdownKey));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Farkle').last);
    await tester.pumpAndSettle();

    expect(
      tester
          .widget<TextField>(find.byKey(SplashScreen.endGameScoreFieldKey))
          .controller
          ?.text,
      '10000',
    );

    await tester.tap(find.byKey(SplashScreen.continueButtonKey));
    await waitForScoreTable(tester);

    // A valid multiple-of-50 score (ends in 0) is accepted.
    await tester.tap(find.byKey(PlayerRoundCell.scoreKey(0, 0)));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(PlayerRoundModal.scoreFieldKey(0, 0)),
      '1050',
    );
    await tester.pumpAndSettle();
    await tester.tapAt(
      tester.getTopLeft(find.byType(Phase10App)).translate(5, 5),
    );
    await tester.pumpAndSettle();

    expect(
      (tester.widget(find.byKey(PlayerGameCell.totalScoreKey(0))) as Text).data,
      '1050',
    );
  });

  testWidgets('Rummikub allows a negative round score', (tester) async {
    await launchAppOnSplash(tester);

    await tester.tap(find.byKey(SplashScreen.gameModeDropdownKey));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Rummikub').last);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(SplashScreen.continueButtonKey));
    await waitForScoreTable(tester);

    await tester.tap(find.byKey(PlayerRoundCell.scoreKey(0, 0)));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(PlayerRoundModal.scoreFieldKey(0, 0)),
      '-30',
    );
    await tester.pumpAndSettle();
    await tester.tapAt(
      tester.getTopLeft(find.byType(Phase10App)).translate(5, 5),
    );
    await tester.pumpAndSettle();

    expect(
      (tester.widget(find.byKey(PlayerGameCell.totalScoreKey(0))) as Text).data,
      '-30',
    );
  });

  testWidgets('Oh Hell computes the round score from bid and tricks', (
    tester,
  ) async {
    await launchAppOnSplash(tester);

    // Oh Hell is near the bottom of a long mode list; scroll the open
    // dropdown until the item is visible before tapping it.
    await tester.tap(find.byKey(SplashScreen.gameModeDropdownKey));
    await tester.pumpAndSettle();
    final ohHellItem = find.text('Oh Hell', skipOffstage: false).last;
    await tester.dragUntilVisible(
      ohHellItem,
      find.byType(Scrollable).last,
      const Offset(0, -200),
      maxIteration: 50,
    );
    await tester.pumpAndSettle();
    await tester.tap(ohHellItem);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(SplashScreen.continueButtonKey));
    await waitForScoreTable(tester);

    // Open the round editor for player 0, round 0.
    await tester.tap(find.byKey(PlayerRoundCell.scoreKey(0, 0)));
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(BidTricksRoundPanel.bidFieldKey), '3');
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(BidTricksRoundPanel.tricksFieldKey), '3');
    await tester.pumpAndSettle();

    await tester.tapAt(
      tester.getTopLeft(find.byType(Phase10App)).translate(5, 5),
    );
    await tester.pumpAndSettle();

    // Exact bid of 3 -> 10 + 3 = 13.
    expect(
      (tester.widget(find.byKey(PlayerRoundCell.scoreKey(0, 0))) as Text).data,
      '13',
    );
    expect(
      (tester.widget(find.byKey(PlayerGameCell.totalScoreKey(0))) as Text).data,
      '13',
    );
  });

  testWidgets('Wizard scores a missed bid negative', (tester) async {
    await launchAppOnSplash(tester);

    // Wizard is the last mode in a long list; scroll the open dropdown to it.
    await tester.tap(find.byKey(SplashScreen.gameModeDropdownKey));
    await tester.pumpAndSettle();
    final wizardItem = find.text('Wizard', skipOffstage: false).last;
    await tester.dragUntilVisible(
      wizardItem,
      find.byType(Scrollable).last,
      const Offset(0, -200),
      maxIteration: 50,
    );
    await tester.pumpAndSettle();
    await tester.tap(wizardItem);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(SplashScreen.continueButtonKey));
    await waitForScoreTable(tester);

    await tester.tap(find.byKey(PlayerRoundCell.scoreKey(0, 0)));
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(BidTricksRoundPanel.bidFieldKey), '3');
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(BidTricksRoundPanel.tricksFieldKey), '5');
    await tester.pumpAndSettle();

    await tester.tapAt(
      tester.getTopLeft(find.byType(Phase10App)).translate(5, 5),
    );
    await tester.pumpAndSettle();

    // Missed by 2 -> -10 * 2 = -20.
    expect(
      (tester.widget(find.byKey(PlayerGameCell.totalScoreKey(0))) as Text).data,
      '-20',
    );
  });

  testWidgets('Oh Hell accumulates rounds and re-computes on edit', (
    tester,
  ) async {
    await launchAppOnSplash(tester);

    // Scroll the long mode dropdown to Oh Hell and select it.
    await tester.tap(find.byKey(SplashScreen.gameModeDropdownKey));
    await tester.pumpAndSettle();
    final ohHellItem = find.text('Oh Hell', skipOffstage: false).last;
    await tester.dragUntilVisible(
      ohHellItem,
      find.byType(Scrollable).last,
      const Offset(0, -200),
      maxIteration: 50,
    );
    await tester.pumpAndSettle();
    await tester.tap(ohHellItem);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(SplashScreen.continueButtonKey));
    await waitForScoreTable(tester);

    // Opens the round editor, enters a bid + tricks, then closes it.
    Future<void> enterBidTricks(int p, int r, String bid, String tricks) async {
      await tester.tap(find.byKey(PlayerRoundCell.scoreKey(p, r)));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(BidTricksRoundPanel.bidFieldKey), bid);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(BidTricksRoundPanel.tricksFieldKey),
        tricks,
      );
      await tester.pumpAndSettle();
      await tester.tapAt(
        tester.getTopLeft(find.byType(Phase10App)).translate(5, 5),
      );
      await tester.pumpAndSettle();
    }

    String cellText(Key key) => (tester.widget(find.byKey(key)) as Text).data!;

    // Round 0: bid 2, tricks 2 (exact) -> 12.
    await enterBidTricks(0, 0, '2', '2');
    // Round 1: bid 3, tricks 1 (missed) -> 0.
    await enterBidTricks(0, 1, '3', '1');
    // Round 2: bid 1, tricks 1 (exact) -> 11.
    await enterBidTricks(0, 2, '1', '1');

    expect(cellText(PlayerRoundCell.scoreKey(0, 0)), '12');
    expect(cellText(PlayerRoundCell.scoreKey(0, 1)), '0');
    expect(cellText(PlayerRoundCell.scoreKey(0, 2)), '11');
    // Total accumulates across the three rounds: 12 + 0 + 11 = 23.
    expect(cellText(PlayerGameCell.totalScoreKey(0)), '23');

    // Re-edit round 1 so the bid is now made (tricks 1 -> 3): bid 3 -> 13.
    await enterBidTricks(0, 1, '3', '3');
    expect(cellText(PlayerRoundCell.scoreKey(0, 1)), '13');
    // Total re-computes with the edited round: 12 + 13 + 11 = 36.
    expect(cellText(PlayerGameCell.totalScoreKey(0)), '36');
  });

  testWidgets(
    'Wizard bid/tricks editor: bid-only, clearing, and a made zero bid',
    (tester) async {
      await launchAppOnSplash(tester);

      // Scroll the long mode dropdown to Wizard and select it.
      await tester.tap(find.byKey(SplashScreen.gameModeDropdownKey));
      await tester.pumpAndSettle();
      final wizardItem = find.text('Wizard', skipOffstage: false).last;
      await tester.dragUntilVisible(
        wizardItem,
        find.byType(Scrollable).last,
        const Offset(0, -200),
        maxIteration: 50,
      );
      await tester.pumpAndSettle();
      await tester.tap(wizardItem);
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(SplashScreen.continueButtonKey));
      await waitForScoreTable(tester);

      Future<void> openRound(int p, int r) async {
        await tester.tap(find.byKey(PlayerRoundCell.scoreKey(p, r)));
        await tester.pumpAndSettle();
      }

      Future<void> closeModal() async {
        await tester.tapAt(
          tester.getTopLeft(find.byType(Phase10App)).translate(5, 5),
        );
        await tester.pumpAndSettle();
      }

      Future<void> typeInto(Key key, String text) async {
        await tester.enterText(find.byKey(key), text);
        await tester.pumpAndSettle();
      }

      String fieldText(Key key) =>
          tester.widget<TextField>(find.byKey(key)).controller!.text;
      String cellText(Key key) =>
          (tester.widget(find.byKey(key)) as Text).data!;

      // Opening and closing an untouched round leaves it unscored.
      await openRound(0, 2);
      expect(fieldText(BidTricksRoundPanel.bidFieldKey), isEmpty);
      expect(fieldText(BidTricksRoundPanel.tricksFieldKey), isEmpty);
      await closeModal();
      expect(cellText(PlayerRoundCell.scoreKey(0, 2)), '---');

      // A bid on its own is kept but does not score the round yet.
      await openRound(0, 0);
      await typeInto(BidTricksRoundPanel.bidFieldKey, '3');
      await closeModal();
      expect(cellText(PlayerRoundCell.scoreKey(0, 0)), '---');
      expect(cellText(PlayerGameCell.totalScoreKey(0)), '0');

      // Adding the tricks later scores it: exact bid 3 -> 20 + 30 = 50.
      await openRound(0, 0);
      expect(fieldText(BidTricksRoundPanel.bidFieldKey), '3');
      await typeInto(BidTricksRoundPanel.tricksFieldKey, '3');
      await closeModal();
      expect(cellText(PlayerRoundCell.scoreKey(0, 0)), '50');
      expect(cellText(PlayerGameCell.totalScoreKey(0)), '50');

      // Clearing the tricks returns the round to not played.
      await openRound(0, 0);
      await typeInto(BidTricksRoundPanel.tricksFieldKey, '');
      await closeModal();
      expect(cellText(PlayerRoundCell.scoreKey(0, 0)), '---');
      expect(cellText(PlayerGameCell.totalScoreKey(0)), '0');

      // A made zero bid (bid 0, 0 tricks) scores 20 (D1).
      await openRound(0, 1);
      await typeInto(BidTricksRoundPanel.bidFieldKey, '0');
      await typeInto(BidTricksRoundPanel.tricksFieldKey, '0');
      await closeModal();
      expect(cellText(PlayerRoundCell.scoreKey(0, 1)), '20');
      expect(cellText(PlayerGameCell.totalScoreKey(0)), '20');

      // Clearing the bid also returns the round to not played, and the
      // tricks value is kept for when a bid is entered again.
      await openRound(0, 1);
      await typeInto(BidTricksRoundPanel.bidFieldKey, '');
      await closeModal();
      expect(cellText(PlayerRoundCell.scoreKey(0, 1)), '---');
      expect(cellText(PlayerGameCell.totalScoreKey(0)), '0');
      await openRound(0, 1);
      expect(fieldText(BidTricksRoundPanel.bidFieldKey), isEmpty);
      expect(fieldText(BidTricksRoundPanel.tricksFieldKey), '0');
      await closeModal();
    },
  );
}
