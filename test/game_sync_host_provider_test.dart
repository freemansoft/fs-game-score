import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fs_score_card/main.dart' as app;
import 'package:fs_score_card/model/bid_tricks_round_attributes.dart';
import 'package:fs_score_card/model/game.dart';
import 'package:fs_score_card/provider/game_provider.dart';
import 'package:fs_score_card/provider/game_sync_host_provider.dart';
import 'package:fs_score_card/provider/players_provider.dart';
import 'package:fs_score_card/provider/prefs_provider.dart';
import 'package:fs_score_card/sync/game_sync_lan.dart';
import 'package:fs_score_card/sync/game_sync_mapper.dart';
import 'package:fs_score_card/sync/game_sync_protocol.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _hostIp = '192.168.1.20';
const _hostVersion = '2.1.0+269';

/// Records host start / broadcast / stop instead of opening a LAN server.
class _FakeHostBackend implements GameSyncHostBackend {
  final List<({GameSyncSnapshot snapshot, String pin, String appVersion})>
  starts = [];
  final List<GameSyncSnapshot> broadcasts = [];
  int stops = 0;

  /// When set, [start] throws this instead of returning a session.
  Error? startError;

  @override
  Future<GameSyncHostSession> start({
    required GameSyncSnapshot initialSnapshot,
    required String pin,
    required String requiredAppVersion,
  }) async {
    final error = startError;
    if (error != null) throw error;
    starts.add((
      snapshot: initialSnapshot,
      pin: pin,
      appVersion: requiredAppVersion,
    ));
    return GameSyncHostSession(
      wsUrl: 'ws://$_hostIp:$gameSyncDefaultPort',
      hostIp: _hostIp,
      port: gameSyncDefaultPort,
      pin: pin,
      gameId: initialSnapshot.gameId,
      serviceName: 'fs-score-test',
    );
  }

  @override
  void broadcast(GameSyncSnapshot snapshot) => broadcasts.add(snapshot);

  @override
  Future<void> stop() async => stops++;
}

void main() {
  late ProviderContainer container;
  late _FakeHostBackend backend;

  GameSyncHostNotifier notifier() =>
      container.read(gameSyncHostProvider.notifier);

  GameSyncHostState state() => container.read(gameSyncHostProvider);

  Future<void> newGame({
    GameMode gameMode = GameMode.wizard,
    String version = _hostVersion,
  }) => container
      .read(gameNotifierProvider.notifier)
      .newGame(
        gameMode: gameMode,
        numPlayers: 2,
        maxRounds: 3,
        version: version,
      );

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    backend = _FakeHostBackend();
    container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        gameSyncHostBackendProvider.overrideWithValue(backend),
      ],
    );
    addTearDown(container.dispose);
    // Tear-downs run last-registered first: let the coalesced persist finish
    // before the container is disposed.
    addTearDown(() async {
      await pumpEventQueue();
      await pumpEventQueue();
    });
    app.appVersion = null;
  });

  tearDown(() => app.appVersion = null);

  test('starts idle', () {
    expect(state().isHosting, isFalse);
    expect(state().session, isNull);
    expect(state().pin, isNull);
    expect(state().revision, 0);
    expect(state().errorMessage, isNull);
  });

  group('startHosting', () {
    test('starts the backend with a PIN and the app version', () async {
      await newGame();

      await notifier().startHosting();

      final start = backend.starts.single;
      expect(isValidGameSyncPin(start.pin), isTrue);
      expect(start.appVersion, _hostVersion);
      expect(start.snapshot.revision, 1);
      final gameId = container.read(gameNotifierProvider).gameId;
      expect(start.snapshot.gameId, gameId);
      expect(start.snapshot.hostDeviceName, gameId.substring(0, 8));
      expect(state().isHosting, isTrue);
      expect(state().pin, start.pin);
      expect(state().session!.hostIp, _hostIp);
      expect(state().errorMessage, isNull);
    });

    test('prefers the bootstrap app version', () async {
      app.appVersion = '2.9.0+400';
      await newGame();

      await notifier().startHosting();

      expect(backend.starts.single.appVersion, '2.9.0+400');
    });

    test('broadcasts the current state right after starting', () async {
      await newGame();

      await notifier().startHosting();

      final snapshot = backend.broadcasts.single;
      expect(snapshot.revision, 2);
      expect(state().revision, 2);
      final mirrored = gameAndPlayersFromSnapshot(snapshot);
      expect(mirrored.game.configuration.gameMode, GameMode.wizard);
      expect(mirrored.players.length, 2);
    });

    test('is a no-op while already hosting', () async {
      await newGame();
      await notifier().startHosting();

      await notifier().startHosting();

      expect(backend.starts, hasLength(1));
    });

    test('refuses when the app version is unknown', () async {
      // No bootstrap version and an empty game configuration version.
      await newGame(version: '');

      await notifier().startHosting();

      expect(backend.starts, isEmpty);
      expect(state().isHosting, isFalse);
      expect(state().session, isNull);
      expect(state().errorMessage, 'live_sync_app_version_unknown');
    });

    test('surfaces a backend failure as errorMessage', () async {
      await newGame();
      backend.startError = StateError('Could not determine LAN IPv4 address');

      await notifier().startHosting();

      expect(state().isHosting, isFalse);
      expect(state().errorMessage, contains('LAN IPv4'));
      // No listeners were attached: later edits are not broadcast.
      container.read(playersNotifierProvider.notifier).updateScore(0, 0, 5);
      await pumpEventQueue();
      expect(backend.broadcasts, isEmpty);
    });
  });

  group('broadcasting changes', () {
    setUp(() async {
      await newGame();
      await notifier().startHosting();
      backend.broadcasts.clear();
    });

    test('a players change broadcasts the next revision', () async {
      container
          .read(playersNotifierProvider.notifier)
          .updateBidTricksAttributes(
            0,
            0,
            BidTricksRoundAttributes(bid: 2, tricksTaken: 2),
          );
      await pumpEventQueue();

      final snapshot = backend.broadcasts.single;
      expect(snapshot.revision, 3);
      expect(state().revision, 3);
      final players = gameAndPlayersFromSnapshot(snapshot).players;
      expect(players[0].bidTricksAttributes[0].bid, 2);
      expect(players[0].bidTricksAttributes[0].tricksTaken, 2);
      // Wizard exact bid of 2: 20 + 10 * 2.
      expect(players[0].scores.getScore(0), 40);
    });

    test('a player rename is broadcast', () async {
      container
          .read(playersNotifierProvider.notifier)
          .updatePlayerName(1, 'Bea');
      await pumpEventQueue();

      final players = gameAndPlayersFromSnapshot(backend.broadcasts.last)
          .players;
      expect(players[1].name, 'Bea');
    });

    test('a new game is broadcast with its mode', () async {
      await newGame(gameMode: GameMode.hearts);
      await pumpEventQueue();

      expect(backend.broadcasts, isNotEmpty);
      final last = backend.broadcasts.last;
      final game = container.read(gameNotifierProvider);
      expect(last.gameId, game.gameId);
      expect(
        gameAndPlayersFromSnapshot(last).game.configuration.gameMode,
        GameMode.hearts,
      );
      expect(last.revision, state().revision);
    });

    test('each broadcast increments the revision', () async {
      final players = container.read(playersNotifierProvider.notifier)
        ..updateScore(0, 0, 10);
      await pumpEventQueue();
      players.updateScore(1, 0, 20);
      await pumpEventQueue();

      expect(backend.broadcasts.map((s) => s.revision), [3, 4]);
    });
  });

  group('stopping', () {
    test('stopHosting stops the backend and stops broadcasting', () async {
      await newGame();
      await notifier().startHosting();
      backend.broadcasts.clear();

      await notifier().stopHosting();
      container.read(playersNotifierProvider.notifier).updateScore(0, 0, 5);
      await pumpEventQueue();

      expect(backend.stops, 1);
      expect(backend.broadcasts, isEmpty);
      expect(state().isHosting, isFalse);
      expect(state().session, isNull);
      expect(state().pin, isNull);
    });

    test('stopHosting clears an earlier error', () async {
      await newGame(version: '');
      await notifier().startHosting();
      expect(state().errorMessage, isNotNull);

      await notifier().stopHosting();

      expect(state().errorMessage, isNull);
    });

    test('broadcastCurrentState is a no-op while not hosting', () {
      notifier().broadcastCurrentState();

      expect(backend.broadcasts, isEmpty);
      expect(state().revision, 0);
    });

    test('disposing the container stops the backend', () async {
      await newGame();
      await notifier().startHosting();

      container.dispose();
      await pumpEventQueue();

      expect(backend.stops, 1);
    });
  });

  group('GameSyncHostState.copyWith', () {
    const session = GameSyncHostSession(
      wsUrl: 'ws://192.168.1.20:8765?game=g&pin=123456',
      hostIp: _hostIp,
      port: 8765,
      pin: '123456',
      gameId: 'g',
      serviceName: 'fs-score-g',
    );
    const hosting = GameSyncHostState(
      isHosting: true,
      session: session,
      pin: '123456',
      revision: 4,
      errorMessage: 'boom',
    );

    test('keeps unchanged fields', () {
      final next = hosting.copyWith(revision: 5);

      expect(next.revision, 5);
      expect(next.isHosting, isTrue);
      expect(next.session, same(session));
      expect(next.pin, '123456');
      expect(next.errorMessage, 'boom');
    });

    test('clearError and clearSession drop those fields', () {
      final next = hosting.copyWith(clearError: true, clearSession: true);

      expect(next.errorMessage, isNull);
      expect(next.session, isNull);
      expect(next.isHosting, isTrue);
    });
  });
}
