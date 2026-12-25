import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../domain/models/class_times.dart';
import '../../domain/models/day_reminder.dart';
import '../../domain/models/days_off.dart';
import '../../domain/models/outside_text.dart';
import '../../domain/models/plan_item.dart';
import '../../domain/models/reminder_preferences.dart';
import '../../domain/models/study_timer.dart';
import '../services/alarms.dart';
import '../services/device_permissions.dart';
import '../services/reminders.dart';
import '../services/timer_sounds.dart';
import 'planner_repository.dart';
import 'schedule_repository.dart';
import 'settings_repository.dart';

/// Keeps the phone's reminders and alarms in step with the planner and the
/// study timer.
class ReminderRepository {
  ReminderRepository(
    this._reminders, {
    this._alarms,
    this._settings,
    this._permissions = const DevicePermissions(),
    DateTime Function()? clock,
  }) : _clock = clock ?? (() => DateTime.now().toUtc());

  final Reminders _reminders;

  /// Null where nothing rings: alarms are reminders there.
  final Alarms? _alarms;

  /// Where [preferences] are kept; null for the usual ones.
  final SettingsRepository? _settings;
  final DevicePermissions _permissions;
  final DateTime Function() _clock;

  /// How far ahead weekly entries get reminders; opening the planner moves
  /// it on.
  static const ahead = Duration(days: 56);

  /// At most this many planner reminders and alarms wait at once, well
  /// under what phones allow.
  static const maxPlanner = 120;

  /// The most of an entry's name an alarm shows, in characters.
  static const maxAlarmTitle = 100;

  /// The study timer's reminders use IDs from here: one for the part that
  /// runs, and one for each part that starts by itself after it.
  static const _firstTimerId = 1 << 19;
  static const _timerIds = StudyTimer.maxRounds * 2 + 1;

  /// The ID the study timer's reminder had before parts could start by
  /// themselves. Recording's notification has it too.
  static const _oldTimerId = 1;

  /// Planner reminders use IDs from here up.
  static const _firstPlannerId = 1 << 20;

  /// How the user wants to be reminded of what's in the planner.
  Future<ReminderPreferences> preferences() async =>
      await _settings?.reminderPreferences() ?? const ReminderPreferences();

  /// The same, and again when it changes.
  Stream<ReminderPreferences> watchPreferences() =>
      _settings?.watchReminderPreferences() ??
      Stream.value(const ReminderPreferences());

  /// Keeps [value]. [syncPlanner] has the alarms follow it.
  Future<void> setPreferences(ReminderPreferences value) async =>
      _settings?.setReminderPreferences(value);

  /// Whether the app has said since it started that the phone should let it
  /// ring to the minute, so it doesn't say it with every entry.
  bool saidToAllowExact = false;

  bool _askedToNotify = false;

  /// Asks to show notifications, the first time a reminder is set after the
  /// app starts. A phone asks two times at most, so who says no isn't asked
  /// again at once, unless it's what they want: [again].
  Future<void> askToNotify({bool again = false}) async {
    if (_askedToNotify && !again) return;
    _askedToNotify = true;
    await _reminders.askToNotify();
  }

  Future<bool> canBeExact() => _reminders.canBeExact();

  Future<void> askForExact() => _reminders.askForExact();

  /// Opens the app's page in the phone's settings, which says what it may do
  /// while it's closed.
  Future<void> openSettings() => _permissions.openSettings();

  /// Whether a reminder can be an alarm on this device.
  bool get hasAlarms => _alarms?.areSupported ?? false;

  /// How alarms sound, and what the phone lets them do.
  Future<AlarmState> alarmState() async =>
      hasAlarms ? await _alarms!.state() : const AlarmState();

  /// Rings once, in a few seconds, for the user to try it.
  Future<void> testAlarm() async => _alarms?.test();

  /// Has the user pick the alarms' sound from the phone's.
  Future<SoundPick> pickAlarmSound() async =>
      await _alarms?.pickSound() ?? SoundPick.none;

  /// Makes the phone's alarms easy to hear.
  Future<void> turnUpAlarms() async => _alarms?.turnUp();

  /// Asks to let an alarm fill the screen of a locked phone.
  Future<void> askForFullScreen() async => _alarms?.askForFullScreen();

  /// Forgets the alarm the phone kept from ringing, once the user knows.
  Future<void> forgetSilenced() async => _alarms?.forgetSilenced();

  /// Has the reminders made while alarms had to be asked for one by one ring
  /// too, the first time the app starts after that.
  Future<void> _ringOlder(
    PlannerRepository planner,
    ScheduleRepository schedules,
  ) async {
    final settings = _settings;
    if (settings == null || !hasAlarms) return;
    if (await settings.hasReminderPreferences()) return;
    await schedules.makeRing({
      for (final item in await planner.items())
        if (item.remindBefore != null && !item.alarm) item.id,
    });
    await settings.setReminderPreferences(const ReminderPreferences());
  }

  /// Sets the reminders and alarms of [planner]'s entries again, in the
  /// background: as the app starts, since only [ahead] of a repeating
  /// entry's are set at once, and with the entries a backup [restored].
  /// With [schedules], as the app starts, older reminders ring too.
  void moveOn(
    PlannerRepository planner, {
    ScheduleRepository? schedules,
    bool restored = false,
  }) => unawaited(
    Future(() async {
      try {
        if (schedules != null) await _ringOlder(planner, schedules);
        final items = await planner.items();
        // Leaves the phone's notifications alone when there's nothing to set.
        if (!restored && !items.any((item) => item.remindBefore != null)) {
          return;
        }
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

  /// Done when every [syncPlanner] asked for is.
  Future<void> _synced = Future.value();

  /// Sets the reminders and alarms of [items] still to come, replacing the
  /// planner's earlier ones. Classes on days off get none, and an alarm that
  /// would ring in the middle of a class is a reminder instead. Returns the
  /// alarms, soonest first.
  Future<List<Alarm>> syncPlanner(List<PlanItem> items) {
    // One after the other, so what's set last is for the newest entries.
    final done = _synced.then((_) => _syncPlanner(items));
    _synced = done.then<void>((_) {}, onError: (Object _) {});
    return done;
  }

  Future<List<Alarm>> _syncPlanner(List<PlanItem> items) async {
    final now = _clock();
    final daysOff = DaysOff(items);
    final wanted = [
      for (final item in items)
        if (!item.done)
          for (final (:at, :start) in item.remindersBetween(
            now,
            now.add(ahead),
          ))
            if (!daysOff.cancels(item, start.toLocal()))
              (at: at, item: item, start: start),
    ]..sort((a, b) => a.at.compareTo(b.at));
    final classes = (await preferences()).ringInClass
        ? null
        : ClassTimes(items, daysOff);
    final soonest = [
      for (final (:at, :item, :start) in wanted.take(maxPlanner))
        (
          at: at,
          item: item,
          start: start,
          rings:
              hasAlarms &&
              item.rings &&
              !(classes?.goOnAt(at, except: item) ?? false),
        ),
    ];
    final alarms = [
      for (final (:at, :item, :start, :rings) in soonest)
        if (rings)
          Alarm(
            at: at,
            title: _alarmTitle(item),
            starts: start,
            allDay: item.allDay,
          ),
    ];
    // First, and all at once, so none is lost if the app is closed now.
    if (hasAlarms) await _alarms!.set(alarms);
    for (final id in await _reminders.scheduledIds()) {
      if (id >= _firstPlannerId) await _reminders.cancel(id);
    }
    final reminders = soonest.where((reminder) => !reminder.rings);
    for (final (index, reminder) in reminders.indexed) {
      await _reminders.schedule(
        id: _firstPlannerId + index,
        title: reminder.item.titleWithKind(': '),
        body: _when(reminder.item, reminder.start, reminder.at),
        at: reminder.at,
        channel: ReminderChannel.planner,
      );
    }
    return alarms;
  }

  /// [item]'s kind and name on one line.
  static String _alarmTitle(PlanItem item) => firstPart(
    item.titleWithKind(': ').replaceAll(RegExp(r'\s+'), ' ').trim(),
    maxAlarmTitle,
  );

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
    if (item.allDay) {
      return switch (DayReminder.of(item.remindBefore!).days) {
        0 => 'Today',
        1 => 'Tomorrow',
        final days => 'In $days days',
      };
    }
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
