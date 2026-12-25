import 'package:flutter/foundation.dart';

import '../../../data/repositories/reminder_repository.dart';
import '../../../domain/models/reminder_preferences.dart';

/// What the switch that makes a reminder ring says, and what the phone has
/// to allow for it.
class AlarmSwitchViewModel extends ChangeNotifier {
  AlarmSwitchViewModel({required this._reminderRepository});

  final ReminderRepository _reminderRepository;

  bool _ringsInClass = const ReminderPreferences().ringInClass;
  bool _isDisposed = false;

  /// Whether this device can ring at all.
  bool get isSupported => _reminderRepository.hasAlarms;

  /// Whether alarms ring in the middle of a class too.
  bool get ringsInClass => _ringsInClass;

  Future<void> load() => _try(() async {
    final rings = (await _reminderRepository.preferences()).ringInClass;
    if (_isDisposed || rings == _ringsInClass) return;
    _ringsInClass = rings;
    notifyListeners();
  });

  /// Asks the phone to show notifications, which alarms are stopped by.
  /// Returns whether to say what to do in its settings, the only place it
  /// asks whether alarms may ring on the minute. Unless [again], that's said
  /// once until the app starts again.
  Future<bool> askToRing({bool again = false}) async {
    var onTime = true;
    await _try(() async {
      await _reminderRepository.askToNotify(again: again);
      onTime = (await _reminderRepository.alarmState()).onTime;
    });
    if (onTime || !again && _reminderRepository.saidToAllowExact) return false;
    _reminderRepository.saidToAllowExact = true;
    return true;
  }

  /// Opens the setting for that.
  Future<void> allowExactTimes() => _try(_reminderRepository.askForExact);

  static Future<void> _try(Future<void> Function() action) async {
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
  void dispose() {
    _isDisposed = true;
    super.dispose();
  }
}
