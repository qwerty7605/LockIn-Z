import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// The picture on the clipboard, copied there in another app, such as with
/// Smart Select's Copy. Android copies it into the app's cache through
/// MainActivity.kt; elsewhere there's none yet.
class ClipboardImages {
  static const _channel = MethodChannel('lockin_z/clipboard_images');

  /// A copy of the picture on the clipboard, with the name it had; null if
  /// the clipboard holds none. Throws [PlatformException] if it can't be
  /// copied.
  Future<({String path, String name})?> read() async {
    if (!_supported) return null;
    final copy = await _channel.invokeMethod<Map<Object?, Object?>>('read');
    return copy == null ? null : fileFrom(copy);
  }

  /// Reads what MainActivity.kt sends.
  @visibleForTesting
  static ({String path, String name})? fileFrom(Map<Object?, Object?> copy) =>
      switch (copy) {
        {'path': final String path, 'name': final String name} => (
          path: path,
          name: name,
        ),
        _ => null,
      };

  static bool get _supported => !kIsWeb && Platform.isAndroid;
}
