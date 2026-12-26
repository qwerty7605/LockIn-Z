import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../domain/models/flashcard_reminder.dart';
import 'reminder_repository.dart';
import 'settings_repository.dart';
import 'study_repository.dart';

/// Keeps the phone's daily reminder of due flashcards in step with the
/// cards and with what the user asked for.
class FlashcardReminderRepository {
  FlashcardReminderRepository(
    this._study,
    this._settings,
    this._reminders, {
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final StudyRepository _study;
  final SettingsRepository _settings;
  final ReminderRepository _reminders;
  final DateTime Function() _clock;
  StreamSubscription<Object?>? _wishes;
  StreamSubscription<void>? _cards;
  Timer? _timer;

  /// Whether there's been a reminder since the app started, so there's
  /// something to keep in step.
  bool _isOn = false;

  /// How long after a change to the cards the reminders are set again. A
  /// review changes one every few seconds.
  static const delay = Duration(seconds: 5);

  /// Fires when [coming] may have changed because the cards did.
  Stream<void> get cardChanges => _study.cardChanges;

  /// The next reminders, soonest first, as they'd be set now.
  Future<List<CardsDue>> coming() async {
    final reminder =
        await _settings.flashcardReminder() ?? const FlashcardReminder();
    if (!reminder.on || !await _settings.spacedReview()) return const [];
    return reminder.coming(await _study.cardsDue(), _clock());
  }

  /// Sets the reminders again whenever the cards change, or what the user
  /// wants to be told.
  void startSyncing() {
    // The app has enough to do as it starts.
    var wait = delay;
    _wishes ??= _settings.watchFlashcardReminder().listen((reminder) {
      // Nothing was ever set, so the phone needn't be asked.
      if (reminder != null) {
        _isOn = reminder.on;
        _syncIn(wait);
      }
      wait = Duration.zero;
    });
    _cards ??= _study.cardChanges.listen((_) {
      if (_isOn) _syncIn(delay);
    });
  }

  void _syncIn(Duration wait) {
    _timer?.cancel();
    _timer = Timer(wait, () => unawaited(_sync()));
  }

  /// Sets the reminders again if they're on, as the phone may let them come
  /// on the minute now.
  void setAgain() {
    if (_isOn) _syncIn(Duration.zero);
  }

  /// Sets what's still to be set at once: the user leaves the app, and the
  /// phone may close it any time.
  Future<void> finish() async {
    final timer = _timer;
    if (timer == null || !timer.isActive) return;
    timer.cancel();
    await _sync();
  }

  Future<void> _sync() async {
    try {
      final now = _clock();
      final due = await _study.cardsDue();
      await _reminders.syncFlashcards(
        await coming(),
        anyDue: due.any((card) => !card.due.isAfter(now)),
      );
    } catch (error, stackTrace) {
      // They're set again with the next change, or when the app starts.
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stackTrace,
          library: 'flashcard reminder',
        ),
      );
    }
  }

  void dispose() {
    _timer?.cancel();
    unawaited(_wishes?.cancel());
    unawaited(_cards?.cancel());
  }
}
