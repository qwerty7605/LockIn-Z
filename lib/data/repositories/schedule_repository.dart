import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart' show listEquals, setEquals;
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
  /// schedule with its ID. Classes without an ID get one. When they're in the
  /// planner, their entries follow what changed in them. Returns it as saved.
  Future<ClassSchedule> save(ClassSchedule schedule) =>
      _db.transaction(() async {
        final cleaned = _cleaned(schedule);
        final before = await _schedule(cleaned.id);
        if (before == null) return _put(cleaned);
        // What the planner has of it changes only here, so what's kept here
        // is the latest.
        final after = cleaned.copyWith(
          plannerItems: before.plannerItems,
          firstDay: before.firstDay,
          lastDay: before.lastDay,
          remindBefore: before.remindBefore,
          alarm: before.alarm,
        );
        return _put(
          before.isInPlanner && !listEquals(before.classes, after.classes)
              ? await _entriesFollow(before, after)
              : after,
        );
      });

  /// [schedule] with no words that are too long, and an ID for each part.
  ClassSchedule _cleaned(ClassSchedule schedule) => ClassSchedule(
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
            for (final meeting in each.meetings.take(ScheduleClass.maxMeetings))
              meeting.copyWith(
                room: cleanText(meeting.room, ClassMeeting.maxRoomLength),
              ),
          ],
        ),
    ],
    look: schedule.look,
    plannerItems: schedule.plannerItems,
    firstDay: schedule.firstDay,
    lastDay: schedule.lastDay,
    remindBefore: schedule.remindBefore,
    alarm: schedule.alarm,
  );

  /// The schedule [id] as it's saved, if it is.
  Future<ClassSchedule?> _schedule(String id) async =>
      (await schedules()).where((each) => each.id == id).firstOrNull;

  /// Writes [schedule] as it is, in the place it has or as the newest.
  Future<ClassSchedule> _put(ClassSchedule schedule) async {
    final schedules = await this.schedules();
    final index = schedules.indexWhere((each) => each.id == schedule.id);
    if (index < 0) {
      if (schedules.length >= maxSchedules) {
        throw StateError('At most $maxSchedules schedules');
      }
      await _write([schedule, ...schedules]);
    } else {
      await _write([...schedules]..[index] = schedule);
    }
    return schedule;
  }

  /// Deletes the schedule [id], and the planner entries made from it.
  Future<void> delete(String id) async {
    final schedules = await this.schedules();
    final schedule = schedules.where((each) => each.id == id).firstOrNull;
    if (schedule == null) return;
    await _db.transaction(() async {
      await _deleteEntries(schedule.plannerItemIds);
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
  /// has the same name or code. Entries it has there already change to that,
  /// and keep what the user changed in them otherwise. Returns the schedule
  /// as saved.
  Future<ClassSchedule> addToPlanner(
    ClassSchedule schedule, {
    required DateTime firstDay,
    required DateTime lastDay,
    Duration? remindBefore,
    bool alarm = false,
    bool makeSubjects = true,
  }) async {
    final first = DateTime(firstDay.year, firstDay.month, firstDay.day);
    final last = DateTime(lastDay.year, lastDay.month, lastDay.day);
    if (last.isBefore(first)) {
      throw ArgumentError('The last day is before the first');
    }
    return _db.transaction(() async {
      final cleaned = _cleaned(schedule);
      final before = await _schedule(cleaned.id) ?? cleaned;
      return _put(
        await _entriesFollow(
          before,
          cleaned.copyWith(
            firstDay: first,
            lastDay: last,
            remindBefore: remindBefore,
            alarm: alarm,
          ),
          makeSubjects: makeSubjects,
        ),
      );
    });
  }

  /// Has the planner's entries of [before]'s classes follow [after]'s: what's
  /// different in a class, or in the days and the reminder, changes in its
  /// entries, and the rest of them stays, also what the user changed there.
  /// Classes that are new get entries, and entries whose class or time is gone
  /// go too.
  ///
  /// Their classes are subjects if [makeSubjects] says so; if it's null, those
  /// of entries that have one, and new ones when others do. Returns [after]
  /// with its entries.
  Future<ClassSchedule> _entriesFollow(
    ClassSchedule before,
    ClassSchedule after, {
    bool? makeSubjects,
  }) async {
    final (first, last) = (after.firstDay, after.lastDay);
    if (first == null || last == null) return after;
    final planner = PlannerRepository(_db);
    final gone = before.plannerItemIds.toSet();
    final items = {
      for (final item in await planner.items())
        if (gone.contains(item.id)) item.id: item,
    };
    final subjects = _ClassSubjects(SubjectRepository(_db));
    final forNew =
        makeSubjects ??
        (items.isEmpty || items.values.any((item) => item.subjectId != null));
    final was = {for (final each in before.classes) each.id: each};
    final sameDays =
        before.firstDay == first &&
        before.lastDay == last &&
        before.remindBefore == after.remindBefore &&
        before.alarm == after.alarm &&
        makeSubjects == null;

    final entries = <String, List<String>>{};
    for (final each in after.classes) {
      final old = was[each.id];
      final ids = before.plannerItems[each.id];
      if (ids != null && sameDays && old == each) {
        entries[each.id] = ids;
        gone.removeAll(ids);
        continue;
      }
      final had = _had(before, old, items, gone);
      final now = _shown(after, each);
      // Times that stay keep their entries, and the others get what's left.
      final matches = [
        for (final meeting in now)
          switch (had.indexWhere((entry) => entry.$1 == meeting)) {
            -1 => null,
            final index => had.removeAt(index),
          },
      ];
      final renamed = old?.name != each.name || old?.code != each.code;
      final kept = <String>[];
      for (final (index, meeting) in now.indexed) {
        final match = matches[index] ?? (had.isEmpty ? null : had.removeAt(0));
        if (match == null) {
          final added = await planner.add(
            _entry(
              after,
              each,
              meeting,
            ).copyWith(subjectId: forNew ? await subjects.of(each) : null),
          );
          kept.add(added.id);
          continue;
        }
        final (meant, item) = match;
        final changed = _changed(
          item,
          from: old == null || meant == null
              ? null
              : _entry(before, old, meant),
          to: _entry(after, each, meeting),
        );
        final wantsSubject = makeSubjects ?? item.subjectId != null;
        await planner.update(
          changed.copyWith(
            subjectId: !wantsSubject
                ? null
                : item.subjectId == null || renamed
                ? await subjects.of(each)
                : item.subjectId,
          ),
        );
        kept.add(item.id);
      }
      entries[each.id] = kept;
      gone.removeAll(kept);
    }
    await _deleteEntries(gone);
    return after.copyWith(plannerItems: entries);
  }

  /// The entries [each] of [schedule] has in the planner, with the time each
  /// is for; null for one that was made before the app kept that. Those
  /// that aren't [free] or among [items] any more are left out.
  static List<(ClassMeeting?, PlanItem)> _had(
    ClassSchedule schedule,
    ScheduleClass? each,
    Map<String, PlanItem> items,
    Set<String> free,
  ) {
    if (each == null) return [];
    if (schedule.plannerItems[each.id] case final ids?) {
      final meetings = _shown(schedule, each);
      return [
        for (final (index, id) in ids.indexed)
          if (items[id] case final item? when free.contains(id))
            (ids.length == meetings.length ? meetings[index] : null, item),
      ];
    }
    return [
      for (final id
          in schedule.plannerItems[ClassSchedule.unknownClass] ??
              const <String>[])
        if (items[id] case final item?
            when free.contains(id) && item.title == _titleOf(each))
          (null, item),
    ];
  }

  /// The times [each] of [schedule] meets that get an entry: on a day between
  /// its first and last.
  static List<ClassMeeting> _shown(ClassSchedule schedule, ScheduleClass each) {
    final (first, last) = (schedule.firstDay, schedule.lastDay);
    if (first == null || last == null) return const [];
    return [
      for (final meeting in each.meetings)
        if (meeting.isComplete &&
            !_firstOn(first, meeting.weekdays).isAfter(last))
          meeting,
    ];
  }

  static String _titleOf(ScheduleClass each) =>
      each.title.isEmpty ? 'Class' : each.title;

  /// The planner's entry for when [each] of [schedule] meets at [meeting].
  static PlanItem _entry(
    ClassSchedule schedule,
    ScheduleClass each,
    ClassMeeting meeting,
  ) {
    final day = _firstOn(schedule.firstDay!, meeting.weekdays);
    DateTime at(int minutes) =>
        DateTime(day.year, day.month, day.day, 0, minutes).toUtc();
    final now = DateTime.now().toUtc();
    return PlanItem(
      id: '',
      title: _titleOf(each),
      kind: PlanKind.lesson,
      startsAt: at(meeting.start),
      endsAt: at(meeting.end),
      repeat: Repeat(
        every: RepeatEvery.week,
        weekdays: meeting.weekdays,
        until: schedule.lastDay,
      ),
      note: [
        if (meeting.room.isNotEmpty) meeting.roomInWords,
        if (each.code.isNotEmpty) each.code,
        if (each.teacher.isNotEmpty) each.teacher,
      ].join(' · '),
      remindBefore: schedule.remindBefore,
      alarm: schedule.alarm,
      createdAt: now,
      updatedAt: now,
    );
  }

  /// [item] with what's different in [to] from [from], as it was made; all of
  /// [to] when that isn't known.
  static PlanItem _changed(
    PlanItem item, {
    required PlanItem? from,
    required PlanItem to,
  }) {
    final times =
        from == null ||
        from.startsAt != to.startsAt ||
        from.endsAt != to.endsAt ||
        !setEquals(from.repeat?.weekdays, to.repeat?.weekdays) ||
        from.repeat?.until != to.repeat?.until;
    return item.copyWith(
      title: from?.title == to.title ? null : to.title,
      startsAt: times ? to.startsAt : null,
      endsAt: times ? to.endsAt : item.endsAt,
      repeat: times ? to.repeat : item.repeat,
      note: _noteNow(item.note, had: from?.note, has: to.note),
      remindBefore: from?.remindBefore == to.remindBefore && from != null
          ? item.remindBefore
          : to.remindBefore,
      alarm: from?.alarm == to.alarm ? null : to.alarm,
    );
  }

  /// Has the classes [schedule] put in the planner remind [remindBefore]
  /// they start, with an alarm if [alarm] says so. The rest of them stays
  /// as it is, also what the user changed. Returns the schedule as saved.
  Future<ClassSchedule> setReminder(
    ClassSchedule schedule, {
    required Duration? remindBefore,
    required bool alarm,
  }) => _db.transaction(() async {
    final now = await _schedule(schedule.id) ?? _cleaned(schedule);
    await (_db.update(
      _db.planItems,
    )..where((row) => row.id.isIn(now.plannerItemIds))).write(
      PlanItemsCompanion(
        remindBefore: Value(remindBefore?.inMinutes),
        alarm: Value(alarm),
        updatedAt: Value(DateTime.now().toUtc()),
      ),
    );
    return _put(now.copyWith(remindBefore: remindBefore, alarm: alarm));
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
        await _put(schedule.copyWith(alarm: true));
      }
    }
  });

  /// Takes [schedule]'s classes out of the planner. Returns the schedule
  /// as saved.
  Future<ClassSchedule> removeFromPlanner(ClassSchedule schedule) =>
      _db.transaction(() async {
        final now = await _schedule(schedule.id) ?? _cleaned(schedule);
        await _deleteEntries(now.plannerItemIds);
        return _put(
          now.copyWith(
            plannerItems: const {},
            firstDay: null,
            lastDay: null,
            remindBefore: null,
            alarm: false,
          ),
        );
      });

  Future<void> _deleteEntries(Iterable<String> ids) async {
    if (ids.isEmpty) return;
    await (_db.delete(_db.planItems)..where((row) => row.id.isIn(ids))).go();
  }

  /// An entry's [note], of which the app wrote [had] and would write [has]
  /// now: what the user wrote beside it stays.
  static String _noteNow(
    String note, {
    required String? had,
    required String has,
  }) {
    if (had == has) return note;
    if (had == null || note.isEmpty) return has;
    if (had.isEmpty) return '$has · $note';
    return note.replaceFirst(had, has);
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

/// The user's subjects that classes are, made as it takes.
class _ClassSubjects {
  _ClassSubjects(this._repository);

  final SubjectRepository _repository;
  List<Subject>? _known;

  /// The ID of the subject with [each]'s name or code: one of the user's, or
  /// a new one if there's room. Null for a class with neither.
  Future<String?> of(ScheduleClass each) async {
    if (each.title.isEmpty) return null;
    final known = _known ??= [...await _repository.subjects()];
    final same = known.where((subject) => _isSame(subject, each)).firstOrNull;
    if (same != null) return same.id;
    if (known.length >= Subject.maxSubjects) return null;
    final added = await _repository.save(
      Subject(id: '', name: each.title, color: each.color, code: each.code),
    );
    known.add(added);
    return added.id;
  }

  static bool _isSame(Subject subject, ScheduleClass each) {
    String key(String text) =>
        text.toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
    return (each.name.isNotEmpty && key(subject.name) == key(each.name)) ||
        (each.code.isNotEmpty &&
            subject.code.isNotEmpty &&
            key(subject.code) == key(each.code));
  }
}
