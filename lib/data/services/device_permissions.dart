import 'dart:io';

import 'package:flutter/services.dart';

/// Has Android ask the user for what the app needs, unless they already
/// answered. VoiceRecorder asks for the microphone.
class DevicePermissions {
  const DevicePermissions();

  static const _channel = MethodChannel('lockin_z/permissions');

  /// Asks whether the app may show notifications. Before version 13, Android
  /// let every app.
  Future<void> requestNotifications() => _call('requestNotifications');

  /// Asks whether the app may keep files in the device's own folders. Since
  /// version 11, Android lets every app, for the files it makes.
  Future<void> requestFiles() => _call('requestFiles');

  /// Opens the app's page in the device's settings, where the user can
  /// change their answers.
  Future<void> openSettings() => _call('openSettings');

  static Future<void> _call(String method) async {
    if (!Platform.isAndroid) return;
    await _channel.invokeMethod<void>(method);
  }
}
