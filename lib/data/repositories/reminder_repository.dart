import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../domain/models/days_off.dart';
import '../../domain/models/plan_item.dart';
import '../../domain/models/study_timer.dart';
import '../services/reminders.dart';
import '../services/timer_sounds.dart';
import 'planner_repository.dart';

/// Keeps the phone's reminders in step with the planner and the study
/// timer.
class ReminderRepository {
  ReminderRepository(this._reminders, {DateTime Function()? clock})
    : _clock = clock ?? (() => DateTime.now().toUtc());

  final Reminders _reminders;
  final DateTime Function() _clock;

  /// How far ahead weekly entries get reminders; opening the planner moves
  /// it on.
  static const ahead = Duration(days: 56);

  /// At most this many planner reminders wait at once, well under what
  /// phones allow.
  static const maxPlanner = 120;

  /// The study timer's reminders use IDs from here: one for the part that
  /// runs, and one for each part that starts by itself after it.
  static const _firstTimerId = 1 << 19;
  static const _timerIds = StudyTimer.maxRounds * 2 + 1;

  /// The ID the study timer's reminder had before parts could start by
  /// themselves. Recording's notification has it too.
  static const _oldTimerId = 1;

  /// Planner reminders use IDs from here up.
  static const _firstPlannerId = 1 << 20;

  /// Asks to show notifications, the first time a reminder is set.
  Future<bool> askToNotify() => _reminders.askToNotify();

  Future<bool> canBeExact() => _reminders.canBeExact();

  Future<void> askForExact() => _reminders.askForExact();

  /// Sets the reminders of [planner]'s entries ahead again, in the
  /// background, since only [ahead] of a repeating entry's are set at once.
  void moveOn(PlannerRepository planner) => unawaited(
    Future(() async {
      try {
        final items = await planner.items();
        // Leaves the phone's notifications alone when there's nothing to set.
        if (!items.any((item) => item.remindBefore != null)) return;
        await syncPlanner(items);
      } catch (error, stackTrace) {
        // They're set again the next time the planner opens.
        FlutterError.reportError(
          FlutterErrorDetails(
            exception: error,
            stack: stackTrace,
            library: 'reminders',
          ),
        );
      }
    }),
  );

  /// Sets the reminders of [items] still to come, replacing the planner's
  /// earlier ones. Classes on days off get none.
  Future<void> syncPlanner(List<PlanItem> items) async {
    final now = _clock();
    final daysOff = DaysOff(items);
    final wanted = <({DateTime at, PlanItem item, DateTime start})>[];
    for (final item in items) {
      final before = item.remindBefore;
      if (before == null || item.done) continue;
      for (final start in item.startsBetween(
        now.add(before),
        now.add(ahead).add(before),
      )) {
        if (daysOff.cancels(item, start.toLocal())) continue;
        wanted.add((at: start.subtract(before), item: item, start: start));
      }
    }
    wanted.sort((a, b) => a.at.compareTo(b.at));
    for (final id in await _reminders.scheduledIds()) {
      if (id >= _firstPlannerId) await _reminders.cancel(id);
    }
    for (final (index, reminder) in wanted.take(maxPlanner).indexed) {
      await _reminders.schedule(
        id: _firstPlannerId + index,
        title: reminder.item.titleWithKind(': '),
        body: _when(reminder.item, reminder.start, reminder.at),
        at: reminder.at,
        channel: ReminderChannel.planner,
      );
    }
  }

  /// Tells the user when the running part of [timer] ends.
  /// Sets a reminder for when the timer's running part ends, and for each
  /// part that starts by itself after it, with the sound the user picked.
  Future<void> syncTimer(StudyTimer timer) async {
    final now = _clock();
    final parts = [
      for (final part in [timer, ...timer.comingParts])
        if (part.endsAt case final endsAt? when endsAt.isAfter(now)) part,
    ];
    final waiting = await _reminders.scheduledIds();
    if (waiting.contains(_oldTimerId)) await _reminders.cancel(_oldTimerId);
    final channel = _timerChannel(timer.alarm);
    for (var i = 0; i < _timerIds; i++) {
      final id = _firstTimerId + i;
      if (i < parts.length) {
        final part = parts[i];
        final (:title, :body) = _timerMessage(part);
        await _reminders.schedule(
          id: id,
          title: title,
          body: body,
          at: part.endsAt!,
          channel: channel,
        );
      } else if (i == 0 || waiting.contains(id)) {
        // The first one goes even once it has shown: the user moved on.
        await _reminders.cancel(id);
      }
    }
  }

  /// What the reminder says when [part] ends.
  static ({String title, String body}) _timerMessage(StudyTimer part) {
    final next = part.nextPhase;
    final goesOn = part.autoStart && part.phase != TimerPhase.longBreak;
    return switch (part.phase) {
      TimerPhase.focus => (
        title: 'Focus done',
        body: goesOn
            ? 'Your ${part.lengthOf(next).inMinutes}-minute '
                  '${next.label.toLowerCase()} has started.'
            : 'Time for a ${part.lengthOf(next).inMinutes}-minute '
                  '${next.label.toLowerCase()}.',
      ),
      TimerPhase.shortBreak => (
        title: 'Break over',
        body: goesOn
            ? 'Focus has started: ${part.focus.inMinutes} minutes.'
            : 'Ready to focus again?',
      ),
      TimerPhase.longBreak => (
        title: 'Long break over',
        body: 'Ready to focus again?',
      ),
    };
  }

  /// Where the study timer's reminders go, so they make [alarm]'s sound.
  static ReminderChannel _timerChannel(TimerAlarm alarm) => switch (alarm) {
    TimerAlarm.phone => ReminderChannel.studyTimer,
    TimerAlarm.silent => const ReminderChannel(
      'study_timer_silent',
      'Study timer, no sound',
      silent: true,
    ),
    _ => ReminderChannel(
      'study_timer_${alarm.name}',
      'Study timer, ${alarm.label.toLowerCase()}',
      sound: alarmFileName(alarm),
    ),
  };

  static String _when(PlanItem item, DateTime start, DateTime at) {
    if (item.allDay) return 'Today';
    final before = start.difference(at);
    if (before == Duration.zero) return 'Starting now';
    if (before.inDays >= 1) return 'Tomorrow at ${_time(start)}';
    if (before.inMinutes >= 60) {
      return 'In ${before.inHours} hour${before.inHours == 1 ? '' : 's'}, '
          'at ${_time(start)}';
    }
    return 'In ${before.inMinutes} minutes, at ${_time(start)}';
  }

  static String _time(DateTime time) {
    final local = time.toLocal();
    final hour = local.hour % 12 == 0 ? 12 : local.hour % 12;
    final minute = local.minute.toString().padLeft(2, '0');
    return '$hour:$minute ${local.hour < 12 ? 'AM' : 'PM'}';
  }
}
