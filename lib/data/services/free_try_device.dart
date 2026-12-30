import 'dart:io';

import 'package:flutter/services.dart';

/// Stands for this device, for its one free try of the study tools.
class FreeTryDevice {
  const FreeTryDevice();

  static const _channel = MethodChannel('lockin_z/free_try');

  /// A long word that's always the same for this device, also when the app is
  /// installed again. It's made of a number Android gives each app, another
  /// one to every app, and can't be turned back into it (see FreeTry.kt).
  /// Null where there's no such number.
  Future<String?> word() async {
    if (!Platform.isAndroid) return null;
    try {
      return await _channel.invokeMethod<String>('device');
    } on PlatformException {
      return null;
    }
  }
}
