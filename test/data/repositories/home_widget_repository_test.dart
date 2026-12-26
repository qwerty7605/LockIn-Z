import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/home_widget_repository.dart';
import 'package:lockin_z/data/repositories/planner_repository.dart';
import 'package:lockin_z/data/repositories/reminder_repository.dart';
import 'package:lockin_z/data/repositories/settings_repository.dart';
import 'package:lockin_z/domain/models/app_look.dart';
import 'package:lockin_z/domain/models/holiday_settings.dart';
import 'package:lockin_z/domain/models/plan_item.dart';
import 'package:lockin_z/domain/models/repeat.dart';
import 'package:lockin_z/domain/models/study_timer.dart';

import '../../helpers/home_screen_widget.dart';
import '../../helpers/reminders.dart';

void main() {
  final now = DateTime(2026, 12, 21, 8); // Monday
  PlanItem item(
    String title,
    PlanKind kind,
    DateTime startsAt, {
    bool allDay = false,
    bool weekly = false,
    bool done = false,
  }) => PlanItem(
    id: title,
    title: title,
    kind: kind,
    startsAt: startsAt.toUtc(),
    allDay: allDay,
    repeat: weekly ? Repeat.weekly : null,
    done: done,
    createdAt: DateTime.utc(2026),
    updatedAt: DateTime.utc(2026),
  );

  test("gives the widget each day's plan and study time", () {
    final items = [
      item(
        'Cell biology',
        PlanKind.lesson,
        DateTime(2026, 12, 14, 9),
        weekly: true,
      ),
      item('Essay', PlanKind.due, DateTime(2026, 12, 21), allDay: true),
      item('Old to-do', PlanKind.todo, DateTime(2026, 12, 21, 7), done: true),
      item('Chemistry', PlanKind.exam, DateTime(2026, 12, 22, 13, 30)),
    ];
    final timer = StudyTimer(
      endsAt: now.toUtc().add(const Duration(minutes: 5)),
      focusLog: const {'2026-12-21': 1500},
    );

    final values = HomeWidgetRepository.valuesFor(items, timer, now);

    expect(jsonDecode(values['plan_2026-12-21']! as String), [
      {'m': -1, 't': 'Due · Essay'},
      {'m': 540, 't': 'Class · Cell biology'},
    ]);
    expect(jsonDecode(values['plan_2026-12-22']! as String), [
      {'m': 810, 't': 'Exam · Chemistry'},
    ]);
    expect(values['plan_2026-12-23'], '[]');
    expect(values['study_2026-12-21'], 25);
    expect(
      values['focus_ends'],
      now.toUtc().add(const Duration(minutes: 5)).millisecondsSinceEpoch,
    );
  });

  test(
    'the widget says when there is no class, and leaves the classes out',
    () {
      final items = [
        item(
          'Cell biology',
          PlanKind.lesson,
          DateTime(2026, 12, 14, 9),
          weekly: true,
        ),
        item('Study group', PlanKind.study, DateTime(2026, 12, 21, 15)),
        item('No class', PlanKind.dayOff, DateTime(2026, 12, 21), allDay: true),
        item('Typhoon', PlanKind.dayOff, DateTime(2026, 12, 22), allDay: true),
      ];
      expect(jsonDecode(HomeWidgetRepository.planText(items, now)), [
        {'m': -1, 't': 'No class'},
        {'m': 900, 't': 'Study · Study group'},
      ]);
      expect(
        jsonDecode(
          HomeWidgetRepository.planText(items, DateTime(2026, 12, 22)),
        ),
        [
          {'m': -1, 't': 'No class · Typhoon'},
        ],
      );
      expect(
        jsonDecode(
          HomeWidgetRepository.planText(items, DateTime(2026, 12, 28)),
        ),
        [
          {'m': 540, 't': 'Class · Cell biology'},
        ],
      );
    },
  );

  test('the widget names a holiday, and leaves its classes out', () {
    final items = [
      item(
        'Cell biology',
        PlanKind.lesson,
        DateTime(2026, 12, 9, 9),
        weekly: true,
      ),
      ...const HolidaySettings(on: true).itemsAround(now),
    ];
    expect(
      jsonDecode(HomeWidgetRepository.planText(items, DateTime(2026, 12, 30))),
      [
        {'m': -1, 't': 'Holiday · Rizal Day'},
      ],
    );
    expect(
      jsonDecode(HomeWidgetRepository.planText(items, DateTime(2027, 1, 6))),
      [
        {'m': 540, 't': 'Class · Cell biology'},
      ],
    );
  });

  group('the timer widget', () {
    Map<String, Object?> shown(StudyTimer timer) =>
        jsonDecode(HomeWidgetRepository.timerText(timer, now))
            as Map<String, Object?>;
    int at(int minutes) =>
        now.toUtc().add(Duration(minutes: minutes)).millisecondsSinceEpoch;

    test('shows a timer waiting to start, or paused', () {
      expect(shown(const StudyTimer()), {
        'parts': <Object?>[],
        'then': {
          'l': 'Focus · round 1 of 4',
          'left': 25 * 60000,
          'b': 'Start focus',
        },
      });
      final paused = const StudyTimer()
          .started(now.toUtc())
          .paused(now.toUtc().add(const Duration(minutes: 10)));
      expect(shown(paused)['then'], {
        'l': 'Focus · round 1 of 4',
        'left': 15 * 60000,
        'b': 'Resume',
      });
    });

    test('gives the part running and what waits after it', () {
      final timer = const StudyTimer().started(now.toUtc());
      expect(shown(timer), {
        'parts': [
          {'l': 'Focus · round 1 of 4', 'e': at(25)},
        ],
        'then': {'l': 'Break', 'left': 5 * 60000, 'b': 'Start break'},
      });
    });

    test('gives each part that starts by itself', () {
      final timer = const StudyTimer(
        rounds: 2,
        autoStart: true,
      ).started(now.toUtc());
      expect(shown(timer), {
        'parts': [
          {'l': 'Focus · round 1 of 2', 'e': at(25)},
          {'l': 'Break', 'e': at(30)},
          {'l': 'Focus · round 2 of 2', 'e': at(55)},
          {'l': 'Long break', 'e': at(70)},
        ],
        'then': {
          'l': 'Focus · round 1 of 2',
          'left': 25 * 60000,
          'b': 'Start focus',
        },
      });
    });
  });

  test("the exam countdown gets the next exams, under their kind's name", () {
    final exam = PlanKind.exam.copyWith(label: 'Test');
    final items = [
      item('Done before', exam, DateTime(2026, 12, 20, 9)),
      item('Biology', exam, DateTime(2026, 12, 23, 9)),
      item('Essay', PlanKind.due, DateTime(2026, 12, 22), allDay: true),
      item('Math', exam, DateTime(2026, 12, 21, 13)),
      for (var i = 1; i <= 5; i++)
        item('Later $i', exam, DateTime(2027, 1, i, 9)),
    ];
    expect(jsonDecode(HomeWidgetRepository.examsText(items, now)), {
      'k': 'Test',
      'list': [
        {'d': '2026-12-21', 't': 'Math'},
        {'d': '2026-12-23', 't': 'Biology'},
        {'d': '2027-01-01', 't': 'Later 1'},
        {'d': '2027-01-02', 't': 'Later 2'},
      ],
    });
    expect(jsonDecode(HomeWidgetRepository.examsText(const [], now)), {
      'k': 'Exam',
      'list': <Object?>[],
    });
  });

  test('the widgets are light or dark as the app is', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final widget = FakeHomeScreenWidget();
    final settings = SettingsRepository(db);
    final repository = HomeWidgetRepository(
      PlannerRepository(db),
      settings,
      widget,
    )..startSyncing();
    addTearDown(repository.dispose);
    // However long that takes on a busy computer.
    Future<void> expectRedrawn(String look) async {
      final waiting = Stopwatch()..start();
      while (widget.values['look'] != look && waiting.elapsed.inSeconds < 20) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
      expect(widget.values['look'], look);
    }

    await expectRedrawn('never');
    await settings.setAppLook(const AppLook(dark: DarkLook.always));
    await expectRedrawn('always');

    // The timer's button redraws them too, with the app closed.
    widget.values.clear();
    await repository.toggleTimer(ReminderRepository(FakeReminders()));
    expect(widget.values['look'], 'always');
  });

  test("the timer widget's button starts and pauses the timer, with "
      'reminders', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final widget = FakeHomeScreenWidget();
    final reminders = FakeReminders();
    final settings = SettingsRepository(db);
    var clock = DateTime.now();
    final repository = HomeWidgetRepository(
      PlannerRepository(db),
      settings,
      widget,
      clock: () => clock,
    );

    await repository.toggleTimer(ReminderRepository(reminders));
    var timer = await settings.watchStudyTimer().first;
    expect(timer.isRunning, isTrue);
    expect(reminders.scheduled.values.single.title, 'Focus done');
    final shown = jsonDecode(widget.values['timer']! as String) as Map;
    expect(shown['parts'], hasLength(1));

    clock = clock.add(const Duration(minutes: 5));
    await repository.toggleTimer(ReminderRepository(reminders));
    timer = await settings.watchStudyTimer().first;
    expect(timer.isPaused, isTrue);
    expect(timer.leftAt(clock), const Duration(minutes: 20));
    expect(reminders.scheduled, isEmpty);
  });
}
