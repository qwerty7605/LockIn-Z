import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../data/repositories/reminder_repository.dart';
import '../../../data/services/alarms.dart';

/// How alarms sound, what the phone lets them do, and ways to change both.
class AlarmsViewModel extends ChangeNotifier {
  AlarmsViewModel({required this._reminderRepository});

  final ReminderRepository _reminderRepository;

  AlarmState _state = const AlarmState();
  ({String title, DateTime at})? _silenced;
  bool _soundUnusable = false;
  Timer? _test;
  bool _isDisposed = false;

  /// Whether this device can ring at all.
  bool get isSupported => _reminderRepository.hasAlarms;

  /// What the phone said last; that all is well until it did.
  AlarmState get state => _state;

  /// The alarm that didn't ring, if one didn't since the user last looked.
  ({String title, DateTime at})? get silenced => _silenced;

  /// Whether the app may not open the sound the user just picked.
  bool get soundUnusable => _soundUnusable;

  /// Whether a test is about to ring.
  bool get isTesting => _test != null;

  /// Asks the phone, as its settings may have changed.
  Future<void> refresh() => _try(() async {
    _state = await _reminderRepository.alarmState();
    if (_state.silenced case final silenced?) {
      _silenced = silenced;
      // The user sees it now, with what to do about it.
      await _reminderRepository.forgetSilenced();
    }
    notifyListeners();
  });

  /// Asks the phone to show notifications, which are what rings. Returns
  /// whether alarms ring on the minute too: the phone asks about that in its
  /// settings, which [allowExactTimes] opens.
  Future<bool> askToRing() async {
    await _try(_reminderRepository.askToNotify);
    await refresh();
    return _state.onTime;
  }

  /// Opens the phone's settings if it doesn't ask about notifications any
  /// more, as after two times no.
  Future<void> allowNotifications() async {
    await askToRing();
    if (!_state.canRing) await openSettings();
  }

  Future<void> allowExactTimes() => _try(_reminderRepository.askForExact);

  Future<void> allowFullScreen() => _try(_reminderRepository.askForFullScreen);

  Future<void> openSettings() => _try(_reminderRepository.openSettings);

  Future<void> pickSound() => _try(() async {
    final pick = await _reminderRepository.pickAlarmSound();
    _soundUnusable = pick == SoundPick.unusable;
    await refresh();
  });

  /// Rings in [Alarms.testDelay], so there's time to close the app.
  Future<void> test() async {
    if (isTesting) return;
    _test = Timer(Alarms.testDelay, () {
      _test = null;
      notifyListeners();
    });
    notifyListeners();
    await _try(_reminderRepository.testAlarm);
  }

  Future<void> _try(Future<void> Function() action) async {
    try {
      await action();
    } catch (error, stackTrace) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stackTrace,
          library: 'alarms',
        ),
      );
    }
  }

  @override
  void notifyListeners() {
    // The phone can answer after the user went on.
    if (!_isDisposed) super.notifyListeners();
  }

  @override
  void dispose() {
    _isDisposed = true;
    _test?.cancel();
    super.dispose();
  }
}
