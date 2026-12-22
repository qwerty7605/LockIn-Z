import 'repeat.dart';

/// What a planner entry is.
enum PlanKind {
  lesson('Class', 0xFF1E5BD8),
  exam('Exam', 0xFFD32F2F),
  due('Due', 0xFFF57C00),
  study('Study', 0xFF2E7D32),
  event('Event', 0xFF7B1FA2),
  todo('To-do', 0xFF546E7A);

  const PlanKind(this.label, this.color);

  final String label;
  final int color;

  /// Whether it's something to tick off when done.
  bool get canBeDone => this == due || this == todo || this == study;

  /// Whether it's a deadline worth counting down to.
  bool get isDeadline => this == exam || this == due;
}

/// An entry in the planner: a class, exam, due date, study session, event
/// or to-do, on a day, at a time or all day, maybe again and again.
class PlanItem {
  const PlanItem({
    required this.id,
    required this.title,
    required this.kind,
    required this.startsAt,
    this.endsAt,
    this.allDay = false,
    this.repeat,
    this.notebookId,
    this.done = false,
    this.note = '',
    this.remindBefore,
    required this.createdAt,
    required this.updatedAt,
  });

  /// Reminder choices, in minutes before the start.
  static const reminderChoices = [0, 10, 30, 60, 24 * 60];

  final String id;
  final String title;
  final PlanKind kind;

  /// The first (or only) time it starts; for all-day entries, the start of
  /// the day in local time.
  final DateTime startsAt;

  /// When the first one ends, if it has an end.
  final DateTime? endsAt;
  final bool allDay;

  /// When it happens again, like a class every week; null if it doesn't.
  final Repeat? repeat;

  /// Whether it happens more than once.
  bool get repeats => repeat != null;

  /// The notebook it's for, if any.
  final String? notebookId;

  /// Ticked off; only for entries that don't repeat.
  final bool done;
  final String note;

  /// How long before it starts to remind; null for no reminder.
  final Duration? remindBefore;

  final DateTime createdAt;
  final DateTime updatedAt;

  /// The local date it first happens.
  DateTime get firstDate => _date(startsAt.toLocal());

  /// Whether it happens on the local date of [day].
  bool occursOn(DateTime day) {
    final date = _date(day);
    final first = firstDate;
    if (date == first) return true;
    return repeat?.hits(first, date) ?? false;
  }

  /// When it starts on the local date of [day], which it occurs on.
  DateTime startOn(DateTime day) {
    final local = startsAt.toLocal();
    return DateTime(
      day.year,
      day.month,
      day.day,
      local.hour,
      local.minute,
    ).toUtc();
  }

  /// When it ends on the local date of [day], if it has an end.
  DateTime? endOn(DateTime day) {
    final end = endsAt;
    if (end == null) return null;
    return startOn(day).add(end.difference(startsAt));
  }

  /// The times it starts from [from] up to [to].
  Iterable<DateTime> startsBetween(DateTime from, DateTime to) sync* {
    final rule = repeat;
    if (rule == null) {
      if (!startsAt.isBefore(from) && startsAt.isBefore(to)) yield startsAt;
      return;
    }
    final first = firstDate;
    final last = rule.until;
    var day = _date(from.toLocal());
    if (day.isBefore(first)) day = first;
    for (var start = startOn(day); start.isBefore(to);) {
      if (last != null && day.isAfter(last)) return;
      if (!start.isBefore(from) && occursOn(day)) yield start;
      day = DateTime(day.year, day.month, day.day + 1);
      start = startOn(day);
    }
  }

  PlanItem copyWith({
    String? title,
    PlanKind? kind,
    DateTime? startsAt,
    Object? endsAt = _keep,
    bool? allDay,
    Object? repeat = _keep,
    Object? notebookId = _keep,
    bool? done,
    String? note,
    Object? remindBefore = _keep,
    DateTime? updatedAt,
  }) => PlanItem(
    id: id,
    title: title ?? this.title,
    kind: kind ?? this.kind,
    startsAt: startsAt ?? this.startsAt,
    endsAt: endsAt == _keep ? this.endsAt : endsAt as DateTime?,
    allDay: allDay ?? this.allDay,
    repeat: repeat == _keep ? this.repeat : repeat as Repeat?,
    notebookId: notebookId == _keep ? this.notebookId : notebookId as String?,
    done: done ?? this.done,
    note: note ?? this.note,
    remindBefore: remindBefore == _keep
        ? this.remindBefore
        : remindBefore as Duration?,
    createdAt: createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );

  static const _keep = Object();

  static DateTime _date(DateTime local) =>
      DateTime(local.year, local.month, local.day);
}
