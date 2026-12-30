import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// The phone's clipboard: what was copied last in any app, such as a picture
/// with Smart Select's Copy, or a message. Flutter reads only its text, so on
/// Android MainActivity.kt copies pictures into the app's cache; elsewhere
/// there are none yet.
class PhoneClipboard {
  static const _channel = MethodChannel('lockin_z/clipboard');

  /// A copy of the picture on the clipboard, with the name it had; null if
  /// the clipboard holds none. Throws [PlatformException] if it can't be
  /// copied.
  Future<({String path, String name})?> readImage() async {
    if (!_supported) return null;
    final copy = await _channel.invokeMethod<Map<Object?, Object?>>(
      'readImage',
    );
    return copy == null ? null : fileFrom(copy);
  }

  /// The text on the clipboard; null if the clipboard holds none.
  Future<String?> readText() async =>
      (await Clipboard.getData(Clipboard.kTextPlain))?.text;

  /// When the picture or text on the clipboard was copied; null if there's
  /// neither, or before Android 8, which doesn't say. Android shows the user
  /// no notice for this, as it does for [readImage] and [readText].
  Future<DateTime?> copiedAt() async {
    if (!_supported) return null;
    final at = await _channel.invokeMethod<int>('copiedAt');
    return at == null
        ? null
        : DateTime.fromMillisecondsSinceEpoch(at, isUtc: true);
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
