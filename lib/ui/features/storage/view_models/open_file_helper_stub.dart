import 'dart:io';
import 'package:flutter/foundation.dart';

/// Open a file natively on macOS/desktop using the `open` command.
Future<void> openFileNative(String path) async {
  try {
    if (Platform.isMacOS) {
      await Process.run('open', [path]);
    } else if (Platform.isLinux) {
      await Process.run('xdg-open', [path]);
    } else if (Platform.isWindows) {
      await Process.run('explorer', [path]);
    }
  } catch (e) {
    debugPrint('openFileNative error: $e');
  }
}
