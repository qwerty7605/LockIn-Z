import 'dart:io';

import 'package:flutter/services.dart';

/// The phone's on-screen keyboard. Talks to PhoneKeyboard.kt.
class PhoneKeyboard {
  const PhoneKeyboard();

  static const _channel = MethodChannel('lockin_z/keyboard');

  /// Whether people can write in text boxes with a pen on this phone, instead
  /// of typing. Never on iOS, where the keyboard needs no help.
  Future<bool> takesPens() async =>
      Platform.isAndroid &&
      (await _channel.invokeMethod<bool>('takesPens') ?? false);

  /// Brings up the keyboard as if another text box was opened: with all its
  /// keys if a finger was the last to tap. What's typed already stays.
  Future<void> startOver() async {
    if (Platform.isAndroid) await _channel.invokeMethod('startOver');
  }
}
