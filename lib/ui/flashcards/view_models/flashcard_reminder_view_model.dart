import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../data/repositories/flashcard_reminder_repository.dart';
import '../../../data/repositories/reminder_repository.dart';
import '../../../data/repositories/settings_repository.dart';
import '../../../domain/models/flashcard_reminder.dart';

/// Whether and when the user is reminded of due flashcards, and whether the
/// phone lets the app do so.
class FlashcardReminderViewModel extends ChangeNotifier {
  FlashcardReminderViewModel({
    required this._settingsRepository,
    required this._flashcardReminderRepository,
    required this._reminderRepository,
  }) {
    _changes = _settingsRepository.watchFlashcardReminder().listen((reminder) {
      _reminder = reminder ?? const FlashcardReminder();
      unawaited(refresh());
    });
    _cards = _flashcardReminderRepository.cardChanges.listen((_) => refresh());
  }

  final SettingsRepository _settingsRepository;
  final FlashcardReminderRepository _flashcardReminderRepository;
  final ReminderRepository _reminderRepository;
  late final StreamSubscription<Object?> _changes;
  late final StreamSubscription<void> _cards;
  bool _isDisposed = false;

  bool _isLoading = true;
  FlashcardReminder _reminder = const FlashcardReminder();
  bool _spacedReview = true;
  bool _mayNotify = true;
  bool _canBeExact = true;
  CardsDue? _next;

  /// Whether the user just tried to take away the last day.
  bool get needsDay => _needsDay;
  bool _needsDay = false;

  bool get isLoading => _isLoading;

  FlashcardReminder get reminder => _reminder;

  /// Whether cards come back on a schedule. Without it, none is ever due.
  bool get spacedReview => _spacedReview;

  /// Whether reminders are on, but the phone doesn't show them.
  bool get isBlocked => _reminder.on && _spacedReview && !_mayNotify;

  /// Whether it may come up to an hour late: phones save power that way,
  /// unless the user allows exact times.
  bool get mayBeLate => _reminder.on && _spacedReview && !_canBeExact;

  /// The reminder that comes next; null if no card is due by the next one.
  CardsDue? get next => _next;

  /// Asks the phone and counts the cards again.
  Future<void> refresh() => _try(() async {
    _spacedReview = await _settingsRepository.spacedReview();
    // The phone is only asked about what it's needed for.
    _mayNotify = !_reminder.on || await _reminderRepository.mayNotify();
    final exact = !_reminder.on || await _reminderRepository.canBeExact();
    if (exact && !_canBeExact) _flashcardReminderRepository.setAgain();
    _canBeExact = exact;
    _next = (await _flashcardReminderRepository.coming()).firstOrNull;
    _isLoading = false;
    notifyListeners();
  });

  Future<void> setOn(bool on) async {
    _needsDay = false;
    await _set(_reminder.copyWith(on: on));
    if (!on) return;
    await _try(() => _reminderRepository.askToNotify(again: true));
    await refresh();
  }

  Future<void> setMinute(int minute) =>
      _set(_reminder.copyWith(minute: minute));

  /// Has it come on [weekday] too, or not any more. One day always stays.
  Future<void> setWeekday(int weekday, bool on) async {
    final weekdays = {..._reminder.weekdays};
    on ? weekdays.add(weekday) : weekdays.remove(weekday);
    _needsDay = weekdays.isEmpty;
    if (_needsDay) {
      notifyListeners();
      return;
    }
    await _set(_reminder.copyWith(weekdays: weekdays));
  }

  /// Opens the phone's settings if it doesn't ask about notifications any
  /// more, as after two times no.
  Future<void> allowNotifications() async {
    await _try(() => _reminderRepository.askToNotify(again: true));
    await refresh();
    if (!_mayNotify) await _try(_reminderRepository.openSettings);
  }

  /// Opens the phone's setting for coming on the minute.
  Future<void> allowExactTimes() => _try(_reminderRepository.askForExact);

  Future<void> _set(FlashcardReminder reminder) => _try(() async {
    _reminder = reminder;
    notifyListeners();
    await _settingsRepository.setFlashcardReminder(reminder);
  });

  Future<void> _try(Future<void> Function() action) async {
    try {
      await action();
    } catch (error, stackTrace) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stackTrace,
          library: 'flashcard reminder',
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
    unawaited(_changes.cancel());
    unawaited(_cards.cancel());
    super.dispose();
  }
}
