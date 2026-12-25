import 'dart:io';

import 'package:flutter/services.dart';

import '../../domain/models/app_lock.dart';

/// What came of asking the user to show it's them.
enum PhoneLockAnswer {
  unlocked,
  cancelled,

  /// The phone has no PIN, pattern or password to ask for.
  noLock,
}

/// The phone's own lock, such as a fingerprint or a PIN, which opens the app
/// too when the user has it locked. The phone also knows how long the app was
/// away. Talks to AppLock.kt.
class PhoneLock {
  const PhoneLock();

  static const _channel = MethodChannel('lockin_z/app_lock');

  /// Whether the app can be locked on this phone. Not on iOS yet.
  bool get isSupported => Platform.isAndroid;

  /// Calls [lock] when the user comes back to the app and it's to be locked.
  /// What's on the screen stays covered until [shown].
  void onLock(void Function() lock) {
    if (!isSupported) return;
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'lock') lock();
    });
  }

  /// Has the phone mind [lock] from now on. The app is locked now if
  /// [isLocked].
  Future<void> set(AppLock lock, {required bool isLocked}) =>
      _channel.invokeMethod('set', {
        'after': lock.isOn ? lock.after.inMilliseconds : null,
        'hides': lock.hidesNotes,
        'isLocked': isLocked,
      });

  /// Has the user show it's them, as when they unlock the phone. [title] says
  /// what for.
  Future<PhoneLockAnswer> ask(String title) async =>
      PhoneLockAnswer.values.asNameMap()[await _channel.invokeMethod<String>(
        'ask',
        title,
      )] ??
      PhoneLockAnswer.cancelled;

  /// Whether the phone has a PIN, pattern or password.
  Future<bool> hasPhoneLock() async =>
      await _channel.invokeMethod<bool>('hasPhoneLock') ?? false;

  /// Tells the phone that the lock is on the screen instead of the app.
  Future<void> shown() => _channel.invokeMethod('shown');

  /// Goes out of the app, which stays open.
  Future<void> leave() => _channel.invokeMethod('leave');

  /// Opens where the user can set a PIN or a fingerprint for the phone.
  Future<void> openSettings() => _channel.invokeMethod('openSettings');
}
