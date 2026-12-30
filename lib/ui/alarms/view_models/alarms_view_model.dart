import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../data/repositories/planner_repository.dart';
import '../../../data/repositories/reminder_repository.dart';
import '../../../data/repositories/schedule_repository.dart';
import '../../../data/services/alarms.dart';
import '../../../domain/models/plan_item.dart';
import '../../../domain/models/reminder_preferences.dart';

/// How alarms sound, when they ring, what the phone lets them do, and ways to
/// change all that.
class AlarmsViewModel extends ChangeNotifier {
  AlarmsViewModel({
    required this._reminderRepository,
    required this._plannerRepository,
    required this._scheduleRepository,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final ReminderRepository _reminderRepository;
  final PlannerRepository _plannerRepository;
  final ScheduleRepository _scheduleRepository;
  final DateTime Function() _clock;

  AlarmState _state = const AlarmState();
  ReminderPreferences _preferences = const ReminderPreferences();
  Set<String> _quiet = const {};
  ({String title, DateTime at})? _silenced;
  bool _soundUnusable = false;
  Timer? _test;
  bool _isDisposed = false;

  /// What the phone said last; that all is well until it did.
  AlarmState get state => _state;

  /// When reminders ring.
  ReminderPreferences get preferences => _preferences;

  /// How many reminders still to come are only notifications.
  int get quietCount => _quiet.length;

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
    _preferences = await _reminderRepository.preferences();
    _findQuiet(await _plannerRepository.items());
    notifyListeners();
  });

  void _findQuiet(List<PlanItem> items) {
    final now = _clock();
    _quiet = {
      for (final item in items)
        if (!item.alarm && !item.done && item.nextReminder(now) != null)
          item.id,
    };
  }

  /// Has new reminders ring, or not. Those there are stay as they are.
  Future<void> setRing(bool on) => _try(() async {
    _preferences = _preferences.copyWith(ring: on);
    notifyListeners();
    await _reminderRepository.setPreferences(_preferences);
  });

  /// Has alarms ring in the middle of classes too, or not.
  Future<void> setRingInClass(bool on) => _try(() async {
    _preferences = _preferences.copyWith(ringInClass: on);
    notifyListeners();
    await _reminderRepository.setPreferences(_preferences);
    await _reminderRepository.syncPlanner(await _plannerRepository.items());
  });

  /// Has every reminder still to come ring.
  Future<void> ringAll() => _try(() async {
    await _scheduleRepository.makeRing(_quiet);
    final items = await _plannerRepository.items();
    _findQuiet(items);
    notifyListeners();
    await _reminderRepository.syncPlanner(items);
  });

  /// Opens the phone's settings if it doesn't ask about notifications any
  /// more, as after two times no.
  Future<void> allowNotifications() async {
    await _try(() => _reminderRepository.askToNotify(again: true));
    await refresh();
    if (!_state.canRing) await openSettings();
  }

  Future<void> allowExactTimes() => _try(_reminderRepository.askForExact);

  Future<void> allowFullScreen() => _try(_reminderRepository.askForFullScreen);

  /// Makes the phone's alarms louder.
  Future<void> turnUp() async {
    await _try(_reminderRepository.turnUpAlarms);
    await refresh();
  }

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
