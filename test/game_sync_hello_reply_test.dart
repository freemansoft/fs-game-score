import 'package:flutter_test/flutter_test.dart';
import 'package:fs_score_card/sync/game_sync_protocol.dart';

const _hostPin = '123456';
const _hostVersion = '2.1.0+269';

GameSyncMessage _hello({String? pin = _hostPin, String? appVersion}) =>
    GameSyncMessage(
      type: GameSyncMessageType.hello,
      pin: pin,
      appVersion: appVersion,
      spectatorName: 'Spectator',
    );

GameSyncMessage _reply(
  GameSyncMessage hello, {
  String? hostPin = _hostPin,
  String? requiredAppVersion = _hostVersion,
}) => gameSyncHelloReply(
  hello: hello,
  hostPin: hostPin,
  requiredAppVersion: requiredAppVersion,
);

void main() {
  group('gameSyncHelloReply', () {
    test('welcomes a matching PIN and major version', () {
      final reply = _reply(_hello(appVersion: _hostVersion));

      expect(reply.type, GameSyncMessageType.welcome);
      expect(reply.appVersion, _hostVersion);
      expect(reply.reason, isNull);
    });

    test('welcomes a different minor / build on the same major', () {
      final reply = _reply(_hello(appVersion: '2.0.3+120'));

      expect(reply.type, GameSyncMessageType.welcome);
      // The welcome carries the host version for the spectator to re-check.
      expect(reply.appVersion, _hostVersion);
    });

    for (final pin in ['654321', '12345', '1234567', 'abcdef', '', null]) {
      test('rejects PIN ${pin == null ? 'null' : '"$pin"'} as wrong_pin', () {
        final reply = _reply(_hello(pin: pin, appVersion: _hostVersion));

        expect(reply.type, GameSyncMessageType.reject);
        expect(reply.reason, gameSyncRejectWrongPin);
      });
    }

    test('rejects when the host has no PIN', () {
      final reply = _reply(_hello(appVersion: _hostVersion), hostPin: null);

      expect(reply.reason, gameSyncRejectWrongPin);
    });

    for (final version in ['1.13.0+200', '3.0.0', '', null]) {
      test('rejects spectator version $version as version_mismatch', () {
        final reply = _reply(_hello(appVersion: version));

        expect(reply.type, GameSyncMessageType.reject);
        expect(reply.reason, gameSyncRejectVersionMismatch);
      });
    }

    test('rejects any spectator when the host version is unknown', () {
      final reply = _reply(
        _hello(appVersion: _hostVersion),
        requiredAppVersion: null,
      );

      expect(reply.reason, gameSyncRejectVersionMismatch);
    });

    test('checks the PIN before the version', () {
      final reply = _reply(_hello(pin: '000000', appVersion: '1.0.0'));

      expect(reply.reason, gameSyncRejectWrongPin);
    });

    test('reject replies keep the wire shape', () {
      final reply = _reply(_hello(pin: '000000', appVersion: _hostVersion));

      expect(reply.toJson(), {'type': 'reject', 'reason': 'wrong_pin'});
    });

    test('welcome replies keep the wire shape', () {
      final reply = _reply(_hello(appVersion: _hostVersion));

      expect(reply.toJson(), {'type': 'welcome', 'appVersion': _hostVersion});
    });
  });
}
