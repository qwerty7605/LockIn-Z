import 'dart:io';

import 'package:flutter/services.dart';

/// Tells what kind of network the device is on. Asks MainActivity.kt.
class NetworkStatus {
  const NetworkStatus();

  static const _channel = MethodChannel('lockin_z/network');

  /// Whether the device is online on a network that doesn't charge by the
  /// megabyte, such as Wi-Fi. False elsewhere than Android, for now.
  Future<bool> isUnmetered() async {
    if (!Platform.isAndroid) return false;
    return await _channel.invokeMethod<bool>('isUnmetered') ?? false;
  }
}
