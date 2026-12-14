import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fs_score_card/l10n/app_localizations.dart';
import 'package:fs_score_card/model/game.dart';
import 'package:fs_score_card/presentation/splash_screen.dart';
import 'package:fs_score_card/provider/prefs_provider.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  Future<void> pumpSplash(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1400, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
        child: const MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: [Locale('en')],
          home: Scaffold(body: SplashScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('game-mode dropdown offers every GameMode', (tester) async {
    await pumpSplash(tester);

    final dropdown = tester.widget<DropdownButton<GameMode>>(
      find.byKey(SplashScreen.gameModeDropdownKey),
    );
    expect(dropdown.items!.map((item) => item.value), GameMode.values);

    await tester.tap(find.byKey(SplashScreen.gameModeDropdownKey));
    await tester.pumpAndSettle();

    final l10n = lookupAppLocalizations(const Locale('en'));
    for (final label in [
      l10n.gameModeStandard,
      l10n.gameModePhase10,
      l10n.gameModeFrenchDriving,
      l10n.gameModeSkyjo,
      l10n.gameModeGolf,
      l10n.gameModeHearts,
      l10n.gameModeRummy,
      l10n.gameModeUno,
      l10n.gameModeFarkle,
      l10n.gameModeRummikub,
      l10n.gameModeOhHell,
      l10n.gameModeWizard,
    ]) {
      expect(find.text(label), findsWidgets, reason: label);
    }
  });

  testWidgets('selecting Golf offers 9/18 rounds and defaults to 18', (
    tester,
  ) async {
    await pumpSplash(tester);

    // Select Golf.
    await tester.tap(find.byKey(SplashScreen.gameModeDropdownKey));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Golf').last);
    await tester.pumpAndSettle();

    // The rounds dropdown snaps to Golf's default of 18.
    final roundsDropdown = tester.widget<DropdownButton<int>>(
      find.byKey(SplashScreen.maxRoundsDropdownKey),
    );
    expect(roundsDropdown.value, 18);

    // Opening it offers only 9 and 18 — not the standard 14.
    await tester.tap(find.byKey(SplashScreen.maxRoundsDropdownKey));
    await tester.pumpAndSettle();
    expect(find.text('9'), findsWidgets);
    expect(find.text('18'), findsWidgets);
    expect(find.text('14'), findsNothing);
  });

  group('switching modes on the splash screen', () {
    Future<void> selectMode(WidgetTester tester, String label) async {
      await tester.tap(find.byKey(SplashScreen.gameModeDropdownKey));
      await tester.pumpAndSettle();
      await tester.tap(find.text(label).last);
      await tester.pumpAndSettle();
    }

    bool endScoreEnabled(WidgetTester tester) => tester
        .widget<Checkbox>(find.byKey(SplashScreen.endGameScoreCheckboxKey))
        .value!;

    String endScoreText(WidgetTester tester) => tester
        .widget<TextField>(find.byKey(SplashScreen.endGameScoreFieldKey))
        .controller!
        .text;

    int rounds(WidgetTester tester) => tester
        .widget<DropdownButton<int>>(
          find.byKey(SplashScreen.maxRoundsDropdownKey),
        )
        .value!;

    testWidgets('Hearts to Golf clears the loser threshold', (tester) async {
      await pumpSplash(tester);

      await selectMode(tester, 'Hearts');
      expect(endScoreEnabled(tester), isTrue);
      expect(endScoreText(tester), '100');

      await selectMode(tester, 'Golf');
      expect(endScoreEnabled(tester), isFalse);
      expect(endScoreText(tester), isEmpty);
    });

    testWidgets('leaving Golf restores the full round choices', (tester) async {
      await pumpSplash(tester);

      await selectMode(tester, 'Golf');
      expect(rounds(tester), 18);

      await selectMode(tester, 'Standard');
      // 18 is still a valid Standard round count, so it is kept.
      expect(rounds(tester), 18);
      await tester.tap(find.byKey(SplashScreen.maxRoundsDropdownKey));
      await tester.pumpAndSettle();
      expect(find.text('14'), findsWidgets);
    });

    testWidgets('Golf to Uno turns on the suggested 500 target', (
      tester,
    ) async {
      await pumpSplash(tester);

      await selectMode(tester, 'Golf');
      expect(endScoreEnabled(tester), isFalse);

      await selectMode(tester, 'Uno');
      expect(endScoreEnabled(tester), isTrue);
      expect(endScoreText(tester), '500');
      expect(rounds(tester), 18);
    });
  });
}
