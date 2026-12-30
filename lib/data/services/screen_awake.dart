import 'dart:io';

import 'package:flutter/services.dart';

/// Keeps the phone's screen from turning off while the app shows. Asks
/// MainActivity.kt.
class ScreenAwake {
  const ScreenAwake();

  static const _channel = MethodChannel('lockin_z/screen');

  /// Keeps the screen on, or lets it turn off as usual. Only on Android,
  /// for now.
  Future<void> keepOn(bool on) async {
    if (!Platform.isAndroid) return;
    await _channel.invokeMethod<void>('keepOn', on);
  }
}
