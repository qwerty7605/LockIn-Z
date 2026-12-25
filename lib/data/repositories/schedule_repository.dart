import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../domain/models/class_schedule.dart';
import '../../domain/models/own_schedule_design.dart';
import '../../domain/models/plan_item.dart';
import '../../domain/models/repeat.dart';
import '../../domain/models/schedule_reading.dart';
import '../../domain/models/subject.dart';
import '../database/app_database.dart';
import '../services/text_scanner.dart';
import 'planner_repository.dart';
import 'subject_repository.dart';

/// Reads and writes the user's class schedules, kept as one setting, and the
/// designs they made for the pictures, kept as another; reads study loads
/// from photos; and puts classes in the planner.
class ScheduleRepository {
  ScheduleRepository(
    this._db, {
    TextScanner? scanner,
    this._uuid = const Uuid(),
  }) : _scanner = scanner ?? const MlKitTextScanner();

  final AppDatabase _db;
  final TextScanner _scanner;
  final Uuid _uuid;

  /// The setting the schedules are kept in.
  static const key = 'class_schedules';

  /// The setting the user's own designs are kept in.
  static const designsKey = 'schedule_designs';

  /// The most schedules kept, such as one a term.
  static const maxSchedules = 20;

  /// The schedules, newest first. Emits again when they change.
  Future<List<ClassSchedule>> schedules() async =>
      _schedulesFrom((await _row(key).getSingleOrNull())?.value);

  /// Saves [schedule]: a new one first if its ID is empty, otherwise the
  /// schedule with its ID. Classes without an ID get one. Returns it as
  /// saved.
  Future<ClassSchedule> save(ClassSchedule schedule) async {
    final schedules = await this.schedules();
    final saved = ClassSchedule(
      id: schedule.id.isEmpty ? _uuid.v7() : schedule.id,
      title: cleanText(schedule.title, ClassSchedule.maxTitleLength),
      classes: [
        for (final each in schedule.classes.take(ClassSchedule.maxClasses))
          each.copyWith(
            id: each.id.isEmpty ? _uuid.v7() : each.id,
            name: cleanText(each.name, ScheduleClass.maxNameLength),
            code: cleanText(each.code, ScheduleClass.maxCodeLength),
            teacher: cleanText(each.teacher, ScheduleClass.maxTeacherLength),
            meetings: [
              for (final meeting in each.meetings.take(
                ScheduleClass.maxMeetings,
              ))
                meeting.copyWith(
                  room: cleanText(meeting.room, ClassMeeting.maxRoomLength),
                ),
            ],
          ),
      ],
      look: schedule.look,
      plannerItemIds: schedule.plannerItemIds,
      firstDay: schedule.firstDay,
      lastDay: schedule.lastDay,
      remindBefore: schedule.remindBefore,
      alarm: schedule.alarm,
    );
    final index = schedules.indexWhere((each) => each.id == saved.id);
    if (index < 0) {
      if (schedules.length >= maxSchedules) {
        throw StateError('At most $maxSchedules schedules');
      }
      await _write([saved, ...schedules]);
    } else {
      await _write([...schedules]..[index] = saved);
    }
    return saved;
  }

  /// Deletes the schedule [id], and the planner entries made from it.
  Future<void> delete(String id) async {
    final schedules = await this.schedules();
    final schedule = schedules.where((each) => each.id == id).firstOrNull;
    if (schedule == null) return;
    await _db.transaction(() async {
      await _removeEntries(schedule);
      await _write([
        for (final each in schedules)
          if (each.id != id) each,
      ]);
    });
  }

  /// The classes in the photo of a study load at [path], read on the
  /// device.
  Future<List<ScheduleClass>> readPhoto(String path) async =>
      readScannedClasses(await _scanner.scan(path));

  /// Puts [schedule]'s classes in the planner, each time a class meets as
  /// an entry repeating every week from [firstDay] to [lastDay], with a
  /// reminder [remindBefore] it starts, an alarm if [alarm] says so. With
  /// [makeSubjects], each class is also a subject, one of the user's if it
  /// has the same name or code. What it put in before is taken out first.
  /// Returns the schedule as saved.
  Future<ClassSchedule> addToPlanner(
    ClassSchedule schedule, {
    required DateTime firstDay,
    required DateTime lastDay,
    Duration? remindBefore,
    bool alarm = false,
    bool makeSubjects = true,
  }) async {
    final planner = PlannerRepository(_db);
    final subjects = SubjectRepository(_db);
    final first = DateTime(firstDay.year, firstDay.month, firstDay.day);
    final last = DateTime(lastDay.year, lastDay.month, lastDay.day);
    if (last.isBefore(first)) {
      throw ArgumentError('The last day is before the first');
    }
    return _db.transaction(() async {
      await _removeEntries(schedule);
      final ids = <String>[];
      final known = [...await subjects.subjects()];
      for (final each in schedule.classes) {
        String? subjectId;
        if (makeSubjects && each.title.isNotEmpty) {
          final same = known.where((subject) => _sameSubject(subject, each));
          if (same.firstOrNull case final subject?) {
            subjectId = subject.id;
          } else if (known.length < Subject.maxSubjects) {
            final added = await subjects.save(
              Subject(
                id: '',
                name: each.title,
                color: each.color,
                code: each.code,
              ),
            );
            known.add(added);
            subjectId = added.id;
          }
        }
        for (final meeting in each.meetings) {
          if (!meeting.isComplete) continue;
          final day = _firstOn(first, meeting.weekdays);
          if (day.isAfter(last)) continue;
          final starts = DateTime(
            day.year,
            day.month,
            day.day,
            0,
            meeting.start,
          );
          final item = await planner.add(
            PlanItem(
              id: '',
              title: each.title.isEmpty ? 'Class' : each.title,
              kind: PlanKind.lesson,
              startsAt: starts.toUtc(),
              endsAt: DateTime(
                day.year,
                day.month,
                day.day,
                0,
                meeting.end,
              ).toUtc(),
              repeat: Repeat(
                every: RepeatEvery.week,
                weekdays: meeting.weekdays,
                until: last,
              ),
              note: [
                if (meeting.room.isNotEmpty) meeting.roomInWords,
                if (each.code.isNotEmpty) each.code,
                if (each.teacher.isNotEmpty) each.teacher,
              ].join(' · '),
              remindBefore: remindBefore,
              alarm: alarm,
              subjectId: subjectId,
              createdAt: DateTime.now().toUtc(),
              updatedAt: DateTime.now().toUtc(),
            ),
          );
          ids.add(item.id);
        }
      }
      return save(
        schedule.copyWith(
          plannerItemIds: ids,
          firstDay: first,
          lastDay: last,
          remindBefore: remindBefore,
          alarm: alarm,
        ),
      );
    });
  }

  /// Has the classes [schedule] put in the planner remind [remindBefore]
  /// they start, with an alarm if [alarm] says so. The rest of them stays
  /// as it is, also what the user changed. Returns the schedule as saved.
  Future<ClassSchedule> setReminder(
    ClassSchedule schedule, {
    required Duration? remindBefore,
    required bool alarm,
  }) => _db.transaction(() async {
    await (_db.update(
      _db.planItems,
    )..where((row) => row.id.isIn(schedule.plannerItemIds))).write(
      PlanItemsCompanion(
        remindBefore: Value(remindBefore?.inMinutes),
        alarm: Value(alarm),
        updatedAt: Value(DateTime.now().toUtc()),
      ),
    );
    return save(schedule.copyWith(remindBefore: remindBefore, alarm: alarm));
  });

  /// Has the reminders of the planner's entries [ids] be alarms, and with
  /// them those of the schedules that put the entries there.
  Future<void> makeRing(Set<String> ids) => _db.transaction(() async {
    final rings = PlanItemsCompanion(
      alarm: const Value(true),
      updatedAt: Value(DateTime.now().toUtc()),
    );
    for (final id in ids) {
      await (_db.update(
        _db.planItems,
      )..where((row) => row.id.equals(id))).write(rings);
    }
    for (final schedule in await schedules()) {
      if (schedule.remindBefore != null &&
          !schedule.alarm &&
          schedule.plannerItemIds.any(ids.contains)) {
        await save(schedule.copyWith(alarm: true));
      }
    }
  });

  /// Takes [schedule]'s classes out of the planner. Returns the schedule
  /// as saved.
  Future<ClassSchedule> removeFromPlanner(ClassSchedule schedule) =>
      _db.transaction(() async {
        await _removeEntries(schedule);
        return save(
          schedule.copyWith(
            plannerItemIds: const [],
            firstDay: null,
            lastDay: null,
            remindBefore: null,
            alarm: false,
          ),
        );
      });

  Future<void> _removeEntries(ClassSchedule schedule) async {
    if (schedule.plannerItemIds.isEmpty) return;
    await (_db.delete(
      _db.planItems,
    )..where((row) => row.id.isIn(schedule.plannerItemIds))).go();
  }

  static bool _sameSubject(Subject subject, ScheduleClass each) {
    String key(String text) =>
        text.toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
    return (each.name.isNotEmpty && key(subject.name) == key(each.name)) ||
        (each.code.isNotEmpty &&
            subject.code.isNotEmpty &&
            key(subject.code) == key(each.code));
  }

  /// The first day from [from] on one of [weekdays].
  static DateTime _firstOn(DateTime from, Set<int> weekdays) {
    var day = from;
    for (var i = 0; i < 7 && !weekdays.contains(day.weekday); i++) {
      day = DateTime(day.year, day.month, day.day + 1);
    }
    return day;
  }

  /// Every schedule, for backups.
  Future<List<Object?>> toJson() async => [
    for (final schedule in await schedules()) schedule.toJson(),
  ];

  /// Adds the schedules in a backup's [json], made by [toJson], that
  /// aren't here. Those here stay as they are.
  Future<void> restore(Object? json) async {
    if (json is! List<Object?>) return;
    final here = await schedules();
    final ids = {for (final schedule in here) schedule.id};
    final added = [
      for (final each in json)
        if (ClassSchedule.fromJson(each) case final schedule?
            when !ids.contains(schedule.id))
          schedule,
    ];
    if (added.isEmpty) return;
    await _write([...here, ...added].take(maxSchedules).toList());
  }

  /// The designs the user made, newest first.
  Future<List<OwnScheduleDesign>> designs() async =>
      _designsFrom(_listIn((await _row(designsKey).getSingleOrNull())?.value));

  /// Keeps [design] as one of the user's own, called [name]. Returns null if
  /// there are [OwnScheduleDesign.most] already.
  Future<OwnScheduleDesign?> addDesign(String name, ScheduleDesign design) =>
      _db.transaction(() async {
        final designs = await this.designs();
        if (designs.length >= OwnScheduleDesign.most) return null;
        final added = OwnScheduleDesign(
          id: _uuid.v7(),
          name: OwnScheduleDesign.cleanName(name),
          design: design,
        );
        await _writeDesigns([added, ...designs]);
        return added;
      });

  Future<void> renameDesign(String id, String name) => _db.transaction(
    () async => _writeDesigns([
      for (final each in await designs())
        each.id == id ? each.renamed(name) : each,
    ]),
  );

  Future<void> deleteDesign(String id) => _db.transaction(
    () async => _writeDesigns([
      for (final each in await designs())
        if (each.id != id) each,
    ]),
  );

  /// The user's own designs, for backups.
  Future<List<Object?>> designsToJson() async => [
    for (final each in await designs()) each.toJson(),
  ];

  /// Adds the designs in a backup's [json], made by [designsToJson], that
  /// aren't here. Those here stay as they are.
  Future<void> restoreDesigns(Object? json) => _db.transaction(() async {
    final here = await designs();
    final ids = {for (final each in here) each.id};
    final added = [
      for (final each in _designsFrom(json))
        if (!ids.contains(each.id)) each,
    ];
    if (added.isEmpty) return;
    await _writeDesigns(
      [...here, ...added].take(OwnScheduleDesign.most).toList(),
    );
  });

  static List<OwnScheduleDesign> _designsFrom(Object? json) {
    if (json is! List<Object?>) return const [];
    final seen = <String>{};
    return [
      for (final each in json)
        if (OwnScheduleDesign.fromJson(each) case final design?)
          if (seen.add(design.id)) design,
    ];
  }

  Future<void> _writeDesigns(List<OwnScheduleDesign> designs) =>
      _writeList(designsKey, [for (final each in designs) each.toJson()]);

  static List<ClassSchedule> _schedulesFrom(String? value) => [
    for (final each in _listIn(value)) ?ClassSchedule.fromJson(each),
  ];

  /// The JSON list in [value]; empty if there's none.
  static List<Object?> _listIn(String? value) {
    if (value == null) return const [];
    try {
      final json = jsonDecode(value);
      return json is List<Object?> ? json : const [];
    } on FormatException {
      return const [];
    }
  }

  SimpleSelectStatement<$SettingsTable, SettingRow> _row(String key) =>
      _db.select(_db.settings)..where((row) => row.key.equals(key));

  Future<void> _write(List<ClassSchedule> schedules) =>
      _writeList(key, [for (final schedule in schedules) schedule.toJson()]);

  Future<void> _writeList(String key, List<Object?> json) => _db
      .into(_db.settings)
      .insertOnConflictUpdate(SettingRow(key: key, value: jsonEncode(json)));
}
