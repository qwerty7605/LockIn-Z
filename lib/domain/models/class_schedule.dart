import 'package:flutter/foundation.dart';

import 'clean_text.dart';
import 'schedule_look.dart';

export 'clean_text.dart';
export 'schedule_look.dart';

/// When a class meets: on [weekdays] (1 for Monday to 7 for Sunday), from
/// [start] to [end], in minutes after midnight, in [room].
@immutable
class ClassMeeting {
  const ClassMeeting({
    required this.weekdays,
    required this.start,
    required this.end,
    this.room = '',
  });

  final Set<int> weekdays;
  final int start;
  final int end;
  final String room;

  static const maxRoomLength = 30;

  static final _placeName = RegExp(
    r'^(?:room|rm|lab|laboratory|gym|field|court|avr|library|hall|online)\b',
    caseSensitive: false,
  );

  /// [room] as it reads among other words: Room 204 for 204, but Lab 3 and
  /// Gym as they are.
  String get roomInWords =>
      room.isEmpty || _placeName.hasMatch(room) ? room : 'Room $room';

  /// Whether it can be shown: on a day, ending after it starts.
  bool get isComplete => weekdays.isNotEmpty && end > start;

  /// [weekdays] from Monday to Sunday.
  List<int> get days => weekdays.toList()..sort();

  /// The days this and [other] are on at the same time, from Monday to Sunday.
  /// One may start as the other ends, and either may have no time yet.
  List<int> daysSharedWith(ClassMeeting other) =>
      isComplete && other.isComplete && start < other.end && other.start < end
      ? (weekdays.intersection(other.weekdays).toList()..sort())
      : const [];

  ClassMeeting copyWith({
    Set<int>? weekdays,
    int? start,
    int? end,
    String? room,
  }) => ClassMeeting(
    weekdays: weekdays ?? this.weekdays,
    start: start ?? this.start,
    end: end ?? this.end,
    room: room ?? this.room,
  );

  Map<String, Object?> toJson() => {
    'days': days,
    'start': start,
    'end': end,
    if (room.isNotEmpty) 'room': room,
  };

  /// The meeting in [json], or null if it's damaged.
  static ClassMeeting? fromJson(Object? json) {
    if (json
        case {
          'days': final List<Object?> days,
          'start': final int start,
          'end': final int end,
        }
        when start >= 0 && end <= minutesInDay && start < end) {
      return ClassMeeting(
        weekdays: {
          for (final day in days)
            if (day is int && day >= 1 && day <= 7) day,
        },
        start: start,
        end: end,
        room: cleanText(json['room'], maxRoomLength),
      );
    }
    return null;
  }

  @override
  bool operator ==(Object other) =>
      other is ClassMeeting &&
      setEquals(other.weekdays, weekdays) &&
      other.start == start &&
      other.end == end &&
      other.room == room;

  @override
  int get hashCode =>
      Object.hash(Object.hashAllUnordered(weekdays), start, end, room);

  @override
  String toString() => 'ClassMeeting($days, $start-$end, $room)';
}

/// The minutes in a day, the latest a class can end.
const minutesInDay = 24 * 60;

/// A class on a schedule: its name, code and teacher, its color, and when
/// it meets.
@immutable
class ScheduleClass {
  const ScheduleClass({
    required this.id,
    required this.name,
    this.code = '',
    this.teacher = '',
    this.color = 0xFF1E5BD8,
    this.meetings = const [],
  });

  final String id;
  final String name;
  final String code;
  final String teacher;
  final int color;
  final List<ClassMeeting> meetings;

  static const maxNameLength = 60;
  static const maxCodeLength = 20;
  static const maxTeacherLength = 60;
  static const maxMeetings = 10;

  /// Its name, or its code if it has no name.
  String get title => name.isNotEmpty ? name : code;

  /// When any of [others] is on at the same time as this: which one, and when
  /// it meets, on only the days it's about. Of this one's own times too.
  List<(ScheduleClass, ClassMeeting)> clashesWith(
    Iterable<ScheduleClass> others,
  ) => [
    for (final (index, meeting) in meetings.indexed)
      for (final later in meetings.skip(index + 1))
        if (meeting.daysSharedWith(later) case final days when days.isNotEmpty)
          (this, later.copyWith(weekdays: {...days})),
    for (final other in others)
      if (other.id != id)
        for (final theirs in other.meetings)
          if ({
                for (final meeting in meetings)
                  ...meeting.daysSharedWith(theirs),
              }
              case final days when days.isNotEmpty)
            (other, theirs.copyWith(weekdays: days)),
  ];

  ScheduleClass copyWith({
    String? id,
    String? name,
    String? code,
    String? teacher,
    int? color,
    List<ClassMeeting>? meetings,
  }) => ScheduleClass(
    id: id ?? this.id,
    name: name ?? this.name,
    code: code ?? this.code,
    teacher: teacher ?? this.teacher,
    color: color ?? this.color,
    meetings: meetings ?? this.meetings,
  );

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    if (code.isNotEmpty) 'code': code,
    if (teacher.isNotEmpty) 'teacher': teacher,
    'color': color,
    'meetings': [for (final meeting in meetings) meeting.toJson()],
  };

  static ScheduleClass? fromJson(Object? json) {
    if (json case {'id': final String id, 'color': final int color}
        when id.isNotEmpty) {
      return ScheduleClass(
        id: id,
        name: cleanText(json['name'], maxNameLength),
        code: cleanText(json['code'], maxCodeLength),
        teacher: cleanText(json['teacher'], maxTeacherLength),
        color: color,
        meetings: [
          if (json['meetings'] case final List<Object?> meetings)
            for (final meeting in meetings.take(maxMeetings))
              ?ClassMeeting.fromJson(meeting),
        ],
      );
    }
    return null;
  }

  @override
  bool operator ==(Object other) =>
      other is ScheduleClass &&
      other.id == id &&
      other.name == name &&
      other.code == code &&
      other.teacher == teacher &&
      other.color == color &&
      listEquals(other.meetings, meetings);

  @override
  int get hashCode =>
      Object.hash(id, name, code, teacher, color, Object.hashAll(meetings));

  @override
  String toString() => 'ScheduleClass($code $name, $teacher, $meetings)';
}

/// A class schedule: its classes, how its picture looks, and the planner
/// entries made from it.
@immutable
class ClassSchedule {
  const ClassSchedule({
    required this.id,
    this.title = '',
    this.classes = const [],
    this.look = const ScheduleLook(),
    this.plannerItems = const {},
    this.firstDay,
    this.lastDay,
    this.remindBefore,
    this.alarm = false,
  });

  final String id;

  /// Such as "First semester" or "August 2026"; shown on its picture.
  final String title;
  final List<ScheduleClass> classes;
  final ScheduleLook look;

  /// The planner entries made from it, by the ID of their class, in the order
  /// of the times it meets, so they can follow it when it changes. Those of
  /// schedules from before the app kept their class are all under
  /// [unknownClass].
  final Map<String, List<String>> plannerItems;

  /// What [plannerItems] has the entries under whose class isn't known.
  static const unknownClass = '';

  /// The first and last days of classes and the reminder, picked when it
  /// went into the planner.
  final DateTime? firstDay;
  final DateTime? lastDay;
  final Duration? remindBefore;

  /// Whether the reminder is an alarm.
  final bool alarm;

  static const maxTitleLength = 60;
  static const maxClasses = 30;

  bool get isInPlanner => plannerItems.isNotEmpty;

  /// All the planner entries made from it.
  List<String> get plannerItemIds => [
    for (final ids in plannerItems.values) ...ids,
  ];

  /// Its meetings that can be shown, with their class.
  Iterable<(ScheduleClass, ClassMeeting)> get meetings sync* {
    for (final each in classes) {
      for (final meeting in each.meetings) {
        if (meeting.isComplete) yield (each, meeting);
      }
    }
  }

  /// The weekdays it shows: Monday to Friday, and Saturday and Sunday if
  /// a class meets on them.
  List<int> get days {
    final used = {for (final (_, meeting) in meetings) ...meeting.weekdays};
    return [
      for (var day = 1; day <= 7; day++)
        if (day <= 5 || used.contains(day)) day,
    ];
  }

  /// The hours it shows: from the hour the first class starts to the hour
  /// after the last one ends; 7 AM to 5 PM with no classes.
  (int, int) get hours {
    var first = minutesInDay;
    var last = 0;
    for (final (_, meeting) in meetings) {
      if (meeting.start < first) first = meeting.start;
      if (meeting.end > last) last = meeting.end;
    }
    if (last == 0) return (7, 17);
    return (first ~/ 60, ((last + 59) ~/ 60).clamp(first ~/ 60 + 1, 24));
  }

  ClassSchedule copyWith({
    String? title,
    List<ScheduleClass>? classes,
    ScheduleLook? look,
    Map<String, List<String>>? plannerItems,
    Object? firstDay = _keep,
    Object? lastDay = _keep,
    Object? remindBefore = _keep,
    bool? alarm,
  }) => ClassSchedule(
    id: id,
    title: title ?? this.title,
    classes: classes ?? this.classes,
    look: look ?? this.look,
    plannerItems: plannerItems ?? this.plannerItems,
    firstDay: firstDay == _keep ? this.firstDay : firstDay as DateTime?,
    lastDay: lastDay == _keep ? this.lastDay : lastDay as DateTime?,
    remindBefore: remindBefore == _keep
        ? this.remindBefore
        : remindBefore as Duration?,
    alarm: alarm ?? this.alarm,
  );

  static const _keep = Object();

  Map<String, Object?> toJson() => {
    'id': id,
    'title': title,
    'classes': [for (final each in classes) each.toJson()],
    'look': look.toJson(),
    if (plannerItems.isNotEmpty) 'planner': plannerItems,
    if (firstDay case final day?) 'firstDay': _dateKey(day),
    if (lastDay case final day?) 'lastDay': _dateKey(day),
    if (remindBefore case final before?) 'remind': before.inMinutes,
    if (alarm) 'alarm': true,
  };

  static String _dateKey(DateTime day) =>
      '${day.year.toString().padLeft(4, '0')}-'
      '${day.month.toString().padLeft(2, '0')}-'
      '${day.day.toString().padLeft(2, '0')}';

  static DateTime? _dateOf(Object? json) {
    final date = DateTime.tryParse(json is String ? json : '');
    return date == null ? null : DateTime(date.year, date.month, date.day);
  }

  static Map<String, List<String>> _plannerItemsFrom(
    Object? json,
    List<ScheduleClass> classes,
  ) {
    List<String> idsIn(Object? json, int most) => [
      if (json case final List<Object?> ids)
        for (final id in ids.take(most))
          if (id is String && id.isNotEmpty) id,
    ];
    if (json is Map<String, Object?>) {
      return {
        for (final id in [unknownClass, for (final each in classes) each.id])
          if (json.containsKey(id))
            id: idsIn(json[id], ScheduleClass.maxMeetings),
      };
    }
    // As it was before the app kept which class each is from.
    final ids = idsIn(json, maxClasses * ScheduleClass.maxMeetings);
    return {if (ids.isNotEmpty) unknownClass: ids};
  }

  static ClassSchedule? fromJson(Object? json) {
    if (json case {'id': final String id} when id.isNotEmpty) {
      final classes = [
        if (json['classes'] case final List<Object?> classes)
          for (final each in classes.take(maxClasses))
            ?ScheduleClass.fromJson(each),
      ];
      return ClassSchedule(
        id: id,
        title: cleanText(json['title'], maxTitleLength),
        classes: classes,
        look: ScheduleLook.fromJson(json['look']),
        plannerItems: _plannerItemsFrom(json['planner'], classes),
        firstDay: _dateOf(json['firstDay']),
        lastDay: _dateOf(json['lastDay']),
        remindBefore: switch (json['remind']) {
          final int minutes when minutes >= 0 && minutes <= 7 * 24 * 60 =>
            Duration(minutes: minutes),
          _ => null,
        },
        alarm: json['alarm'] == true,
      );
    }
    return null;
  }

  @override
  bool operator ==(Object other) =>
      other is ClassSchedule &&
      other.id == id &&
      other.title == title &&
      listEquals(other.classes, classes) &&
      other.look == look &&
      listEquals([...other.plannerItems.keys], [...plannerItems.keys]) &&
      listEquals(other.plannerItemIds, plannerItemIds) &&
      other.firstDay == firstDay &&
      other.lastDay == lastDay &&
      other.remindBefore == remindBefore &&
      other.alarm == alarm;

  @override
  int get hashCode => Object.hash(
    id,
    title,
    Object.hashAll(classes),
    look,
    Object.hashAll(plannerItemIds),
    firstDay,
    lastDay,
    remindBefore,
    alarm,
  );
}
