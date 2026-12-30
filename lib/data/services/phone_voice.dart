import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';

/// What happens while something is read.
enum VoiceEvent {
  /// The words given last were read.
  done,

  /// They couldn't be.
  failed,

  /// Reading is to pause: a call, another app's sound, or headphones that
  /// were pulled out.
  pause,

  /// Pause or Go on was tapped in the notification, or Stop.
  toggle,
  stop,

  /// Something else in the app is read now.
  taken,
}

/// The phone's own voice, which reads without internet: ReadingAloud.kt. Only
/// on Android, for now. One thing is read at a time: whoever [take]s it last.
class PhoneVoice {
  PhoneVoice() {
    if (isAvailable) _channel.setMethodCallHandler(_onCall);
  }

  static const _channel = MethodChannel('lockin_z/reading_aloud');

  void Function(VoiceEvent event)? _listener;

  /// Counts what's read, so that the end of what was stopped isn't taken for
  /// that of what came after.
  int _id = 0;

  bool get isAvailable => Platform.isAndroid;

  /// Has [listener] hear what happens from now on, and nobody else.
  void take(void Function(VoiceEvent event) listener) {
    if (_listener == listener) return;
    final before = _listener;
    _listener = listener;
    if (before == null) return;
    before(VoiceEvent.taken);
    // Its notification would pause what it no longer reads.
    unawaited(_channel.invokeMethod<void>('letGo'));
  }

  /// The languages there are voices for on this phone, as tags like "en-US".
  Future<List<String>> languages() async =>
      await _channel.invokeListMethod<String>('languages') ?? const [];

  /// Reads [text] in [language], or the phone's own, in place of what's being
  /// read. False if there's no voice that can.
  Future<bool> speak(
    String text, {
    required double speed,
    String? language,
  }) async =>
      await _channel.invokeMethod<bool>('speak', {
        'id': ++_id,
        'text': text,
        'speed': speed,
        'language': language,
      }) ??
      false;

  Future<void> stop() {
    _id++;
    return _channel.invokeMethod('stop');
  }

  /// Lets it go on with the screen off, and says in a notification that it
  /// reads, or that it's paused.
  Future<void> keepOn({required bool isReading}) =>
      _channel.invokeMethod('keepOn', isReading);

  /// Takes that notification away. Only for [listener] that has the voice.
  Future<void> release(void Function(VoiceEvent event) listener) async {
    if (_listener != listener) return;
    _listener = null;
    await stop();
    await _channel.invokeMethod<void>('letGo');
  }

  Future<void> _onCall(MethodCall call) async {
    final event = VoiceEvent.values.asNameMap()[call.method];
    if (event == null) return;
    if ((event == VoiceEvent.done || event == VoiceEvent.failed) &&
        call.arguments != _id) {
      return;
    }
    _listener?.call(event);
  }
}
