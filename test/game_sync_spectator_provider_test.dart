import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fs_score_card/main.dart' as app;
import 'package:fs_score_card/model/bid_tricks_round_attributes.dart';
import 'package:fs_score_card/model/game.dart';
import 'package:fs_score_card/model/players.dart';
import 'package:fs_score_card/provider/game_provider.dart';
import 'package:fs_score_card/provider/game_sync_spectator_provider.dart';
import 'package:fs_score_card/provider/prefs_provider.dart';
import 'package:fs_score_card/sync/fake_game_sync_transport.dart';
import 'package:fs_score_card/sync/game_sync_lan.dart';
import 'package:fs_score_card/sync/game_sync_mapper.dart';
import 'package:fs_score_card/sync/game_sync_protocol.dart';
import 'package:fs_score_card/sync/game_sync_qr.dart';
import 'package:fs_score_card/sync/game_sync_transport.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _hostIp = '192.168.1.20';
const _pin = '123456';
const _hostVersion = '2.1.0+269';

final String _wsUrl = encodeGameSyncConnectionUrl(
  host: _hostIp,
  port: gameSyncDefaultPort,
  gameId: 'wizard-game',
  pin: _pin,
);

/// [FakeGameSyncTransport] that records the handshake arguments and can
/// replace the fake handshake with a scripted one.
class _RecordingTransport extends FakeGameSyncTransport {
  new({this.script});

  /// When set, runs instead of the fake PIN / version handshake.
  final Future<void> Function(_RecordingTransport transport)? script;

  String? connectedWsUrl;
  String? connectedPin;
  String? connectedAppVersion;
  int connectCalls = 0;

  @override
  Future<void> connect({
    required String wsUrl,
    required String pin,
    String? spectatorName,
    String? appVersion,
  }) async {
    connectCalls++;
    connectedWsUrl = wsUrl;
    connectedPin = pin;
    connectedAppVersion = appVersion;
    final script = this.script;
    if (script != null) {
      await script(this);
      return;
    }
    await super.connect(
      wsUrl: wsUrl,
      pin: pin,
      spectatorName: spectatorName,
      appVersion: appVersion,
    );
  }
}

/// Snapshot as the spectator would receive it: JSON-encoded on the wire.
GameSyncSnapshot _wireSnapshot({
  required Game game,
  required Players players,
  required int revision,
  String hostDeviceName = 'wizard-g',
}) {
  final snapshot = snapshotFromGame(
    game: game,
    players: players,
    revision: revision,
    hostDeviceName: hostDeviceName,
  );
  return GameSyncSnapshot.fromJson(
    jsonDecode(jsonEncode(snapshot.toJson())) as Map<String, dynamic>,
  );
}

/// Two-player, three-round Wizard game; round 1 is played.
({Game game, Players players}) _wizardGame() {
  final game = Game(
    configuration: GameConfiguration(
      numPlayers: 2,
      maxRounds: 3,
      gameMode: GameMode.wizard,
      version: _hostVersion,
    ),
    gameId: 'wizard-game',
  );
  final players = Players(numPlayers: 2, maxRounds: 3);
  players[0].bidTricksAttributes[0] = BidTricksRoundAttributes(
    bid: 2,
    tricksTaken: 2,
  );
  players[0].scores.setScore(0, 40);
  players[1].bidTricksAttributes[0] = BidTricksRoundAttributes(
    bid: 1,
    tricksTaken: 0,
  );
  players[1].scores.setScore(0, -10);
  return (game: game, players: players);
}

void main() {
  late SharedPreferences prefs;
  late ProviderContainer container;
  late List<_RecordingTransport> transports;
  late List<GameSyncSpectatorState> states;

  /// Host-side settings the next transport is created with.
  late bool pinAccepted;
  late String? hostAppVersion;
  Future<void> Function(_RecordingTransport transport)? script;

  GameSyncSpectatorNotifier notifier() =>
      container.read(gameSyncSpectatorProvider.notifier);

  GameSyncSpectatorState state() => container.read(gameSyncSpectatorProvider);

  _RecordingTransport createTransport() {
    final transport = _RecordingTransport(script: script)
      ..pinAccepted = pinAccepted
      ..expectedHostAppVersion = hostAppVersion;
    transports.add(transport);
    return transport;
  }

  ProviderContainer createContainer() {
    return ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        gameSyncTransportFactoryProvider.overrideWithValue(createTransport),
      ],
    )..listen<GameSyncSpectatorState>(
      gameSyncSpectatorProvider,
      (_, next) => states.add(next),
    );
  }

  Future<GameSyncConnectResult> connectAndReceive({
    String appVersion = _hostVersion,
  }) async {
    final result = notifier().connect(
      wsUrl: _wsUrl,
      pin: _pin,
      appVersion: appVersion,
    );
    await pumpEventQueue();
    final wizard = _wizardGame();
    transports.last.emitSnapshot(
      _wireSnapshot(game: wizard.game, players: wizard.players, revision: 1),
    );
    return await result;
  }

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    transports = [];
    states = [];
    pinAccepted = true;
    hostAppVersion = _hostVersion;
    script = null;
    container = createContainer();
    addTearDown(container.dispose);
    // Tear-downs run last-registered first: let async teardown settle.
    addTearDown(pumpEventQueue);
  });

  tearDown(() => app.appVersion = null);

  group('connect handshake', () {
    test('completes as connected only after the first snapshot', () async {
      GameSyncConnectResult? result;
      unawaited(
        notifier()
            .connect(wsUrl: _wsUrl, pin: _pin, appVersion: _hostVersion)
            .then((r) => result = r),
      );
      await pumpEventQueue();

      // Handshake accepted, but no snapshot yet: still waiting.
      expect(state().connectionState, GameSyncConnectionState.connected);
      expect(state().isConnected, isFalse);
      expect(result, isNull);

      final wizard = _wizardGame();
      transports.single.emitSnapshot(
        _wireSnapshot(game: wizard.game, players: wizard.players, revision: 1),
      );
      await pumpEventQueue();

      expect(result, GameSyncConnectResult.connected);
      expect(state().isConnected, isTrue);
      expect(state().connectedHostIp, _hostIp);
      expect(state().hostDeviceName, 'wizard-g');
      expect(transports.single.connectedWsUrl, _wsUrl);
      expect(transports.single.connectedPin, _pin);
      expect(transports.single.connectedAppVersion, _hostVersion);
    });

    test('passes through connecting before connected', () async {
      await connectAndReceive();

      final seen = states.map((s) => s.connectionState).toList();
      expect(
        seen.indexOf(GameSyncConnectionState.connecting),
        lessThan(seen.indexOf(GameSyncConnectionState.connected)),
      );
    });

    test('admits a spectator on the same major version', () async {
      hostAppVersion = '2.0.0+200';

      expect(
        await connectAndReceive(appVersion: '2.1.3+999'),
        GameSyncConnectResult.connected,
      );
    });

    test('wrong PIN returns wrongPin and mirrors nothing', () async {
      pinAccepted = false;

      final result = await notifier().connect(
        wsUrl: _wsUrl,
        pin: '000000',
        appVersion: _hostVersion,
      );

      expect(result, GameSyncConnectResult.wrongPin);
      expect(state().connectionState, GameSyncConnectionState.wrongPin);
      expect(state().game, isNull);
      expect(state().players, isNull);
      expect(state().isConnected, isFalse);
    });

    test('different major version returns versionMismatch', () async {
      hostAppVersion = '1.13.0+200';

      final result = await notifier().connect(
        wsUrl: _wsUrl,
        pin: _pin,
        appVersion: _hostVersion,
      );

      expect(result, GameSyncConnectResult.versionMismatch);
      expect(state().connectionState, GameSyncConnectionState.versionMismatch);
      expect(state().game, isNull);
    });

    test('unknown host version returns versionMismatch', () async {
      hostAppVersion = null;

      final result = await notifier().connect(
        wsUrl: _wsUrl,
        pin: _pin,
        appVersion: _hostVersion,
      );

      expect(result, GameSyncConnectResult.versionMismatch);
    });

    test('without appVersion, sends the game configuration version', () async {
      await container
          .read(gameNotifierProvider.notifier)
          .newGame(numPlayers: 2, maxRounds: 3, version: '2.4.0+300');

      final result = notifier().connect(wsUrl: _wsUrl, pin: _pin);
      await pumpEventQueue();
      final wizard = _wizardGame();
      transports.single.emitSnapshot(
        _wireSnapshot(game: wizard.game, players: wizard.players, revision: 1),
      );

      expect(await result, GameSyncConnectResult.connected);
      expect(transports.single.connectedAppVersion, '2.4.0+300');
    });

    test('without appVersion, prefers the bootstrap app version', () async {
      app.appVersion = '2.9.0+400';

      unawaited(notifier().connect(wsUrl: _wsUrl, pin: _pin));
      await pumpEventQueue();

      expect(transports.single.connectedAppVersion, '2.9.0+400');
    });

    for (final (terminal, expected) in [
      (
        GameSyncConnectionState.cannotReachHost,
        GameSyncConnectResult.cannotReachHost,
      ),
      (GameSyncConnectionState.hostClosed, GameSyncConnectResult.hostClosed),
      (GameSyncConnectionState.failed, GameSyncConnectResult.failed),
    ]) {
      test(
        '${terminal.name} while connecting returns ${expected.name}',
        () async {
          script = (transport) async => transport.emitState(terminal);

          final result = await notifier().connect(
            wsUrl: _wsUrl,
            pin: _pin,
            appVersion: _hostVersion,
          );

          expect(result, expected);
          expect(state().connectionState, terminal);
          expect(state().isConnected, isFalse);
        },
      );
    }

    test('transport connect throwing returns failed', () async {
      script = (_) async => throw StateError('socket exploded');

      final result = await notifier().connect(
        wsUrl: _wsUrl,
        pin: _pin,
        appVersion: _hostVersion,
      );

      expect(result, GameSyncConnectResult.failed);
    });

    testWidgets('times out after 15 seconds without a snapshot', (
      tester,
    ) async {
      // Handshake accepted but the host never sends a snapshot.
      GameSyncConnectResult? result;
      unawaited(
        notifier()
            .connect(wsUrl: _wsUrl, pin: _pin, appVersion: _hostVersion)
            .then((r) => result = r),
      );

      await tester.pump(const Duration(seconds: 14));
      expect(result, isNull);
      expect(state().connectionState, GameSyncConnectionState.connected);
      var released = false;
      transports.single.connectionState.listen(
        null,
        onDone: () => released = true,
      );

      await tester.pump(const Duration(seconds: 2));
      expect(result, GameSyncConnectResult.timedOut);
      // The timed-out transport is released: late events are ignored.
      // The container was built in the real zone (setUp), so let real
      // microtasks run before flushing the fake zone.
      await tester.runAsync(pumpEventQueue);
      transports.single.emitState(GameSyncConnectionState.hostClosed);
      await tester.pump();
      expect(state().connectionState, GameSyncConnectionState.connected);
      expect(released, isTrue);
    });
  });

  group('mirroring snapshots', () {
    test('mirrors the Wizard game mode, players and bid/tricks', () async {
      await connectAndReceive();

      final game = state().game!;
      final players = state().players!;
      expect(game.gameId, 'wizard-game');
      expect(game.configuration.gameMode, GameMode.wizard);
      expect(game.configuration.maxRounds, 3);
      expect(players.length, 2);
      expect(players[0].scores.getScore(0), 40);
      expect(players[0].bidTricksAttributes[0].bid, 2);
      expect(players[0].bidTricksAttributes[0].tricksTaken, 2);
      expect(players[1].scores.getScore(0), -10);
      expect(players[1].bidTricksAttributes[0].bid, 1);
      expect(players[1].bidTricksAttributes[0].tricksTaken, 0);
    });

    test('later snapshots replace the mirrored state', () async {
      await connectAndReceive();

      final wizard = _wizardGame();
      wizard.players[1].bidTricksAttributes[1] = BidTricksRoundAttributes(
        bid: 0,
        tricksTaken: 0,
      );
      wizard.players[1].scores.setScore(1, 20);
      final renamed = wizard.players.withPlayer(
        wizard.players[0].copyWith(name: 'Alice'),
        0,
      );
      transports.single.emitSnapshot(
        _wireSnapshot(
          game: wizard.game,
          players: renamed,
          revision: 2,
          hostDeviceName: _hostIp,
        ),
      );
      await pumpEventQueue();

      final players = state().players!;
      expect(players[0].name, 'Alice');
      expect(players[1].scores.getScore(1), 20);
      expect(players[1].bidTricksAttributes[1].bid, 0);
      expect(state().hostDeviceName, _hostIp);
      expect(state().isConnected, isTrue);
    });

    test('a snapshot for a new game switches the mirrored mode', () async {
      await connectAndReceive();

      final hearts = Game(
        configuration: GameConfiguration(
          numPlayers: 4,
          maxRounds: 5,
          gameMode: GameMode.hearts,
          version: _hostVersion,
        ),
        gameId: 'hearts-game',
      );
      transports.single.emitSnapshot(
        _wireSnapshot(
          game: hearts,
          players: Players(numPlayers: 4, maxRounds: 5),
          revision: 3,
        ),
      );
      await pumpEventQueue();

      expect(state().game!.gameId, 'hearts-game');
      expect(state().game!.configuration.gameMode, GameMode.hearts);
      expect(state().players!.length, 4);
    });

    test('reconnecting keeps the last mirrored state', () async {
      await connectAndReceive();

      transports.single.emitState(GameSyncConnectionState.reconnecting);
      await pumpEventQueue();

      expect(state().connectionState, GameSyncConnectionState.reconnecting);
      expect(state().isConnected, isFalse);
      expect(state().game, isNotNull);
      expect(state().players, isNotNull);
    });

    test('host closing clears the mirrored state', () async {
      await connectAndReceive();

      transports.single.emitState(GameSyncConnectionState.hostClosed);
      await pumpEventQueue();

      expect(state().connectionState, GameSyncConnectionState.hostClosed);
      expect(state().game, isNull);
      expect(state().players, isNull);
    });

    test('mirroring never writes SharedPreferences', () async {
      await connectAndReceive();
      await pumpEventQueue();

      expect(prefs.getKeys(), isEmpty);
    });
  });

  group('disconnect and cleanup', () {
    test('disconnect resets state and disposes the transport', () async {
      await connectAndReceive();

      await notifier().disconnect();

      expect(state().connectionState, GameSyncConnectionState.idle);
      expect(state().game, isNull);
      expect(state().connectedHostIp, isNull);
      await expectLater(transports.single.connectionState, emitsDone);
    });

    test('reconnecting creates a fresh transport', () async {
      await connectAndReceive();

      expect(await connectAndReceive(), GameSyncConnectResult.connected);

      expect(transports, hasLength(2));
      expect(transports[1].connectCalls, 1);
      await expectLater(transports[0].connectionState, emitsDone);
      // Late events from the released transport are ignored.
      transports[0].emitState(GameSyncConnectionState.hostClosed);
      await pumpEventQueue();
      expect(state().isConnected, isTrue);
    });

    test('disposing the container releases the transport', () async {
      await connectAndReceive();

      container.dispose();

      await expectLater(transports.single.connectionState, emitsDone);
    });
  });

  group('connectToDiscovered', () {
    test('fails without connection info', () async {
      final result = await notifier().connectToDiscovered(
        const DiscoveredGameSyncHost(name: 'host', host: _hostIp, port: 8765),
      );

      expect(result, GameSyncConnectResult.failed);
      expect(state().connectionState, GameSyncConnectionState.failed);
      expect(state().errorMessage, 'missing_connection_info');
      expect(transports, isEmpty);
    });

    test('connects with the discovered URL and PIN', () async {
      app.appVersion = _hostVersion;

      final result = notifier().connectToDiscovered(
        const DiscoveredGameSyncHost(
          name: 'fs-score-wizard-g',
          host: _hostIp,
          port: gameSyncDefaultPort,
          gameId: 'wizard-game',
          pin: _pin,
        ),
      );
      await pumpEventQueue();
      final wizard = _wizardGame();
      transports.single.emitSnapshot(
        _wireSnapshot(game: wizard.game, players: wizard.players, revision: 1),
      );

      expect(await result, GameSyncConnectResult.connected);
      expect(transports.single.connectedWsUrl, _wsUrl);
      expect(transports.single.connectedPin, _pin);
      expect(state().connectedHostIp, _hostIp);
    });
  });
}
