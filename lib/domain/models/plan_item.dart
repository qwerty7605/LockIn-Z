import 'dart:math' as math;

import 'repeat.dart';

/// What a planner entry is. The app starts with Class, Exam, Due, Study,
/// Event and To-do; the user can rename, recolor, hide and reorder them,
/// and add kinds of their own. Two kinds are the same kind when their
/// [id]s are.
class PlanKind {
  const PlanKind({
    required this.id,
    required this.label,
    required this.color,
    this.canBeDone = false,
    this.isDeadline = false,
    this.hidden = false,
  });

  static const lesson = PlanKind(
    id: 'lesson',
    label: 'Class',
    color: 0xFF1E5BD8,
  );
  static const exam = PlanKind(
    id: 'exam',
    label: 'Exam',
    color: 0xFFD32F2F,
    isDeadline: true,
  );
  static const due = PlanKind(
    id: 'due',
    label: 'Due',
    color: 0xFFF57C00,
    canBeDone: true,
    isDeadline: true,
  );
  static const study = PlanKind(
    id: 'study',
    label: 'Study',
    color: 0xFF2E7D32,
    canBeDone: true,
  );
  static const event = PlanKind(id: 'event', label: 'Event', color: 0xFF7B1FA2);
  static const todo = PlanKind(
    id: 'todo',
    label: 'To-do',
    color: 0xFF546E7A,
    canBeDone: true,
  );

  /// The kinds the app starts with, in order. They can't be deleted, only
  /// hidden.
  static const builtIn = [lesson, exam, due, study, event, todo];

  /// How the IDs of kinds made for the phone's calendars start: one for
  /// each calendar, named and colored like it.
  static const phonePrefix = 'phone:';

  /// Whether this kind is one of the phone's calendars.
  bool get isFromPhone => id.startsWith(phonePrefix);

  /// At most this many kinds.
  static const maxKinds = 30;

  static const maxLabelLength = 30;

  /// Stays the same when the kind is renamed; [builtIn] kinds' IDs are the
  /// names they were stored by before they could be changed.
  final String id;
  final String label;

  /// 32-bit ARGB.
  final int color;

  /// Whether it's something to tick off when done.
  final bool canBeDone;

  /// Whether it's a deadline worth counting down to, in Coming up.
  final bool isDeadline;

  /// Not offered for new entries; entries already of this kind stay.
  final bool hidden;

  bool get isBuiltIn => builtIn.any((kind) => kind.id == id);

  /// The kind for an entry whose kind is no longer here, such as one
  /// restored without its kind.
  static PlanKind unknown(String id) =>
      PlanKind(id: id, label: 'Other', color: 0xFF616161);

  PlanKind copyWith({
    String? label,
    int? color,
    bool? canBeDone,
    bool? isDeadline,
    bool? hidden,
  }) => PlanKind(
    id: id,
    label: label ?? this.label,
    color: color ?? this.color,
    canBeDone: canBeDone ?? this.canBeDone,
    isDeadline: isDeadline ?? this.isDeadline,
    hidden: hidden ?? this.hidden,
  );

  /// Whether [other] looks and works the same, not just has the same ID.
  bool sameAs(PlanKind other) =>
      other.id == id &&
      other.label == label &&
      other.color == color &&
      other.canBeDone == canBeDone &&
      other.isDeadline == isDeadline &&
      other.hidden == hidden;

  Map<String, Object?> toJson() => {
    'id': id,
    'label': label,
    'color': color,
    if (canBeDone) 'done': true,
    if (isDeadline) 'deadline': true,
    if (hidden) 'hidden': true,
  };

  /// Reads [toJson]'s output; null for anything else.
  static PlanKind? fromJson(Object? json) {
    if (json
        case {
          'id': final String id,
          'label': final String label,
          'color': final int color,
        }
        when id.isNotEmpty) {
      final name = label.trim();
      return PlanKind(
        id: id,
        label: name.isEmpty
            ? 'Untitled'
            : name.substring(0, math.min(name.length, maxLabelLength)),
        color: color,
        canBeDone: json['done'] == true,
        isDeadline: json['deadline'] == true,
        hidden: json['hidden'] == true,
      );
    }
    return null;
  }

  /// The kinds in [json], a list of [toJson]'s outputs, with the built-in
  /// ones that are missing added at the end; the built-in ones alone for
  /// anything else.
  static List<PlanKind> listFromJson(Object? json) {
    final kinds = <PlanKind>[];
    if (json is List<Object?>) {
      for (final entry in json) {
        final kind = fromJson(entry);
        if (kind != null && !kinds.contains(kind)) kinds.add(kind);
      }
    }
    for (final kind in builtIn) {
      if (!kinds.contains(kind)) kinds.add(kind);
    }
    return kinds;
  }

  @override
  bool operator ==(Object other) => other is PlanKind && other.id == id;

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() => 'PlanKind($id, $label)';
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
    this.subjectId,
    required this.createdAt,
    required this.updatedAt,
  });

  /// Reminder choices, in minutes before the start.
  static const reminderChoices = [0, 10, 30, 60, 24 * 60];

  /// How the IDs of entries showing the phone's calendar events start.
  /// They're never saved; the phone keeps the events.
  static const phonePrefix = 'phone:';

  /// Whether this shows an event from the phone's calendar.
  bool get isFromPhone => id.startsWith(phonePrefix);

  /// The phone's ID for the event this shows, if it shows one.
  String? get phoneEventId {
    if (!isFromPhone) return null;
    final end = id.lastIndexOf(':');
    return end > phonePrefix.length
        ? id.substring(phonePrefix.length, end)
        : null;
  }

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

  /// The subject it's for, a `Subject.id`; null if none.
  final String? subjectId;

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
    Object? subjectId = _keep,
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
    subjectId: subjectId == _keep ? this.subjectId : subjectId as String?,
    createdAt: createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );

  static const _keep = Object();

  static DateTime _date(DateTime local) =>
      DateTime(local.year, local.month, local.day);
}
