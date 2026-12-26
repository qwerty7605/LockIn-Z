import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/planner_repository.dart';
import 'package:lockin_z/data/repositories/schedule_repository.dart';
import 'package:lockin_z/data/repositories/subject_repository.dart';
import 'package:lockin_z/data/services/pdf_reader.dart';
import 'package:lockin_z/data/services/text_scanner.dart';
import 'package:lockin_z/domain/models/class_schedule.dart';
import 'package:lockin_z/domain/models/own_schedule_design.dart';
import 'package:lockin_z/domain/models/plan_item.dart';
import 'package:lockin_z/domain/models/repeat.dart';
import 'package:lockin_z/domain/models/schedule_designs.dart';
import 'package:lockin_z/domain/models/schedule_reading.dart';
import 'package:lockin_z/domain/models/subject.dart';

import '../../helpers/hostile_notebook.dart';

class _FakeScanner implements TextScanner {
  _FakeScanner(this.lines);

  final List<ScannedLine> lines;
  final paths = <String>[];

  @override
  Future<List<ScannedLine>> scan(String path) async {
    paths.add(path);
    return lines;
  }

  @override
  Future<List<ScannedLine>> scanPixels(PagePixels picture) async => lines;
}

void main() {
  late AppDatabase db;
  late ScheduleRepository schedules;
  late _FakeScanner scanner;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    scanner = _FakeScanner([
      ScannedLine.box('IT-101', 0, 100, 80, 120),
      ScannedLine.box('Intro to Computing', 120, 100, 400, 120),
      ScannedLine.box('7:30-9 am MTh CON101A', 700, 100, 980, 120),
    ]);
    schedules = ScheduleRepository(db, scanner: scanner);
  });
  tearDown(() => db.close());

  const math = ScheduleClass(
    id: '',
    name: 'Math',
    code: 'MATH 1',
    teacher: 'Reyes',
    color: 0xFF1E5BD8,
    meetings: [
      ClassMeeting(weekdays: {1, 4}, start: 450, end: 540, room: 'R1'),
      // Not finished: no day.
      ClassMeeting(weekdays: {}, start: 600, end: 660),
    ],
  );

  test('schedules are saved with IDs for them and their classes', () async {
    final saved = await schedules.save(
      const ClassSchedule(id: '', title: '  First   term ', classes: [math]),
    );
    expect(saved.id, isNotEmpty);
    expect(saved.title, 'First term');
    expect(saved.classes.single.id, isNotEmpty);
    expect(await schedules.schedules(), [saved]);
    final second = await schedules.save(
      const ClassSchedule(id: '', title: 'Next'),
    );
    expect((await schedules.schedules()).map((s) => s.title), [
      'Next',
      'First term',
    ]);
    await schedules.save(second.copyWith(title: 'Second term'));
    expect((await schedules.schedules()).first.title, 'Second term');
  });

  test('reads the classes in a photo on the device', () async {
    final classes = await schedules.readPhoto('/photos/load.jpg');
    expect(scanner.paths, ['/photos/load.jpg']);
    expect(classes.single.code, 'IT-101');
    expect(classes.single.meetings.single.weekdays, {1, 4});
  });

  test('puts classes in the planner every week, and takes them out', () async {
    final subjects = SubjectRepository(db);
    final existing = await subjects.save(
      const Subject(id: '', name: 'math', color: 0xFF2E7D32),
    );
    final schedule = await schedules.save(
      const ClassSchedule(
        id: '',
        classes: [
          math,
          ScheduleClass(
            id: '',
            name: 'Biology',
            color: 0xFFD32F2F,
            meetings: [
              ClassMeeting(weekdays: {3}, start: 780, end: 900),
            ],
          ),
        ],
      ),
    );

    // From a Saturday: the first classes are the Monday and Wednesday.
    final added = await schedules.addToPlanner(
      schedule,
      firstDay: DateTime(2027, 1, 2),
      lastDay: DateTime(2027, 5, 28),
      remindBefore: const Duration(hours: 1),
    );
    final items = await PlannerRepository(db).items();
    expect(items, hasLength(2));
    expect(
      added.plannerItemIds,
      unorderedEquals([for (final i in items) i.id]),
    );
    expect(added.firstDay, DateTime(2027, 1, 2));
    expect(added.lastDay, DateTime(2027, 5, 28));
    expect(added.remindBefore, const Duration(hours: 1));

    final mathClass = items.firstWhere((item) => item.title == 'Math');
    expect(mathClass.kind, PlanKind.lesson);
    expect(mathClass.startsAt.toLocal(), DateTime(2027, 1, 4, 7, 30));
    expect(mathClass.endsAt!.toLocal(), DateTime(2027, 1, 4, 9));
    expect(
      mathClass.repeat,
      Repeat(
        every: RepeatEvery.week,
        weekdays: const {1, 4},
        until: DateTime(2027, 5, 28),
      ),
    );
    expect(mathClass.remindBefore, const Duration(hours: 1));
    expect(mathClass.note, 'Room R1 · MATH 1 · Reyes');
    // The user's own "math" subject, found by its name.
    expect(mathClass.subjectId, existing.id);
    final biology = items.firstWhere((item) => item.title == 'Biology');
    expect(biology.startsAt.toLocal(), DateTime(2027, 1, 6, 13));
    final made = (await subjects.subjects()).last;
    expect(made.name, 'Biology');
    expect(biology.subjectId, made.id);

    // Again, after a change: the old entries go first.
    await schedules.addToPlanner(
      added.copyWith(classes: [added.classes.first]),
      firstDay: DateTime(2027, 1, 2),
      lastDay: DateTime(2027, 5, 28),
    );
    expect((await PlannerRepository(db).items()).map((item) => item.title), [
      'Math',
    ]);
    expect(await subjects.subjects(), hasLength(2));

    final taken = await schedules.removeFromPlanner(
      (await schedules.schedules()).single,
    );
    expect(await PlannerRepository(db).items(), isEmpty);
    expect(taken.isInPlanner, isFalse);
    expect(taken.lastDay, isNull);
  });

  test('its classes ring, and their reminders change in place', () async {
    final planner = PlannerRepository(db);
    final added = await schedules.addToPlanner(
      await schedules.save(const ClassSchedule(id: '', classes: [math])),
      firstDay: DateTime(2027, 1, 4),
      lastDay: DateTime(2027, 5, 28),
      remindBefore: const Duration(hours: 1),
      alarm: true,
    );
    expect(added.alarm, isTrue);
    expect((await schedules.schedules()).single.alarm, isTrue);
    expect((await planner.items()).single.alarm, isTrue);

    // What the user changed in the entry stays.
    await planner.update(
      (await planner.items()).single.copyWith(title: 'Math with Ana'),
    );
    final other = await planner.add(
      (await planner.items()).single.copyWith(title: 'Not from here'),
    );
    final changed = await schedules.setReminder(
      added,
      remindBefore: const Duration(minutes: 15),
      alarm: false,
    );
    expect(changed.alarm, isFalse);
    expect(changed.remindBefore, const Duration(minutes: 15));
    expect(changed.plannerItemIds, added.plannerItemIds);
    final items = {for (final item in await planner.items()) item.id: item};
    final entry = items[added.plannerItemIds.single]!;
    expect(entry.title, 'Math with Ana');
    expect(entry.remindBefore, const Duration(minutes: 15));
    expect(entry.alarm, isFalse);
    expect(items[other.id]!.alarm, isTrue);
    expect(items[other.id]!.remindBefore, const Duration(hours: 1));

    // Out of the planner, it says nothing about alarms any more.
    final out = await schedules.removeFromPlanner(
      await schedules.setReminder(
        changed,
        remindBefore: const Duration(hours: 1),
        alarm: true,
      ),
    );
    expect(out.alarm, isFalse);
  });

  test('has its classes ring with the rest of the planner', () async {
    Future<ClassSchedule> put(String title, {Duration? before}) async =>
        schedules.addToPlanner(
          await schedules.save(
            ClassSchedule(id: '', title: title, classes: const [math]),
          ),
          firstDay: DateTime(2026, 8, 10),
          lastDay: DateTime(2026, 12, 11),
          remindBefore: before,
        );
    final first = await put('First', before: const Duration(hours: 1));
    final second = await put('Second', before: const Duration(hours: 1));
    final third = await put('Third');

    await schedules.makeRing({
      ...first.plannerItemIds,
      ...third.plannerItemIds,
      'not there',
    });
    expect(
      {
        for (final schedule in await schedules.schedules())
          schedule.title: schedule.alarm,
      },
      // Nothing rings without a reminder.
      {'First': true, 'Second': false, 'Third': false},
    );
    expect({
      for (final item in await PlannerRepository(db).items())
        if (item.rings) item.id,
    }, first.plannerItemIds.toSet());
    expect(second.plannerItemIds, isNotEmpty);
  });

  test('makes subjects when the user has none yet', () async {
    await schedules.addToPlanner(
      await schedules.save(const ClassSchedule(id: '', classes: [math])),
      firstDay: DateTime(2027, 1, 4),
      lastDay: DateTime(2027, 5, 28),
    );
    expect((await SubjectRepository(db).subjects()).single.name, 'Math');
  });

  test('deleting a schedule takes its classes out of the planner', () async {
    final other = await PlannerRepository(db).add(
      PlanItem(
        id: '',
        title: 'Exam',
        kind: PlanKind.exam,
        startsAt: DateTime.utc(2027, 2, 1),
        createdAt: DateTime.utc(2027),
        updatedAt: DateTime.utc(2027),
      ),
    );
    final schedule = await schedules.addToPlanner(
      await schedules.save(const ClassSchedule(id: '', classes: [math])),
      firstDay: DateTime(2027, 1, 4),
      lastDay: DateTime(2027, 5, 28),
      makeSubjects: false,
    );
    expect(await PlannerRepository(db).items(), hasLength(2));
    expect(await SubjectRepository(db).subjects(), isEmpty);

    await schedules.delete(schedule.id);
    expect(await schedules.schedules(), isEmpty);
    expect((await PlannerRepository(db).items()).single.id, other.id);
  });

  test("keeps the user's own designs, newest first", () async {
    expect(await schedules.designs(), isEmpty);
    final candy = scheduleDesignOf('candy')!;
    final first = await schedules.addDesign('  My \n candy ', candy);
    final second = await schedules.addDesign('', candy.copyWith(tilt: 3));
    expect((first!.name, second!.name), ('My candy', 'My design'));
    expect(await schedules.designs(), [second, first]);

    await schedules.renameDesign(first.id, 'Sweet');
    expect((await schedules.designs()).last.name, 'Sweet');
    expect((await schedules.designs()).last.design, candy);
    await schedules.deleteDesign(second.id);
    expect((await schedules.designs()).single.id, first.id);
    // Schedules are kept apart from them.
    expect(await schedules.schedules(), isEmpty);
  });

  test('keeps only so many designs, also from a backup', () async {
    final added = [
      for (var i = 0; i < OwnScheduleDesign.most; i++)
        await schedules.addDesign('$i', classicDesign),
    ];
    expect(added, isNot(contains(null)));
    expect(await schedules.addDesign('More', classicDesign), isNull);
    expect(await schedules.designs(), hasLength(OwnScheduleDesign.most));

    final backup = await schedules.designsToJson();
    final gone = added.first!;
    await schedules.deleteDesign(gone.id);
    await schedules.restoreDesigns([
      'damaged',
      // The same one again, and another's ID that isn't one.
      ...backup,
      ...backup,
      {...backup.first! as Map<String, Object?>, 'id': '../designs'},
      for (var i = 0; i < 100; i++)
        {...backup.first! as Map<String, Object?>, 'id': hostileId(i)},
    ]);
    final designs = await schedules.designs();
    expect(designs, hasLength(OwnScheduleDesign.most));
    expect(designs.last.id, gone.id);
    expect(designs.map((each) => each.id).toSet(), hasLength(designs.length));
  });

  test('backups add the schedules that are missing', () async {
    final kept = await schedules.save(
      const ClassSchedule(id: '', title: 'Here', classes: [math]),
    );
    final backup = [
      kept.copyWith(title: 'Older').toJson(),
      const ClassSchedule(id: 'b', title: 'From the backup').toJson(),
      'damaged',
    ];
    await schedules.restore(backup);
    expect((await schedules.schedules()).map((s) => s.title), [
      'Here',
      'From the backup',
    ]);
  });
}
