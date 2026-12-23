import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show StringCharacters;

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

  /// Whether it can be shown: on a day, ending after it starts.
  bool get isComplete => weekdays.isNotEmpty && end > start;

  /// [weekdays] from Monday to Sunday.
  List<int> get days => weekdays.toList()..sort();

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

/// [value] as one line of text, trimmed and at most [max] characters.
String cleanText(Object? value, int max) {
  if (value is! String) return '';
  final clean = value.replaceAll(RegExp(r'\s+'), ' ').trim();
  final characters = clean.characters;
  return characters.length <= max
      ? clean
      : characters.take(max).toString().trimRight();
}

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

/// How a schedule's picture looks.
enum ScheduleStyle {
  clean('Clean'),
  soft('Soft'),
  bold('Bold'),
  notebook('Notebook'),
  night('Night');

  const ScheduleStyle(this.label);

  final String label;
}

/// How a schedule's picture is laid out: a week of columns, or a list of
/// each day's classes.
enum ScheduleLayout {
  grid('Week'),
  list('By day');

  const ScheduleLayout(this.label);

  final String label;
}

/// A schedule picture's size, in pixels.
enum ScheduleSize {
  phone('Phone wallpaper', 1080, 2400),
  tablet('Tablet wallpaper', 2560, 1600),
  square('Square', 1440, 1440),
  paper('Paper (A4)', 3508, 2480);

  const ScheduleSize(this.label, this.width, this.height);

  final String label;
  final int width;
  final int height;
}

/// What a schedule's picture shows, and how.
@immutable
class ScheduleLook {
  const ScheduleLook({
    this.style = ScheduleStyle.clean,
    this.layout = ScheduleLayout.grid,
    this.size = ScheduleSize.phone,
    this.showRoom = true,
    this.showCode = false,
    this.showTeacher = false,
    this.twentyFourHour = false,
    this.clockSpace = true,
    this.showCredit = true,
  });

  final ScheduleStyle style;
  final ScheduleLayout layout;
  final ScheduleSize size;
  final bool showRoom;
  final bool showCode;
  final bool showTeacher;
  final bool twentyFourHour;

  /// Whether a phone wallpaper leaves room at the top for the lock
  /// screen's clock.
  final bool clockSpace;

  /// Whether a small "LockIn Z" shows in a corner.
  final bool showCredit;

  ScheduleLook copyWith({
    ScheduleStyle? style,
    ScheduleLayout? layout,
    ScheduleSize? size,
    bool? showRoom,
    bool? showCode,
    bool? showTeacher,
    bool? twentyFourHour,
    bool? clockSpace,
    bool? showCredit,
  }) => ScheduleLook(
    style: style ?? this.style,
    layout: layout ?? this.layout,
    size: size ?? this.size,
    showRoom: showRoom ?? this.showRoom,
    showCode: showCode ?? this.showCode,
    showTeacher: showTeacher ?? this.showTeacher,
    twentyFourHour: twentyFourHour ?? this.twentyFourHour,
    clockSpace: clockSpace ?? this.clockSpace,
    showCredit: showCredit ?? this.showCredit,
  );

  Map<String, Object?> toJson() => {
    'style': style.name,
    'layout': layout.name,
    'size': size.name,
    'room': showRoom,
    'code': showCode,
    'teacher': showTeacher,
    '24h': twentyFourHour,
    'clock': clockSpace,
    'credit': showCredit,
  };

  static ScheduleLook fromJson(Object? json) {
    if (json is! Map<String, Object?>) return const ScheduleLook();
    T named<T extends Enum>(List<T> values, Object? name, T fallback) =>
        values.where((value) => value.name == name).firstOrNull ?? fallback;
    bool flag(String key, bool fallback) =>
        json[key] is bool ? json[key]! as bool : fallback;
    return ScheduleLook(
      style: named(ScheduleStyle.values, json['style'], ScheduleStyle.clean),
      layout: named(ScheduleLayout.values, json['layout'], ScheduleLayout.grid),
      size: named(ScheduleSize.values, json['size'], ScheduleSize.phone),
      showRoom: flag('room', true),
      showCode: flag('code', false),
      showTeacher: flag('teacher', false),
      twentyFourHour: flag('24h', false),
      clockSpace: flag('clock', true),
      showCredit: flag('credit', true),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is ScheduleLook &&
      other.style == style &&
      other.layout == layout &&
      other.size == size &&
      other.showRoom == showRoom &&
      other.showCode == showCode &&
      other.showTeacher == showTeacher &&
      other.twentyFourHour == twentyFourHour &&
      other.clockSpace == clockSpace &&
      other.showCredit == showCredit;

  @override
  int get hashCode => Object.hash(
    style,
    layout,
    size,
    showRoom,
    showCode,
    showTeacher,
    twentyFourHour,
    clockSpace,
    showCredit,
  );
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
    this.plannerItemIds = const [],
    this.firstDay,
    this.lastDay,
    this.remindBefore,
    this.alarm = false,
  });

  final String id;

  /// Such as "First semester 2026–2027"; shown on its picture.
  final String title;
  final List<ScheduleClass> classes;
  final ScheduleLook look;

  /// The planner entries made from it, so they can be taken out again.
  final List<String> plannerItemIds;

  /// The first and last days of classes and the reminder, picked when it
  /// went into the planner.
  final DateTime? firstDay;
  final DateTime? lastDay;
  final Duration? remindBefore;

  /// Whether the reminder is an alarm.
  final bool alarm;

  static const maxTitleLength = 60;
  static const maxClasses = 30;

  bool get isInPlanner => plannerItemIds.isNotEmpty;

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
    List<String>? plannerItemIds,
    Object? firstDay = _keep,
    Object? lastDay = _keep,
    Object? remindBefore = _keep,
    bool? alarm,
  }) => ClassSchedule(
    id: id,
    title: title ?? this.title,
    classes: classes ?? this.classes,
    look: look ?? this.look,
    plannerItemIds: plannerItemIds ?? this.plannerItemIds,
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
    if (plannerItemIds.isNotEmpty) 'planner': plannerItemIds,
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

  static ClassSchedule? fromJson(Object? json) {
    if (json case {'id': final String id} when id.isNotEmpty) {
      return ClassSchedule(
        id: id,
        title: cleanText(json['title'], maxTitleLength),
        classes: [
          if (json['classes'] case final List<Object?> classes)
            for (final each in classes.take(maxClasses))
              ?ScheduleClass.fromJson(each),
        ],
        look: ScheduleLook.fromJson(json['look']),
        plannerItemIds: [
          if (json['planner'] case final List<Object?> ids)
            for (final id in ids)
              if (id is String && id.isNotEmpty) id,
        ],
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
