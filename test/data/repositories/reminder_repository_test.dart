import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/planner_repository.dart';
import 'package:lockin_z/data/repositories/reminder_repository.dart';
import 'package:lockin_z/data/repositories/schedule_repository.dart';
import 'package:lockin_z/data/repositories/settings_repository.dart';
import 'package:lockin_z/data/services/alarms.dart';
import 'package:lockin_z/data/services/reminders.dart';
import 'package:lockin_z/domain/models/class_schedule.dart';
import 'package:lockin_z/domain/models/day_reminder.dart';
import 'package:lockin_z/domain/models/holiday_settings.dart';
import 'package:lockin_z/domain/models/plan_item.dart';
import 'package:lockin_z/domain/models/reminder_place.dart';
import 'package:lockin_z/domain/models/reminder_preferences.dart';
import 'package:lockin_z/domain/models/repeat.dart';
import 'package:lockin_z/domain/models/study_timer.dart';

import '../../helpers/alarms.dart';
import '../../helpers/reminders.dart';

void main() {
  _alarms();

  final start = DateTime.utc(2026, 12, 22, 9);
  DateTime at(int minutes) => start.add(Duration(minutes: minutes));

  test('the study timer reminds when the part ends, with its sound', () async {
    final reminders = FakeReminders();
    final repository = ReminderRepository(reminders, clock: () => start);
    final timer = const StudyTimer(alarm: TimerAlarm.chime).started(start);

    await repository.syncTimer(timer);
    final reminder = reminders.scheduled.values.single;
    expect(reminder.title, 'Focus done');
    expect(reminder.body, 'Time for a 5-minute break.');
    expect(reminder.at, at(25));
    expect(reminder.channel.sound, 'timer_chime');
    expect(reminder.channel.id, isNot(ReminderChannel.studyTimer.id));

    await repository.syncTimer(timer.paused(at(1)));
    expect(reminders.scheduled, isEmpty);
  });

  test('parts that start by themselves each get a reminder, until the long '
      'break is over', () async {
    final reminders = FakeReminders();
    final repository = ReminderRepository(reminders, clock: () => start);
    final timer = const StudyTimer(rounds: 2, autoStart: true).started(start);

    await repository.syncTimer(timer);
    expect(
      [
        for (final reminder in reminders.scheduled.values)
          (reminder.at, reminder.title, reminder.body),
      ],
      [
        (at(25), 'Focus done', 'Your 5-minute break has started.'),
        (at(30), 'Break over', 'Focus has started: 25 minutes.'),
        (at(55), 'Focus done', 'Your 15-minute long break has started.'),
        (at(70), 'Long break over', 'Ready to focus again?'),
      ],
    );
    expect(
      reminders.scheduled.values.map((reminder) => reminder.channel).toSet(),
      {ReminderChannel.studyTimer},
    );

    // Stopping takes them all away.
    await repository.syncTimer(timer.stopped(at(3)));
    expect(reminders.scheduled, isEmpty);
  });

  test('a silent alarm makes no sound', () async {
    final reminders = FakeReminders();
    await ReminderRepository(
      reminders,
      clock: () => start,
    ).syncTimer(const StudyTimer(alarm: TimerAlarm.silent).started(start));
    expect(reminders.scheduled.values.single.channel.silent, isTrue);
  });

  test(
    "the timer's reminder from before goes, and recording's ID with it",
    () async {
      final reminders = FakeReminders();
      await reminders.schedule(
        id: 1,
        title: 'Focus done',
        body: 'Ready to focus again?',
        at: at(5),
        channel: ReminderChannel.studyTimer,
      );
      await ReminderRepository(
        reminders,
        clock: () => start,
      ).syncTimer(const StudyTimer().started(start));
      expect(reminders.scheduled.keys, isNot(contains(1)));
      expect(reminders.scheduled, hasLength(1));
    },
  );
}

void _alarms() {
  group('alarms', () {
    // A Monday morning.
    final now = DateTime(2027, 1, 4, 6);
    late FakeReminders reminders;
    late FakeAlarms alarms;
    late ReminderRepository repository;

    setUp(() {
      reminders = FakeReminders();
      alarms = FakeAlarms();
      repository = ReminderRepository(
        reminders,
        alarms: alarms,
        clock: () => now.toUtc(),
      );
    });

    PlanItem item(
      String title,
      DateTime start, {
      PlanKind kind = PlanKind.lesson,
      Duration? lasts,
      Duration? before = const Duration(minutes: 30),
      bool alarm = true,
      bool allDay = false,
      Repeat? repeat,
    }) => PlanItem(
      id: title,
      title: title,
      kind: kind,
      startsAt: start.toUtc(),
      endsAt: lasts == null ? null : start.add(lasts).toUtc(),
      allDay: allDay,
      repeat: repeat,
      remindBefore: before,
      alarm: alarm,
      createdAt: now.toUtc(),
      updatedAt: now.toUtc(),
    );

    /// When [title]'s alarms ring, in local time.
    List<DateTime> rings(String title) => [
      for (final alarm in alarms.ringing)
        if (alarm.title.endsWith(title)) alarm.at.toLocal(),
    ];
    List<String> reminded() => [
      for (final reminder in reminders.scheduled.values) reminder.title,
    ];

    test('ring for what the user wants them for, and the rest only '
        'reminds', () async {
      final math = item('Math', DateTime(2027, 1, 4, 8), repeat: Repeat.weekly);
      final set = await repository.syncPlanner([
        math,
        item('Lab', DateTime(2027, 1, 4, 13), alarm: false),
        item('No reminder', DateTime(2027, 1, 4, 15), before: null),
      ]);
      expect(set, alarms.ringing);
      expect(set, hasLength(8));
      expect(
        set.first,
        Alarm(
          at: DateTime(2027, 1, 4, 7, 30).toUtc(),
          title: 'Class: Math',
          starts: DateTime(2027, 1, 4, 8).toUtc(),
        ),
      );
      expect(set[1].at.toLocal(), DateTime(2027, 1, 11, 7, 30));
      expect(reminded(), ['Class: Lab']);

      // Taken back, it only reminds; deleted, it does neither.
      expect(await repository.syncPlanner([math.copyWith(alarm: false)]), []);
      expect(alarms.ringing, isEmpty);
      expect(reminded(), hasLength(8));
      await repository.syncPlanner([]);
      expect(reminded(), isEmpty);
    });

    test('and reminders lead to the day of what they are for', () async {
      await repository.syncPlanner([
        item('Lab', DateTime(2027, 1, 4, 13), alarm: false),
        item(
          'Exam',
          DateTime(2027, 1, 6),
          kind: PlanKind.exam,
          before: const DayReminder(1, minute: 19 * 60).before,
          alarm: false,
          allDay: true,
        ),
      ]);
      expect(
        {
          for (final MapEntry(:key, :value) in reminders.scheduled.entries)
            value.title: (value.at.toLocal().day, reminders.leadsTo[key]),
        },
        {
          'Class: Lab': (4, PlannerDay(DateTime(2027, 1, 4))),
          'Exam': (5, PlannerDay(DateTime(2027, 1, 6))),
        },
      );
    });

    test('stay quiet when there is no class', () async {
      await repository.syncPlanner([
        item('Math', DateTime(2027, 1, 4, 8), repeat: Repeat.weekly),
        item(
          'Typhoon',
          DateTime(2027, 1, 4),
          kind: PlanKind.dayOff,
          allDay: true,
          before: null,
        ),
      ]);
      expect(rings('Math').first, DateTime(2027, 1, 11, 7, 30));
      expect(rings('Math'), hasLength(7));
    });

    test('stay quiet on holidays shown, but not on a date that may '
        'move', () async {
      // Each on the weekday of its holiday, from the week before.
      final kagitingan = DateTime(2027, 4, 9, 8);
      final eid = DateTime(2027, 3, 10, 8);
      final from = ReminderRepository(
        reminders,
        alarms: alarms,
        clock: () => DateTime(2027, 3, 1, 6).toUtc(),
      );
      final classes = [
        item('Math', DateTime(2027, 3, 5, 8), repeat: Repeat.weekly),
        item('Art', DateTime(2027, 3, 3, 8), repeat: Repeat.weekly),
        item('Exam', kagitingan, kind: PlanKind.exam),
      ];
      Future<void> set(HolidaySettings holidays) =>
          from.syncPlanner([...classes, ...holidays.itemsAround(now)]);
      bool ringsFor(String title, DateTime start) =>
          rings(title).contains(start.subtract(const Duration(minutes: 30)));

      await set(const HolidaySettings());
      expect(ringsFor('Math', kagitingan), isTrue);

      await set(const HolidaySettings(on: true));
      expect(ringsFor('Math', kagitingan), isFalse);
      expect(ringsFor('Math', DateTime(2027, 4, 16, 8)), isTrue);
      // Good Friday.
      expect(ringsFor('Math', DateTime(2027, 3, 26, 8)), isFalse);
      // Only classes are off.
      expect(ringsFor('Exam', kagitingan), isTrue);
      expect(ringsFor('Art', eid), isTrue);

      await set(const HolidaySettings(on: true, noClass: false));
      expect(ringsFor('Math', kagitingan), isTrue);
    });

    test('only remind in the middle of another class', () async {
      const hour = Duration(hours: 1);
      await repository.syncPlanner([
        item('First', DateTime(2027, 1, 4, 8), lasts: hour),
        // Rings at 8:30, in the first one.
        item('Second', DateTime(2027, 1, 4, 9), lasts: hour),
        // At its own start, as the second one ends.
        item(
          'Third',
          DateTime(2027, 1, 4, 10),
          lasts: hour,
          before: Duration.zero,
        ),
        item(
          'Exam',
          DateTime(2027, 1, 4, 13),
          kind: PlanKind.exam,
          lasts: hour * 2,
        ),
        // At 1:30, in the exam.
        item('Meeting', DateTime(2027, 1, 4, 14), kind: PlanKind.event),
        // At 7:30 PM, while studying, which is no class.
        item(
          'Study',
          DateTime(2027, 1, 4, 19),
          kind: PlanKind.study,
          lasts: hour,
          alarm: false,
          before: null,
        ),
        item('Call', DateTime(2027, 1, 4, 20), kind: PlanKind.event),
      ]);
      expect(rings('First'), [DateTime(2027, 1, 4, 7, 30)]);
      expect(rings('Third'), [DateTime(2027, 1, 4, 10)]);
      expect(rings('Exam'), [DateTime(2027, 1, 4, 12, 30)]);
      expect(rings('Call'), [DateTime(2027, 1, 4, 19, 30)]);
      expect(alarms.ringing, hasLength(4));
      expect(reminded(), ['Class: Second', 'Event: Meeting']);

      // Without the first class, the second one's alarm rings.
      await repository.syncPlanner([
        item('First', DateTime(2027, 1, 4, 8), lasts: hour),
        item('Second', DateTime(2027, 1, 4, 9), lasts: hour),
        item(
          'Nothing before 9',
          DateTime(2027, 1, 4, 7),
          kind: PlanKind.dayOff,
          lasts: hour * 2 - const Duration(minutes: 1),
          before: null,
        ),
      ]);
      expect(rings('Second'), [DateTime(2027, 1, 4, 8, 30)]);
      expect(rings('First'), isEmpty);
    });

    test('for what lasts all day ring at a time of day', () async {
      PlanItem project(DayReminder reminder, {bool alarm = true}) => item(
        'Project',
        DateTime(2027, 1, 6),
        kind: PlanKind.due,
        allDay: true,
        before: reminder.before,
        alarm: alarm,
      );
      final set = await repository.syncPlanner([
        project(const DayReminder(1, minute: 19 * 60)),
      ]);
      expect(rings('Project'), [DateTime(2027, 1, 5, 19)]);
      expect(set.single.allDay, isTrue);
      expect(set.single.starts.toLocal(), DateTime(2027, 1, 6));

      // The others say which day it is.
      for (final (days, words) in [
        (0, 'Today'),
        (1, 'Tomorrow'),
        (2, 'In 2 days'),
      ]) {
        await repository.syncPlanner([
          project(DayReminder(days), alarm: false),
        ]);
        final reminder = reminders.scheduled.values.single;
        expect(reminder.body, words);
        expect(reminder.at.toLocal(), DateTime(2027, 1, 6 - days, 8));
      }
      expect(alarms.ringing, isEmpty);
    });

    test('ring during a class too, if the user wants that', () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final settings = SettingsRepository(db);
      final repository = ReminderRepository(
        reminders,
        alarms: alarms,
        settings: settings,
        clock: () => now.toUtc(),
      );
      const hour = Duration(hours: 1);
      final items = [
        item('First', DateTime(2027, 1, 4, 8), lasts: hour),
        item('Second', DateTime(2027, 1, 4, 9), lasts: hour),
      ];
      await repository.syncPlanner(items);
      expect(alarms.ringing, hasLength(1));
      await repository.setPreferences(
        const ReminderPreferences(ringInClass: true),
      );
      await repository.syncPlanner(items);
      expect(rings('Second'), [DateTime(2027, 1, 4, 8, 30)]);
      expect(reminded(), isEmpty);
    });

    test('are what reminders from before become, once', () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final planner = PlannerRepository(db);
      final schedules = ScheduleRepository(db);
      final settings = SettingsRepository(db);
      ReminderRepository start() => ReminderRepository(
        reminders,
        alarms: alarms,
        settings: settings,
        clock: () => now.toUtc(),
      )..moveOn(planner, schedules: schedules);
      Future<Map<String, bool>> alarmOf() async => {
        for (final item in await planner.items()) item.title: item.alarm,
      };
      Future<void> settle() =>
          Future<void>.delayed(const Duration(milliseconds: 200));

      final schedule = await schedules.addToPlanner(
        await schedules.save(
          const ClassSchedule(
            id: '',
            classes: [
              ScheduleClass(
                id: '',
                name: 'Biology',
                color: 0xFF2E7D32,
                meetings: [
                  ClassMeeting(weekdays: {1}, start: 480, end: 570),
                ],
              ),
            ],
          ),
        ),
        firstDay: DateTime(2027, 1, 4),
        lastDay: DateTime(2027, 1, 18),
        remindBefore: const Duration(hours: 1),
      );
      expect(schedule.alarm, isFalse);
      await planner.add(
        item('Party', DateTime(2027, 1, 9), before: null, alarm: false),
      );
      await planner.add(
        item(
          'Project',
          DateTime(2027, 1, 6),
          kind: PlanKind.due,
          allDay: true,
          before: Duration.zero,
          alarm: false,
        ),
      );

      start();
      await settle();
      expect(await alarmOf(), {
        'Biology': true,
        'Party': false,
        'Project': true,
      });
      expect((await schedules.schedules()).single.alarm, isTrue);
      expect(rings('Biology'), hasLength(3));
      expect(rings('Project'), [DateTime(2027, 1, 6, 8)]);

      // What's made quiet from now on stays that way.
      await planner.add(item('Nap', DateTime(2027, 1, 7, 13), alarm: false));
      start();
      await settle();
      expect((await alarmOf())['Nap'], isFalse);
      expect(rings('Nap'), isEmpty);
    });

    test('are reminders on devices that cannot ring', () async {
      final math = item('Math', DateTime(2027, 1, 4, 8));
      alarms
        ..areSupported = false
        ..phone = const AlarmState(canRing: false);
      expect(await repository.syncPlanner([math]), isEmpty);
      expect(alarms.ringing, isEmpty);
      expect(reminded(), ['Class: Math']);
      // Nothing's wrong with them there.
      expect(await repository.alarmState(), const AlarmState());

      reminders.scheduled.clear();
      final without = ReminderRepository(reminders, clock: () => now.toUtc());
      expect(await without.syncPlanner([math]), isEmpty);
      expect(reminded(), ['Class: Math']);
      expect(without.hasAlarms, isFalse);
      expect(await without.pickAlarmSound(), SoundPick.none);
    });

    test(
      'have a short name on one line, whatever the entry is called',
      () async {
        await repository.syncPlanner([
          item('A\n\tB  C', DateTime(2027, 1, 4, 8), kind: PlanKind.event),
          item('😀' * 5000, DateTime(2027, 1, 4, 9), kind: PlanKind.event),
        ]);
        expect(alarms.ringing.first.title, 'Event: A B C');
        final long = alarms.ringing.last.title;
        expect(
          long.length,
          lessThanOrEqualTo(ReminderRepository.maxAlarmTitle),
        );
        expect(long, endsWith('😀'));
      },
    );

    test('are for the newest entries when these change quickly', () async {
      final math = item('Math', DateTime(2027, 1, 4, 8));
      await Future.wait([
        for (var i = 1; i <= 20; i++)
          repository.syncPlanner([
            for (var j = 0; j < i; j++)
              math.copyWith(title: 'Math $i', alarm: j.isEven),
          ]),
      ]);
      expect(rings('Math 20'), hasLength(10));
      expect(alarms.ringing, hasLength(10));
      expect(reminded(), List.filled(10, 'Class: Math 20'));
    });

    test('go on being set after one time fails', () async {
      final math = item('Math', DateTime(2027, 1, 4, 8));
      alarms.failsOnce = true;
      await expectLater(repository.syncPlanner([math]), throwsStateError);
      expect(await repository.syncPlanner([math]), hasLength(1));
    });

    test('and reminders together are never too many for the phone', () async {
      await repository.syncPlanner([
        for (var i = 0; i < 300; i++)
          item(
            'Class $i',
            DateTime(2027, 1, 4, 7, i % 60),
            alarm: i.isEven,
            repeat: const Repeat(every: RepeatEvery.day),
          ),
      ]);
      expect(
        alarms.ringing.length + reminders.scheduled.length,
        ReminderRepository.maxPlanner,
      );
    });
  });
}
