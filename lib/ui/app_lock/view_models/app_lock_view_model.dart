import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../data/repositories/settings_repository.dart';
import '../../../data/services/phone_lock.dart';
import '../../../domain/models/app_lock.dart';

/// The app's lock: whether the app is locked now, and how the user has it.
/// There's one for the whole app.
class AppLockViewModel extends ChangeNotifier {
  AppLockViewModel({
    required this._settingsRepository,
    this._phoneLock = const PhoneLock(),
    AppLock lock = const AppLock(),
  }) : _lock = lock,
       _isLocked = lock.isOn && _phoneLock.isSupported {
    _phoneLock.onLock(_comeBackLocked);
    if (_isLocked) unawaited(_try(_tellPhone));
  }

  final SettingsRepository _settingsRepository;
  final PhoneLock _phoneLock;

  AppLock _lock;
  bool _isLocked;
  bool _isAsking = false;
  bool _asksNext = true;
  bool _hasPhoneLock = true;
  bool _openedWithoutLock = false;
  bool _isDisposed = false;

  /// Whether the app can be locked on this phone.
  bool get isSupported => _phoneLock.isSupported;

  AppLock get lock => _lock;

  /// Whether the app is locked now, and shows nothing of the user's.
  bool get isLocked => _isLocked;

  /// Whether the phone is asking the user to show it's them.
  bool get isAsking => _isAsking;

  /// Whether the phone has a PIN, pattern or password, as far as is known.
  /// Without one the app can't be locked.
  bool get hasPhoneLock => _hasPhoneLock;

  /// Looks whether the phone has a lock of its own now.
  Future<void> checkPhone() =>
      _try(() async => _setHasPhoneLock(await _phoneLock.hasPhoneLock()));

  void _setHasPhoneLock(bool hasPhoneLock) {
    if (hasPhoneLock == _hasPhoneLock) return;
    _hasPhoneLock = hasPhoneLock;
    _notify();
  }

  /// Whether the app just opened without asking, as the phone has no PIN,
  /// pattern or password anymore. Only true once each time.
  bool takeOpenedWithoutLock() {
    final opened = _openedWithoutLock;
    _openedWithoutLock = false;
    return opened;
  }

  /// The user came back after being away for too long.
  void _comeBackLocked() {
    _isLocked = true;
    _asksNext = true;
    _notify();
  }

  /// The screen shows that the app is locked, or what's in it.
  Future<void> shown() async {
    if (_lock.isOn) await _try(_phoneLock.shown);
  }

  /// The app is in front of the user. Asks them to unlock it, if it's locked,
  /// but only once each time they come back: after that, there's a button.
  Future<void> cameInFront() async {
    if (!_isLocked || !_asksNext) return;
    _asksNext = false;
    await unlock();
  }

  /// Opens the app, once the user showed it's them.
  Future<void> unlock() async {
    if (!_isLocked) return;
    final answer = await _ask('Unlock LockIn Z');
    if (answer == PhoneLockAnswer.cancelled) return;
    // Without a lock on the phone there's nothing to ask for, and whoever
    // could take that away can open the phone too.
    _openedWithoutLock = answer == PhoneLockAnswer.noLock;
    _isLocked = false;
    _notify();
  }

  /// Goes out of the app, as Back does while it's locked.
  Future<void> leave() => _try(_phoneLock.leave);

  /// Turns the lock on or off, once the user showed it's them. Turning it on
  /// that way also shows that they'll get back in.
  Future<PhoneLockAnswer> setOn(bool isOn) => _change(
    _lock.copyWith(isOn: isOn),
    asks: isOn ? 'Lock LockIn Z' : 'Take the lock off LockIn Z',
  );

  /// Sets how long the user can be away. A longer time asks first, as
  /// whoever has the open app in their hands could leave it open for later.
  Future<PhoneLockAnswer> setAfter(Duration after) => _change(
    _lock.copyWith(after: after),
    asks: after > _lock.after ? 'Lock LockIn Z later' : null,
  );

  Future<PhoneLockAnswer> setHidesNotes(bool hides) =>
      _change(_lock.copyWith(hidesNotes: hides));

  /// Opens where the user can set a PIN or a fingerprint for the phone.
  Future<void> openPhoneSettings() => _try(_phoneLock.openSettings);

  /// Has the lock be as in [next], once the user showed it's them if [asks],
  /// which says what for.
  Future<PhoneLockAnswer> _change(AppLock next, {String? asks}) async {
    if (next == _lock) return PhoneLockAnswer.unlocked;
    if (asks != null) {
      final answer = await _ask(asks);
      // A phone without a lock can't lock the app, but it can stop doing it.
      final allowed =
          answer == PhoneLockAnswer.unlocked ||
          (answer == PhoneLockAnswer.noLock && !next.isOn);
      if (!allowed) return answer;
    }
    _lock = next;
    _notify();
    await _settingsRepository.setAppLock(next);
    await _try(_tellPhone);
    return PhoneLockAnswer.unlocked;
  }

  Future<PhoneLockAnswer> _ask(String title) async {
    if (_isAsking) return PhoneLockAnswer.cancelled;
    _isAsking = true;
    _notify();
    try {
      final answer = await _phoneLock.ask(title);
      if (answer != PhoneLockAnswer.cancelled) {
        _hasPhoneLock = answer != PhoneLockAnswer.noLock;
      }
      return answer;
    } catch (error, stackTrace) {
      _report(error, stackTrace);
      return PhoneLockAnswer.cancelled;
    } finally {
      _isAsking = false;
      _notify();
    }
  }

  Future<void> _tellPhone() => _phoneLock.set(_lock, isLocked: _isLocked);

  /// The phone may not do what it's asked, which mustn't keep the app from
  /// going on.
  Future<void> _try(Future<void> Function() ask) async {
    try {
      await ask();
    } catch (error, stackTrace) {
      _report(error, stackTrace);
    }
  }

  void _report(Object error, StackTrace stackTrace) => FlutterError.reportError(
    FlutterErrorDetails(
      exception: error,
      stack: stackTrace,
      library: 'app lock',
    ),
  );

  void _notify() {
    if (!_isDisposed) notifyListeners();
  }

  @override
  void dispose() {
    _isDisposed = true;
    super.dispose();
  }
}
