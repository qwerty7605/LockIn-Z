import 'dart:io';

import 'package:flutter/services.dart';

import '../../domain/models/app_look.dart';

/// The plain screen the phone shows while the app starts. Asks
/// MainActivity.kt.
class StartScreen {
  const StartScreen();

  static const _channel = MethodChannel('lockin_z/start_screen');

  /// Makes it dark or light from the next start on, as the app is, so a
  /// dark one doesn't open with a white flash. Only on Android, from 12 on;
  /// on others it stays white.
  Future<void> setDark(DarkLook dark) async {
    if (!Platform.isAndroid) return;
    await _channel.invokeMethod<void>('setDark', dark.name);
  }
}
