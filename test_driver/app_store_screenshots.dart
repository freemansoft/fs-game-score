import 'dart:io';

import 'package:integration_test/integration_test_driver_extended.dart';

/// `flutter drive` host driver for `integration_test/app_store_screenshots_test.dart`.
///
/// Writes each reported screenshot to `$SCREENSHOT_OUT_DIR/<name>.png`
/// (default `build/app-store-screenshots`). Run via
/// `app_store/generate-screenshots.sh`, which sets the directory per device.
Future<void> main() async {
  final outDir = Directory(
    Platform.environment['SCREENSHOT_OUT_DIR'] ?? 'build/app-store-screenshots',
  )..createSync(recursive: true);

  await integrationDriver(
    onScreenshot: (name, bytes, [args]) async {
      final file = File('${outDir.path}/$name.png')..writeAsBytesSync(bytes);
      // Host-side driver: stdout is the only progress channel.
      // ignore: avoid_print
      print('app-store-screenshot: ${file.path}');
      return true;
    },
  );
}
