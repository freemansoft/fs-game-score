import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fs_score_card/sync/game_sync_platform.dart';

void main() {
  tearDown(() => debugDefaultTargetPlatformOverride = null);

  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    test('$platform can host, join and discover', () {
      debugDefaultTargetPlatformOverride = platform;
      expect(canHostLiveSync, isTrue);
      expect(canJoinLiveSync, isTrue);
      expect(canDiscoverViaMdns, isTrue);
    });
  }

  for (final platform in [
    TargetPlatform.macOS,
    TargetPlatform.windows,
    TargetPlatform.linux,
  ]) {
    test('$platform desktop cannot host, join or discover', () {
      debugDefaultTargetPlatformOverride = platform;
      expect(canHostLiveSync, isFalse);
      expect(canJoinLiveSync, isFalse);
      expect(canDiscoverViaMdns, isFalse);
    });
  }
}
