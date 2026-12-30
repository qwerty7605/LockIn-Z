import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/notebook_repository.dart';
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

    // Again, after a change.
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

  group('the planner follows', () {
    late PlannerRepository planner;
    late ClassSchedule schedule;

    const biology = ScheduleClass(
      id: '',
      name: 'Biology',
      color: 0xFFD32F2F,
      meetings: [
        ClassMeeting(weekdays: {3}, start: 780, end: 900, room: '204'),
        ClassMeeting(weekdays: {5}, start: 780, end: 840),
      ],
    );

    setUp(() async {
      planner = PlannerRepository(db);
      schedule = await schedules.addToPlanner(
        await schedules.save(
          const ClassSchedule(id: '', classes: [math, biology]),
        ),
        firstDay: DateTime(2027, 1, 4),
        lastDay: DateTime(2027, 5, 28),
        remindBefore: const Duration(hours: 1),
        alarm: true,
      );
    });

    Future<Map<String, PlanItem>> items() async => {
      for (final item in await planner.items()) item.id: item,
    };

    /// Saves the schedule with [changed] in place of the class that has its
    /// ID, or after the others.
    Future<void> change(ScheduleClass changed) async {
      final classes = [...schedule.classes];
      final index = classes.indexWhere((each) => each.id == changed.id);
      index < 0 ? classes.add(changed) : classes[index] = changed;
      schedule = await schedules.save(schedule.copyWith(classes: classes));
      expect(await schedules.schedules(), [schedule]);
      expect((await items()).keys.toSet(), schedule.plannerItemIds.toSet());
    }

    ScheduleClass named(String name) =>
        schedule.classes.firstWhere((each) => each.name == name);
    List<String> idsOf(String name) => schedule.plannerItems[named(name).id]!;

    test('a class that changes, and leaves the others as they are', () async {
      final before = await items();
      final mathId = idsOf('Math').single;
      final wednesday = idsOf('Biology').first;
      final friday = idsOf('Biology').last;

      await change(
        named('Math').copyWith(
          teacher: 'Cruz',
          meetings: [
            const ClassMeeting(
              weekdays: {2, 5},
              start: 600,
              end: 690,
              room: 'R9',
            ),
          ],
        ),
      );
      var now = await items();
      expect(idsOf('Math'), [mathId]);
      expect(now[mathId]!.startsAt.toLocal(), DateTime(2027, 1, 5, 10));
      expect(now[mathId]!.endsAt!.toLocal(), DateTime(2027, 1, 5, 11, 30));
      expect(
        now[mathId]!.repeat,
        Repeat(
          every: RepeatEvery.week,
          weekdays: const {2, 5},
          until: DateTime(2027, 5, 28),
        ),
      );
      expect(now[mathId]!.note, 'Room R9 · MATH 1 · Cruz');
      expect(now[mathId]!.remindBefore, const Duration(hours: 1));
      expect(now[mathId]!.alarm, isTrue);
      for (final id in [wednesday, friday]) {
        expect(now[id]!.updatedAt, before[id]!.updatedAt);
      }

      // One of its times goes, one stays, and there's a new one.
      await change(
        named('Biology').copyWith(
          meetings: [
            named('Biology').meetings.last,
            const ClassMeeting(weekdays: {1}, start: 480, end: 540),
            const ClassMeeting(weekdays: {4}, start: 480, end: 540),
          ],
        ),
      );
      now = await items();
      expect(idsOf('Biology').first, friday);
      expect(now[friday]!.startsAt, before[friday]!.startsAt);
      expect(idsOf('Biology'), hasLength(3));
      expect(
        [for (final id in idsOf('Biology')) now[id]!.repeat!.weekdays],
        [
          {5},
          {1},
          {4},
        ],
      );
    });

    test('a class that is new, renamed, moved or gone', () async {
      await change(
        const ScheduleClass(
          id: '',
          name: 'Art',
          color: 0xFF2E7D32,
          meetings: [
            ClassMeeting(weekdays: {6}, start: 540, end: 600),
          ],
        ),
      );
      final art = (await items())[idsOf('Art').single]!;
      expect(art.startsAt.toLocal(), DateTime(2027, 1, 9, 9));
      expect(art.remindBefore, const Duration(hours: 1));
      expect(art.alarm, isTrue);
      final subjects = SubjectRepository(db);
      String nameOf(List<Subject> all, PlanItem item) =>
          all.firstWhere((each) => each.id == item.subjectId).name;
      expect(nameOf(await subjects.subjects(), art), 'Art');

      await change(named('Art').copyWith(name: 'Art history'));
      final renamed = (await items())[art.id]!;
      expect(renamed.title, 'Art history');
      expect(nameOf(await subjects.subjects(), renamed), 'Art history');

      // Another order changes nothing in the planner.
      final before = await items();
      schedule = await schedules.save(
        schedule.copyWith(classes: schedule.classes.reversed.toList()),
      );
      for (final MapEntry(key: id, value: item) in (await items()).entries) {
        expect(item.updatedAt, before[id]!.updatedAt);
      }

      schedule = await schedules.save(
        schedule.copyWith(
          classes: [
            for (final each in schedule.classes)
              if (each.name != 'Biology') each,
          ],
        ),
      );
      expect((await items()).values.map((item) => item.title), [
        'Math',
        'Art history',
      ]);
      // Without any there's nothing in the planner any more.
      schedule = await schedules.save(schedule.copyWith(classes: const []));
      expect(await items(), isEmpty);
      expect(schedule.isInPlanner, isFalse);
    });

    test('and keeps what the user changed there', () async {
      final notebook = await NotebookRepository(db).createNotebook('Notes');
      final id = idsOf('Math').single;
      await planner.update(
        (await items())[id]!.copyWith(
          title: 'Math with Ana',
          notebookId: notebook.id,
          note: 'Room R1 · MATH 1 · Reyes\nBring a calculator',
          remindBefore: const Duration(minutes: 5),
          alarm: false,
          subjectId: null,
        ),
      );
      await change(
        named('Math').copyWith(
          meetings: [
            const ClassMeeting(
              weekdays: {1, 4},
              start: 450,
              end: 540,
              room: 'R2',
            ),
          ],
        ),
      );
      final item = (await items())[id]!;
      expect(item.title, 'Math with Ana');
      expect(item.notebookId, notebook.id);
      expect(item.note, 'Room R2 · MATH 1 · Reyes\nBring a calculator');
      expect(item.remindBefore, const Duration(minutes: 5));
      expect(item.alarm, isFalse);
      expect(item.subjectId, isNull);

      // Other days for all of them, with the same reminder.
      schedule = await schedules.addToPlanner(
        schedule,
        firstDay: DateTime(2027, 2, 1),
        lastDay: DateTime(2027, 6, 25),
        remindBefore: const Duration(hours: 1),
        alarm: true,
      );
      expect(idsOf('Math'), [id]);
      final moved = (await items())[id]!;
      expect(moved.startsAt.toLocal(), DateTime(2027, 2, 1, 7, 30));
      expect(moved.repeat!.until, DateTime(2027, 6, 25));
      expect(moved.notebookId, notebook.id);
      expect(moved.remindBefore, const Duration(minutes: 5));
      expect(moved.title, 'Math with Ana');
    });

    test('also when an entry was deleted there', () async {
      final id = idsOf('Math').single;
      await planner.delete(id);
      // It stays that way while its class does.
      schedule = await schedules.save(
        schedule.copyWith(
          classes: [
            schedule.classes.first,
            named('Biology').copyWith(teacher: 'Lim'),
          ],
        ),
      );
      expect((await items()).values.map((item) => item.title).toSet(), {
        'Biology',
      });
      await change(named('Math').copyWith(code: 'MATH 2'));
      expect(
        (await items()).values.where((item) => item.title == 'Math'),
        hasLength(1),
      );
    });

    test('without subjects, if the user wanted none', () async {
      schedule = await schedules.addToPlanner(
        schedule,
        firstDay: DateTime(2027, 1, 4),
        lastDay: DateTime(2027, 5, 28),
        makeSubjects: false,
      );
      final had = await SubjectRepository(db).subjects();
      await change(
        const ScheduleClass(
          id: '',
          name: 'Art',
          meetings: [
            ClassMeeting(weekdays: {6}, start: 540, end: 600),
          ],
        ),
      );
      for (final item in (await items()).values) {
        expect(item.subjectId, isNull);
      }
      expect(await SubjectRepository(db).subjects(), hasLength(had.length));
    });

    test('what was put there before the app kept which class each is '
        'from', () async {
      final notebook = await NotebookRepository(db).createNotebook('Notes');
      final id = idsOf('Math').single;
      await planner.update(
        (await items())[id]!.copyWith(notebookId: notebook.id),
      );
      // Its times had changed since, and the calendar hadn't.
      await db
          .into(db.settings)
          .insertOnConflictUpdate(
            SettingRow(
              key: ScheduleRepository.key,
              value: jsonEncode([
                {
                  ...schedule
                      .copyWith(
                        classes: [
                          named('Math').copyWith(
                            meetings: [
                              const ClassMeeting(
                                weekdays: {2},
                                start: 600,
                                end: 660,
                              ),
                            ],
                          ),
                          named('Biology'),
                        ],
                      )
                      .toJson(),
                  'planner': schedule.plannerItemIds,
                },
              ]),
            ),
          );
      schedule = (await schedules.schedules()).single;
      expect(schedule.plannerItems.keys, [ClassSchedule.unknownClass]);

      await change(named('Biology').copyWith(teacher: 'Lim'));
      expect(idsOf('Math'), [id]);
      expect(idsOf('Biology'), hasLength(2));
      final item = (await items())[id]!;
      expect(item.startsAt.toLocal(), DateTime(2027, 1, 5, 10));
      expect(item.notebookId, notebook.id);
      expect(await items(), hasLength(3));
    });

    test('what is saved last, though it knows less of the planner', () async {
      // As a change does that waited while the classes went in.
      final before = schedule.copyWith(
        plannerItems: const {},
        firstDay: null,
        lastDay: null,
        title: 'Second term',
      );
      final saved = await schedules.save(before);
      expect(saved.title, 'Second term');
      expect(saved.plannerItems, schedule.plannerItems);
      expect(saved.firstDay, DateTime(2027, 1, 4));
      expect(saved.alarm, isTrue);
    });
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
