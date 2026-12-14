import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fs_score_card/main.dart' as app;
import 'package:fs_score_card/provider/game_provider.dart';
import 'package:fs_score_card/provider/game_sync_host_provider.dart';
import 'package:fs_score_card/provider/prefs_provider.dart';
import 'package:fs_score_card/sync/game_sync_lan.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late ProviderContainer container;

  GameSyncHostNotifier notifier() =>
      container.read(gameSyncHostProvider.notifier);

  GameSyncHostState state() => container.read(gameSyncHostProvider);

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    container = ProviderContainer(
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
    );
    addTearDown(container.dispose);
    // Tear-downs run last-registered first: let the coalesced persist finish
    // before the container is disposed.
    addTearDown(pumpEventQueue);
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

  test('startHosting refuses when the app version is unknown', () async {
    // No bootstrap version and an empty game configuration version.
    await container
        .read(gameNotifierProvider.notifier)
        .newGame(numPlayers: 2, maxRounds: 3, version: '');

    await notifier().startHosting();

    expect(state().isHosting, isFalse);
    expect(state().session, isNull);
    expect(state().errorMessage, 'live_sync_app_version_unknown');
  });

  test('broadcastCurrentState is a no-op while not hosting', () {
    notifier().broadcastCurrentState();

    expect(state().revision, 0);
    expect(state().isHosting, isFalse);
  });

  test('stopHosting returns to idle and clears an error', () async {
    await container
        .read(gameNotifierProvider.notifier)
        .newGame(numPlayers: 2, maxRounds: 3, version: '');
    await notifier().startHosting();
    expect(state().errorMessage, isNotNull);

    await notifier().stopHosting();

    expect(state().isHosting, isFalse);
    expect(state().errorMessage, isNull);
  });

  group('GameSyncHostState.copyWith', () {
    const session = GameSyncHostSession(
      wsUrl: 'ws://192.168.1.20:8765?game=g&pin=123456',
      hostIp: '192.168.1.20',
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
