import 'dart:io';

import 'package:flutter/services.dart';

/// Tells whether the device is in a call. Asks MainActivity.kt.
class CallStatus {
  const CallStatus();

  static const _channel = MethodChannel('lockin_z/calls');

  /// Whether a call is on, in the phone app or another one, such as
  /// Messenger. False elsewhere than on Android, for now.
  Future<bool> isOnCall() async {
    if (!Platform.isAndroid) return false;
    return await _channel.invokeMethod<bool>('isOnCall') ?? false;
  }
}
