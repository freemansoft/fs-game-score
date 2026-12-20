import 'dart:ui' as ui;

import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fs_score_card/app.dart';
import 'package:fs_score_card/data/game_repository.dart';
import 'package:fs_score_card/model/bid_tricks_round_attributes.dart';
import 'package:fs_score_card/model/french_driving_round_attributes.dart';
import 'package:fs_score_card/model/game.dart';
import 'package:fs_score_card/presentation/live_share_control.dart';
import 'package:fs_score_card/presentation/player_game/player_game_cell.dart';
import 'package:fs_score_card/presentation/player_game/player_game_modal.dart';
import 'package:fs_score_card/presentation/player_round/bid_tricks_round_panel.dart';
import 'package:fs_score_card/presentation/player_round/french_driving_round_panel.dart';
import 'package:fs_score_card/presentation/player_round/player_round_cell.dart';
import 'package:fs_score_card/presentation/player_round/player_round_modal.dart';
import 'package:fs_score_card/presentation/splash_screen.dart';
import 'package:fs_score_card/provider/game_sync_host_provider.dart';
import 'package:fs_score_card/provider/players_provider.dart';
import 'package:fs_score_card/provider/prefs_provider.dart';
import 'package:fs_score_card/sync/game_sync_lan.dart';
import 'package:fs_score_card/sync/game_sync_platform.dart';
import 'package:fs_score_card/sync/game_sync_protocol.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_test_helpers.dart';

/// Generates App Store screenshots at exact store pixel sizes.
///
/// Run through `app_store/generate-screenshots.sh`, which drives this target
/// with `flutter drive` on an iPhone 6.5" simulator, an iPad 13" simulator,
/// and macOS, and writes the PNGs to `app_store/<platform>/generated/`.
///
/// The app is rendered inside a [RepaintBoundary] and captured with
/// [RenderRepaintBoundary.toImage], not `takeScreenshot` (unsupported on
/// macOS). The test view is resized to the store size, so landscape shots
/// need no simulator rotation and the image is exactly that many pixels.
/// Each shot is added to `binding.reportData['screenshots']`, the format the
/// extended `integrationDriver` hands to its `onScreenshot` callback.
///
/// Screens, numbered in suggested App Store order:
///   01-start                  splash with Wizard selected
///   02-game-modes             splash with the game mode list open
///   03-scores                 general scoring table
///   04-wizard-editor          Wizard bid/tricks round editor
///   05-wizard-scores          Wizard score table
///   06-phase10-editor         Phase 10 round editor (score + phase)
///   07-french-driving-editor  French Driving round editor
///   08-player-editor          Phase 10 player name / phases editor
///   09-live-share-host        Live share host dialog (iOS / Android only)
///
/// Pass `--dart-define=SCREENSHOT_TARGET=mac` to render the 1280×800 Mac
/// size; any other value (the default `ios`) uses the simulator's own screen.
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  const target = String.fromEnvironment(
    'SCREENSHOT_TARGET',
    defaultValue: 'ios',
  );
  const layouts = target == 'mac'
      ? [_Layout.mac]
      : [_Layout.portrait, _Layout.landscape];

  setUp(() async {
    // No "DEBUG" ribbon: simulators and desktop drive only run debug builds.
    WidgetsApp.debugAllowBannerOverride = false;
    await clearPersistedGameState();
  });

  tearDown(() async {
    WidgetsApp.debugAllowBannerOverride = true;
    await clearPersistedGameState();
  });

  for (final layout in layouts) {
    testWidgets('general scoring screenshots (${layout.name})', (tester) async {
      final shots = _Screenshots(binding, tester, layout);
      await shots.mountApp(
        configuration: GameConfiguration(numPlayers: 4, maxRounds: 10),
      );
      await shots.startGame();

      final players = shots.playersNotifier;
      for (var p = 0; p < _generalScores.length; p++) {
        for (var r = 0; r < _generalScores[p].length; r++) {
          players.updateScore(p, r, _generalScores[p][r]);
        }
      }
      await shots.capture('03-scores');
    });

    testWidgets('wizard screenshots (${layout.name})', (tester) async {
      final shots = _Screenshots(binding, tester, layout);
      await shots.mountApp(
        configuration: GameConfiguration(
          numPlayers: 4,
          maxRounds: 10,
          gameMode: GameMode.wizard,
        ),
      );
      await shots.capture('01-start');

      await tester.tap(find.byKey(SplashScreen.gameModeDropdownKey));
      await tester.pumpAndSettle();
      // The menu opens scrolled to the selected mode (Wizard, last). Scroll
      // it to the top so a list too tall for the screen starts at Standard.
      await tester.drag(find.byType(Scrollable).last, const Offset(0, 3000));
      await tester.pumpAndSettle();
      await shots.capture('02-game-modes');
      await shots.dismissTopRoute(find.text('Wizard').last);

      await shots.startGame();
      final players = shots.playersNotifier;
      for (var p = 0; p < _wizardRounds.length; p++) {
        for (var r = 0; r < _wizardRounds[p].length; r++) {
          final (bid, tricks) = _wizardRounds[p][r];
          players.updateBidTricksAttributes(
            p,
            r,
            BidTricksRoundAttributes(bid: bid, tricksTaken: tricks),
          );
        }
      }
      await shots.capture('05-wizard-scores');

      // Open round 3's bid/tricks editor for the first player: a played
      // round that is on screen even in iPhone portrait, so the table does
      // not scroll away from round 1.
      await tester.tap(find.byKey(PlayerRoundCell.scoreKey(0, 2)));
      await tester.pumpAndSettle();
      expect(find.byKey(BidTricksRoundPanel.bidFieldKey), findsOneWidget);
      await shots.capture('04-wizard-editor');
      await shots.dismissTopRoute(find.byKey(PlayerRoundModal.modalKey(0, 2)));

      // Live share hosting exists only on iOS and Android.
      if (canHostLiveSync) {
        final liveShare = find.byKey(LiveShareControl.liveShareButtonKey);
        await pumpUntilFound(tester, liveShare);
        await tester.tap(liveShare);
        await tester.pumpAndSettle();
        await pumpUntilFound(tester, find.byKey(_liveHostDialogKey));
        await shots.capture('09-live-share-host');
      }
    });

    testWidgets('phase 10 screenshots (${layout.name})', (tester) async {
      final shots = _Screenshots(binding, tester, layout);
      await shots.mountApp(
        configuration: GameConfiguration(
          numPlayers: 4,
          maxRounds: 10,
          gameMode: GameMode.phase10,
        ),
      );
      await shots.startGame();

      final players = shots.playersNotifier;
      for (var p = 0; p < _phase10Rounds.length; p++) {
        for (var r = 0; r < _phase10Rounds[p].length; r++) {
          final (score, phase) = _phase10Rounds[p][r];
          players
            ..updateScore(p, r, score)
            ..updatePhase(p, r, phase);
        }
      }
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(PlayerRoundCell.scoreKey(1, 2)));
      await tester.pumpAndSettle();
      expect(find.byKey(PlayerRoundModal.scoreFieldKey(1, 2)), findsOneWidget);
      await shots.capture('06-phase10-editor');
      await shots.dismissTopRoute(find.byKey(PlayerRoundModal.modalKey(1, 2)));

      await tester.tap(find.byKey(PlayerGameCell.cellKey(0)));
      await tester.pumpAndSettle();
      expect(find.byKey(PlayerGameModal.nameFieldKey(0)), findsOneWidget);
      await shots.capture('08-player-editor');
    });

    testWidgets('french driving screenshots (${layout.name})', (tester) async {
      final shots = _Screenshots(binding, tester, layout);
      await shots.mountApp(
        configuration: GameConfiguration(
          numPlayers: 4,
          maxRounds: 10,
          gameMode: GameMode.frenchDriving,
          endGameScore: 5000,
        ),
      );
      await shots.startGame();

      final players = shots.playersNotifier;
      for (var p = 0; p < _frenchDrivingRounds.length; p++) {
        for (var r = 0; r < _frenchDrivingRounds[p].length; r++) {
          players.updateFrenchDrivingAttributes(
            p,
            r,
            _frenchDrivingRounds[p][r],
          );
        }
      }
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(PlayerRoundCell.scoreKey(0, 0)));
      await tester.pumpAndSettle();
      expect(find.byKey(FrenchDrivingRoundPanel.milesFieldKey), findsOneWidget);
      await shots.capture('07-french-driving-editor');
    });
  }
}

const ValueKey<String> _liveHostDialogKey = ValueKey('live_host_dialog');

const _playerNames = ['Ava', 'Ben', 'Chloe', 'Diego'];

/// General-scoring round scores (player × round), 6 of 10 rounds played.
const _generalScores = [
  [12, 8, 15, 4, 20, 11],
  [9, 14, 6, 18, 7, 13],
  [15, 10, 12, 9, 16, 5],
  [6, 17, 9, 13, 10, 19],
];

/// Wizard (bid, tricks taken) per player × round, 5 of 10 rounds played.
const _wizardRounds = [
  [(0, 0), (1, 1), (2, 2), (1, 2), (3, 3)],
  [(1, 1), (0, 1), (1, 1), (2, 2), (1, 1)],
  [(0, 0), (1, 0), (2, 2), (0, 0), (2, 2)],
  [(1, 1), (1, 1), (0, 1), (1, 1), (1, 0)],
];

/// Phase 10 (score, phase completed or null) per player × round, 5 played.
/// Each player completes phases in order; null is a round they missed.
const List<List<(int, int?)>> _phase10Rounds = [
  [(0, 1), (15, 2), (30, null), (0, 3), (5, 4)],
  [(10, 1), (0, 2), (0, 3), (20, null), (0, 4)],
  [(35, null), (5, 1), (10, 2), (25, null), (45, null)],
  [(5, 1), (25, null), (0, 2), (15, 3), (20, null)],
];

/// French Driving round attributes per player × round, 3 rounds played.
final List<List<FrenchDrivingRoundAttributes>> _frenchDrivingRounds = [
  [
    FrenchDrivingRoundAttributes(
      miles: 1000,
      safetyCards: [true, false, false, true],
      coupFourre: [true, false, false, false],
      safeTrip: true,
    ),
    FrenchDrivingRoundAttributes(miles: 650),
    FrenchDrivingRoundAttributes(
      miles: 800,
      safetyCards: [false, true, false, false],
    ),
  ],
  [
    FrenchDrivingRoundAttributes(miles: 725),
    FrenchDrivingRoundAttributes(
      miles: 1000,
      safetyCards: [false, false, true, false],
      delayedAction: true,
    ),
    FrenchDrivingRoundAttributes(miles: 575),
  ],
  [
    FrenchDrivingRoundAttributes(
      miles: 450,
      safetyCards: [true, true, false, false],
      coupFourre: [false, true, false, false],
    ),
    FrenchDrivingRoundAttributes(miles: 800),
    FrenchDrivingRoundAttributes(
      miles: 1000,
      shutOut: true,
      safetyCards: [false, false, false, true],
    ),
  ],
  [
    FrenchDrivingRoundAttributes(miles: 600),
    FrenchDrivingRoundAttributes(
      miles: 550,
      safetyCards: [false, false, false, true],
    ),
    FrenchDrivingRoundAttributes(miles: 900),
  ],
];

/// Orientation / platform the app is rendered at.
enum _Layout { portrait, landscape, mac }

/// Live share host backend that reports a LAN session without opening a
/// server or advertising over mDNS, so the host dialog can be captured.
class _ScreenshotHostBackend implements GameSyncHostBackend {
  const new();

  static const _hostIp = '192.168.1.24';

  @override
  Future<GameSyncHostSession> start({
    required GameSyncSnapshot initialSnapshot,
    required String pin,
    required String requiredAppVersion,
  }) async => GameSyncHostSession(
    wsUrl: 'ws://$_hostIp:$gameSyncDefaultPort',
    hostIp: _hostIp,
    port: gameSyncDefaultPort,
    pin: pin,
    gameId: initialSnapshot.gameId,
    serviceName: 'fs-score-card',
  );

  @override
  void broadcast(GameSyncSnapshot snapshot) {}

  @override
  Future<void> stop() async {}
}

class _Screenshots {
  new(this.binding, this.tester, this.layout);

  final IntegrationTestWidgetsFlutterBinding binding;
  final WidgetTester tester;
  final _Layout layout;
  final GlobalKey _boundaryKey = GlobalKey();
  late ProviderContainer _container;

  PlayersNotifier get playersNotifier =>
      _container.read(playersNotifierProvider.notifier);

  /// Sizes the view, seeds [configuration] as the last game played (so splash
  /// shows it), and mounts the app on the splash screen.
  Future<void> mountApp({required GameConfiguration configuration}) async {
    _applyLayout();

    final prefs = await SharedPreferences.getInstance();
    // Only `game_state` is saved, so the router still starts on splash.
    await GameRepository(prefs).saveGame(Game(configuration: configuration));

    _container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        gameSyncHostBackendProvider.overrideWithValue(
          const _ScreenshotHostBackend(),
        ),
      ],
    );
    addTearDown(_container.dispose);

    await tester.pumpWidget(
      RepaintBoundary(
        key: _boundaryKey,
        child: UncontrolledProviderScope(
          container: _container,
          child: const Phase10App(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await pumpUntilFound(tester, find.byKey(SplashScreen.continueButtonKey));
    await waitForSplashReady(tester);
  }

  /// Taps Start new game and names the players.
  Future<void> startGame() async {
    await tester.tap(find.byKey(SplashScreen.continueButtonKey));
    await waitForScoreTable(tester);
    for (final (i, name) in _playerNames.indexed) {
      playersNotifier.updatePlayerName(i, name);
    }
    await tester.pumpAndSettle();
  }

  /// Pops the route (dialog or menu) that [inRoute] is shown in.
  Future<void> dismissTopRoute(Finder inRoute) async {
    Navigator.of(tester.element(inRoute)).pop();
    await tester.pumpAndSettle();
  }

  void _applyLayout() {
    final view = tester.view;
    final dispatcher = tester.platformDispatcher
      ..platformBrightnessTestValue = ui.Brightness.light
      ..localesTestValue = const [Locale('en', 'US')]
      ..textScaleFactorTestValue = 1;
    addTearDown(dispatcher.clearAllTestValues);
    addTearDown(view.reset);

    // The on-screen keyboard is native and never captured; keep it from
    // squeezing the layout while a text field has focus.
    view.viewInsets = FakeViewPadding.zero;

    if (layout == _Layout.mac) {
      // 1280×800 at 1×: the Mac App Store size this project uploads.
      view
        ..devicePixelRatio = 1
        ..physicalSize = const Size(1280, 800)
        ..padding = FakeViewPadding.zero
        ..viewPadding = FakeViewPadding.zero;
      return;
    }

    // iOS: start from the simulator's real portrait screen and safe area.
    final dpr = view.devicePixelRatio;
    final size = view.physicalSize;
    final portrait = Size(size.shortestSide, size.longestSide);
    final top = view.viewPadding.top;
    final bottom = view.viewPadding.bottom;

    if (layout == _Layout.portrait) {
      final padding = FakeViewPadding(top: top, bottom: bottom);
      view
        ..physicalSize = portrait
        ..padding = padding
        ..viewPadding = padding;
      return;
    }

    // Landscape. Notched iPhones move the top inset to both sides and keep a
    // 21 pt home-indicator inset; iPads keep their status bar and indicator.
    final isPhone = portrait.width / dpr < 600;
    final padding = isPhone
        ? FakeViewPadding(left: top, right: top, bottom: 21 * dpr)
        : FakeViewPadding(top: top, bottom: bottom);
    view
      ..physicalSize = portrait.flipped
      ..padding = padding
      ..viewPadding = padding;
  }

  /// Renders the app at the view's physical size and reports the PNG.
  Future<void> capture(String name) async {
    // Hide any text cursor so the capture doesn't depend on blink timing.
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    final fileName = layout == _Layout.mac ? name : '$name-${layout.name}';
    final boundary =
        _boundaryKey.currentContext!.findRenderObject()!
            as RenderRepaintBoundary;
    final png = await tester.runAsync(() async {
      final image = await boundary.toImage(
        pixelRatio: tester.view.devicePixelRatio,
      );
      try {
        final data = await image.toByteData(format: ui.ImageByteFormat.png);
        return data!.buffer.asUint8List();
      } finally {
        image.dispose();
      }
    });

    final report = binding.reportData ??= <String, dynamic>{};
    final screenshots =
        (report['screenshots'] as List<dynamic>?) ?? <dynamic>[];
    report['screenshots'] = screenshots
      ..add(<String, dynamic>{
        'screenshotName': fileName,
        'bytes': png!.toList(),
      });
  }
}
