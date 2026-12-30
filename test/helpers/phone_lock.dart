import 'dart:async';

import 'package:lockin_z/data/services/phone_lock.dart';
import 'package:lockin_z/domain/models/app_lock.dart';

/// Stands in for the phone's own lock, and what the phone knows about when
/// the user left the app.
class FakePhoneLock implements PhoneLock {
  FakePhoneLock({
    this.isSupported = true,
    this.answer = PhoneLockAnswer.unlocked,
  });

  @override
  final bool isSupported;

  /// What comes of asking.
  PhoneLockAnswer answer;

  /// Has the user take their time to answer.
  Completer<PhoneLockAnswer>? waits;

  /// Whether the phone can't ask.
  bool fails = false;

  /// What the user was asked for.
  final asked = <String>[];

  /// How the lock was set, and whether the app was locked then.
  final settings = <(AppLock, bool)>[];

  /// How often the lock was on the screen, the app was left, and the phone's
  /// settings were opened.
  int timesShown = 0;
  int timesLeft = 0;
  int timesSettings = 0;

  void Function()? _lock;

  /// The user comes back after they were away for too long.
  void comeBack() => _lock!();

  @override
  void onLock(void Function() lock) => _lock = lock;

  @override
  Future<void> set(AppLock lock, {required bool isLocked}) async =>
      settings.add((lock, isLocked));

  @override
  Future<PhoneLockAnswer> ask(String title) async {
    asked.add(title);
    if (fails) throw StateError("The phone can't ask");
    return await waits?.future ?? answer;
  }

  @override
  Future<bool> hasPhoneLock() async => answer != PhoneLockAnswer.noLock;

  @override
  Future<void> shown() async => timesShown++;

  @override
  Future<void> leave() async => timesLeft++;

  @override
  Future<void> openSettings() async => timesSettings++;
}
