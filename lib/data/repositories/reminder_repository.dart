import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../domain/models/plan_item.dart';
import '../../domain/models/study_timer.dart';
import '../services/reminders.dart';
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

  static const _timerId = 1;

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
  /// earlier ones.
  Future<void> syncPlanner(List<PlanItem> items) async {
    final now = _clock();
    final wanted = <({DateTime at, PlanItem item, DateTime start})>[];
    for (final item in items) {
      final before = item.remindBefore;
      if (before == null || item.done) continue;
      for (final start in item.startsBetween(
        now.add(before),
        now.add(ahead).add(before),
      )) {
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
        title: '${reminder.item.kind.label}: ${reminder.item.title}',
        body: _when(reminder.item, reminder.start, reminder.at),
        at: reminder.at,
        channel: ReminderChannel.planner,
      );
    }
  }

  /// Tells the user when the running part of [timer] ends.
  Future<void> syncTimer(StudyTimer timer) async {
    final endsAt = timer.endsAt;
    if (endsAt == null || !endsAt.isAfter(_clock())) {
      await _reminders.cancel(_timerId);
      return;
    }
    final next = timer.nextPhase;
    await _reminders.schedule(
      id: _timerId,
      title: timer.phase == TimerPhase.focus ? 'Focus done' : 'Break over',
      body: timer.phase == TimerPhase.focus
          ? 'Time for a ${timer.lengthOf(next).inMinutes}-minute '
                '${next.label.toLowerCase()}.'
          : 'Ready to focus again?',
      at: endsAt,
      channel: ReminderChannel.studyTimer,
    );
  }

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
