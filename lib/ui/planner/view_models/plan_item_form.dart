import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../../../domain/models/class_schedule.dart' show minutesInDay;
import '../../../domain/models/day_reminder.dart';
import '../../../domain/models/plan_item.dart';
import '../../../domain/models/repeat.dart';
import '../../../domain/models/subject.dart';

/// What can be wrong with when something ends.
enum EndProblem {
  /// It ends when it starts.
  sameTime,

  /// It ends so long before it starts that it's no night's sleep over: AM and
  /// PM are likely mixed up.
  before,
}

/// What's picked in the form of a calendar entry, what's wrong with it, and
/// the entry it makes. Times of day are in minutes since midnight.
class PlanItemForm extends ChangeNotifier {
  /// For [item], or for a new entry on [day]. A new one starts at [start] and
  /// is of [kind] if they're given, is all day if [allDay] says so, and
  /// reminds [remindBefore] it starts if that's still to come. Reminders set
  /// here are alarms if [ring] says so.
  PlanItemForm({
    this.item,
    required DateTime day,
    int? start,
    PlanKind? kind,
    bool allDay = false,
    Duration? remindBefore,
    bool ring = false,
    required List<PlanKind> kinds,
    this.subjects = const [],
    Iterable<String> notebookIds = const [],
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now,
       _wantsAllDay = allDay,
       _usualReminder = remindBefore,
       _kinds = kinds {
    final item = this.item;
    _kind =
        item?.kind ??
        (kinds.contains(kind) ? kind : null) ??
        (kinds.contains(PlanKind.study)
            ? PlanKind.study
            : kinds.firstOrNull ?? PlanKind.study);
    if (item != null) {
      _date = item.firstDate;
      final start = item.startsAt.toLocal();
      final end = item.endsAt?.toLocal();
      // What lasts all day has no times to go back to.
      _start = item.allDay ? _usualStart : start.hour * 60 + start.minute;
      _end = item.allDay
          ? _usualStart + _usualLength
          : end == null
          ? null
          : end.hour * 60 + end.minute;
    } else {
      _date = DateTime(day.year, day.month, day.day);
      final now = _clock().toLocal();
      final isToday = _date == DateTime(now.year, now.month, now.day);
      _start = start ?? (isToday ? _soon(now) : _usualStart);
      _end = (_start + _usualLength) % minutesInDay;
    }
    _allDay = item?.allDay ?? (allDay || _kind.isDayOff);
    _repeat = item?.repeat;
    // Not one that's gone.
    _notebookId = notebookIds.contains(item?.notebookId)
        ? item?.notebookId
        : null;
    _subjectId = subjects.any((subject) => subject.id == item?.subjectId)
        ? item?.subjectId
        : null;
    _alarm = item?.remindBefore == null ? ring : item!.alarm;
    _remindBefore = item != null
        ? item.remindBefore
        : remindBefore == null
        ? null
        : closestReminder(remindBefore);
  }

  static const _usualStart = 9 * 60;
  static const _usualLength = 60;

  /// The longest something may go on after midnight. Whoever picks AM for PM
  /// ends up with more than this for anything shorter than half a day.
  static const longestNight = 12 * 60;

  /// The entry that's changed; null for a new one.
  final PlanItem? item;

  /// The subjects it can be for.
  final List<Subject> subjects;
  final DateTime Function() _clock;
  final bool _wantsAllDay;
  final Duration? _usualReminder;
  List<PlanKind> _kinds;
  late PlanKind _kind;
  late DateTime _date;
  late bool _allDay;

  /// Whether the user switched [allDay] themselves.
  bool _allDayPicked = false;
  late int _start;
  int? _end;
  Repeat? _repeat;
  String? _notebookId;
  String? _subjectId;
  Duration? _remindBefore;
  late bool _alarm;

  /// The time of day soon after [now]: the next whole hour, or in the last
  /// hour of the day some minutes from now, as midnight is another day.
  static int _soon(DateTime now) => now.hour < 23
      ? (now.hour + 1) * 60
      : math.min(23 * 60 + (now.minute ~/ 5 + 1) * 5, minutesInDay - 1);

  DateTime get now => _clock();

  /// The kinds to pick from. A hidden one is there for an entry that has it.
  List<PlanKind> get kinds => [..._kinds, if (!_kinds.contains(_kind)) _kind];
  PlanKind get kind => _kind;
  DateTime get date => _date;
  bool get allDay => _allDay;

  /// When it starts, if it isn't all day.
  int get start => _start;

  /// When it ends; null if it has no end.
  int? get end => _end;
  Repeat? get repeat => _repeat;
  String? get notebookId => _notebookId;
  String? get subjectId => _subjectId;

  /// All that's picked, to tell whether any of it was changed.
  Object get picks => (
    _kind,
    _date,
    _allDay,
    _start,
    _end,
    _repeat,
    _notebookId,
    _subjectId,
    _remindBefore,
    _alarm,
  );

  /// How long before it starts it reminds; null for no reminder.
  Duration? get remindBefore => _remindBefore;

  /// Whether the reminder is an alarm, or would be if there were one.
  bool get alarm => _alarm;

  void pickKind(PlanKind kind) {
    _kind = kind;
    // A day off is for the whole day, unless the user says otherwise.
    if (item == null && !_allDayPicked) {
      _setAllDay(_wantsAllDay || kind.isDayOff);
    }
    notifyListeners();
  }

  /// Takes [kinds], all of them, as the user has just changed them.
  void setKinds(List<PlanKind> kinds) {
    _kinds = [
      for (final kind in kinds)
        if (!kind.hidden) kind,
    ];
    // The one picked, as it is now.
    _kind = kinds.firstWhere(
      (kind) => kind == _kind,
      orElse: () => _kinds.firstOrNull ?? PlanKind.event,
    );
    notifyListeners();
  }

  void setAllDay(bool allDay) {
    _allDayPicked = true;
    _setAllDay(allDay);
    notifyListeners();
  }

  /// Reminders of a whole day come at a time of day, not some minutes before
  /// midnight, so one there is starts over.
  void _setAllDay(bool allDay) {
    if (allDay == _allDay) return;
    _allDay = allDay;
    if (_remindBefore == null) return;
    final usual = allDay
        ? const DayReminder(0).before
        : _usualReminder ?? PlanItem.firstAlarmBefore;
    _remindBefore = closestReminder(usual) ?? usual;
  }

  void pickDate(DateTime date) {
    // A week on the old date's weekday alone moves to the new one's.
    if (_repeat case final repeat?
        when repeat.weekdays.length == 1 &&
            repeat.weekdays.single == _date.weekday) {
      _repeat = repeat.copyWith(weekdays: {date.weekday});
    }
    // Days off in a row stay as many.
    if (lastDay case final last?) {
      final days = DateTime.utc(
        last.year,
        last.month,
        last.day,
      ).difference(DateTime.utc(_date.year, _date.month, _date.day)).inDays;
      _repeat = _repeat?.copyWith(
        until: DateTime(date.year, date.month, date.day + days),
      );
    }
    _date = date;
    notifyListeners();
  }

  /// Has it start at [minute], and last as long as it did.
  void pickStart(int minute) {
    if (_end case final end? when endProblem == null) {
      _end = (end - _start + minute) % minutesInDay;
    }
    _start = minute;
    notifyListeners();
  }

  void pickEnd(int? minute) {
    _end = minute;
    notifyListeners();
  }

  /// The last day of a day off that lasts more days; null when it's one day,
  /// or repeats in another way.
  DateTime? get lastDay => switch (_repeat) {
    Repeat(every: RepeatEvery.day, interval: 1, :final until?)
        when _kind.isDayOff && _allDay =>
      until,
    _ => null,
  };

  void pickLastDay(DateTime? last) {
    _repeat = last != null && last.isAfter(_date)
        ? Repeat(every: RepeatEvery.day, until: last)
        : null;
    notifyListeners();
  }

  void pickEvery(RepeatEvery? every) {
    final weekdays = every == RepeatEvery.week ? {_date.weekday} : <int>{};
    _repeat = every == null
        ? null
        : _repeat?.copyWith(every: every, weekdays: weekdays) ??
              Repeat(every: every, weekdays: weekdays);
    notifyListeners();
  }

  void pickInterval(int interval) {
    _repeat = _repeat?.copyWith(interval: interval);
    notifyListeners();
  }

  /// Turns [day] of the week on or off. At least one stays on.
  void toggleWeekday(int day) {
    final repeat = _repeat;
    if (repeat == null) return;
    final days = {...repeat.daysOfWeek(_date)};
    if (!days.remove(day)) days.add(day);
    if (days.isEmpty) return;
    _repeat = repeat.copyWith(weekdays: days);
    notifyListeners();
  }

  void pickUntil(DateTime? until) {
    _repeat = _repeat?.copyWith(until: until);
    notifyListeners();
  }

  void pickNotebook(String? id) {
    _notebookId = id;
    notifyListeners();
  }

  void pickSubject(String? id) {
    _subjectId = id;
    notifyListeners();
  }

  void pickReminder(Duration? before, {required bool alarm}) {
    _remindBefore = before;
    _alarm = alarm;
    notifyListeners();
  }

  /// The day it first happens: a week without the date picked starts on the
  /// next day it has.
  DateTime get firstDate {
    var date = _date;
    if (_repeat case Repeat(every: RepeatEvery.week, :final weekdays)
        when weekdays.isNotEmpty) {
      while (!weekdays.contains(date.weekday)) {
        date = DateTime(date.year, date.month, date.day + 1);
      }
    }
    return date;
  }

  /// What's wrong with when it ends; null if nothing is.
  EndProblem? get endProblem {
    final end = _end;
    if (_allDay || end == null || end > _start) return null;
    if (end == _start) return EndProblem.sameTime;
    return end + minutesInDay - _start > longestNight
        ? EndProblem.before
        : null;
  }

  /// Whether it goes on after midnight.
  bool get endsNextDay {
    final end = _end;
    return !_allDay && end != null && end < _start && endProblem == null;
  }

  /// Whether it would stop repeating before it first happens.
  bool get stopsBeforeStart => _repeat?.until?.isBefore(firstDate) ?? false;

  /// Whether it can be saved as it is.
  bool get canSave => endProblem == null && !stopsBeforeStart;

  /// The entry as the form has it, with [title] and [note]. Without a title
  /// it's called what its subject or kind is.
  PlanItem entered({String title = '', String note = ''}) {
    final date = firstDate;
    DateTime at(int minute, {int days = 0}) =>
        DateTime(date.year, date.month, date.day + days, 0, minute).toUtc();
    final startsAt = at(_allDay ? 0 : _start);
    final end = _end;
    final now = _clock().toUtc();
    final base =
        item ??
        PlanItem(
          id: '',
          title: '',
          kind: _kind,
          startsAt: startsAt,
          createdAt: now,
          updatedAt: now,
        );
    final remindBefore = _kind.isDayOff ? null : _remindBefore;
    return base.copyWith(
      title: title.trim().isEmpty ? _nameless : title,
      kind: _kind,
      startsAt: startsAt,
      endsAt: _allDay || end == null || endProblem != null
          ? null
          : at(end, days: endsNextDay ? 1 : 0),
      allDay: _allDay,
      repeat: _repeat,
      notebookId: _kind.isDayOff ? null : _notebookId,
      subjectId: _subjectId,
      // Repeating entries aren't ticked off.
      done: _repeat != null ? false : null,
      note: note,
      remindBefore: remindBefore,
      alarm: _alarm && remindBefore != null,
    );
  }

  String get _nameless => _kind.isDayOff
      ? _kind.label
      : subjects
                .where((subject) => subject.id == _subjectId)
                .firstOrNull
                ?.name ??
            _kind.label;

  /// When it reminds next; null if it doesn't, or not any more.
  DateTime? get nextReminder {
    final entry = entered();
    return entry.done ? null : entry.nextReminder(_clock().toUtc());
  }

  /// When the reminder picked would have come, if its time has passed: it
  /// never comes. Null when it still does, there's none, or it isn't news, as
  /// for an old entry that keeps its time.
  DateTime? get lateReminder {
    final entry = entered();
    if (entry.remindBefore == null || entry.done || nextReminder != null) {
      return null;
    }
    if (item case final before?
        when before.startsAt == entry.startsAt &&
            before.allDay == entry.allDay &&
            before.repeat == entry.repeat &&
            before.remindBefore == entry.remindBefore &&
            before.done == entry.done) {
      return null;
    }
    return entry.remindsAt(entry.startsAt);
  }

  /// Whether a reminder can still come: not for what has started already and
  /// doesn't happen again.
  bool get canRemind =>
      reminderInTime(_allDay ? const DayReminder(0).before : Duration.zero) !=
      null;

  /// [before], if a reminder then is still to come. For what lasts all day,
  /// whose reminders come at a time of day, otherwise soon on the same day.
  /// Null when it's too late.
  Duration? reminderInTime(Duration before) {
    if (_repeat case Repeat(until: null)) return before;
    final now = _clock();
    final entry = entered();
    bool comes(Duration before) =>
        entry.copyWith(remindBefore: before).nextReminder(now.toUtc()) != null;
    if (comes(before)) return before;
    if (!_allDay) return null;
    final soon = DayReminder.of(before)
        .copyWith(minute: _soon(now.toLocal()))
        .before;
    return comes(soon) ? soon : null;
  }

  /// [before], or the longest one below it that's still in time; null when
  /// it's too late for any.
  Duration? closestReminder(Duration before) {
    if (reminderInTime(before) case final before?) return before;
    if (_allDay) return reminderInTime(const DayReminder(0).before);
    for (final minutes in PlanItem.reminderChoices.reversed) {
      final shorter = Duration(minutes: minutes);
      if (shorter < before && reminderInTime(shorter) != null) return shorter;
    }
    return null;
  }
}
