import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/notebook_repository.dart';
import 'package:lockin_z/data/repositories/phone_calendar_repository.dart';
import 'package:lockin_z/data/repositories/planner_repository.dart';
import 'package:lockin_z/data/repositories/reminder_repository.dart';
import 'package:lockin_z/data/repositories/schedule_repository.dart';
import 'package:lockin_z/data/repositories/settings_repository.dart';
import 'package:lockin_z/data/repositories/subject_repository.dart';
import 'package:lockin_z/data/services/alarms.dart';
import 'package:lockin_z/data/services/phone_calendar_service.dart';
import 'package:lockin_z/domain/models/day_reminder.dart';
import 'package:lockin_z/domain/models/phone_calendar.dart';
import 'package:lockin_z/domain/models/plan_item.dart';
import 'package:lockin_z/domain/models/repeat.dart';
import 'package:lockin_z/domain/models/subject.dart';
import 'package:lockin_z/routing/routes.dart';
import 'package:lockin_z/ui/planner/view_models/planner_view_model.dart';
import 'package:lockin_z/ui/planner/widgets/planner_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../helpers/alarms.dart';
import '../../helpers/database.dart';
import '../../helpers/phone_calendar.dart';
import '../../helpers/reminders.dart';

Future<FakeReminders> _pumpPlanner(
  WidgetTester tester,
  AppDatabase db, {
  PhoneCalendarRepository? phoneCalendar,
  FakeAlarms? alarms,
  DateTime? day,
  Size size = const Size(1280, 800),
}) async {
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final reminders = FakeReminders();
  final reminderRepository = ReminderRepository(
    reminders,
    alarms: alarms,
    settings: SettingsRepository(db),
  );
  final router = GoRouter(
    initialLocation: Routes.plannerPath,
    routes: [
      GoRoute(
        path: Routes.notebooks,
        builder: (context, state) => const Text('Notebooks'),
        routes: [
          GoRoute(
            path: Routes.planner,
            builder: (context, state) => ChangeNotifierProvider(
              create: (_) => PlannerViewModel(
                plannerRepository: PlannerRepository(db),
                notebookRepository: NotebookRepository(db),
                reminderRepository: reminderRepository,
                subjectRepository: SubjectRepository(db),
                phoneCalendarRepository: phoneCalendar,
                day: day,
              ),
              child: const PlannerScreen(),
            ),
          ),
          GoRoute(
            path: Routes.editor,
            builder: (context, state) =>
                Text('Editor for ${state.pathParameters['id']}'),
          ),
        ],
      ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        Provider.value(value: reminderRepository),
        // For the alarms' sheet.
        Provider(create: (_) => PlannerRepository(db)),
        Provider(create: (_) => ScheduleRepository(db)),
      ],
      child: MaterialApp.router(routerConfig: router),
    ),
  );
  await tester.pumpAndSettle();
  return reminders;
}

/// Waits for the database and the phone's calendar, which need real time.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 3; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 30)),
    );
    await tester.pumpAndSettle();
  }
}

void main() {
  testWidgetsWithDatabase(
    "the phone's calendar shows when turned on, and goes when turned off",
    (tester, db) async {
      final day = DateTime(2027, 1, 12);
      final phone = FakePhoneCalendar(
        calendars: [
          const PhoneCalendar(
            id: '1',
            name: 'School',
            account: 'student@example.com',
            color: 0xFF3F51B5,
          ),
          const PhoneCalendar(id: '2', name: 'Holidays', color: 0xFF0B8043),
        ],
        events: [
          PhoneEvent(
            id: 'a@1',
            calendarId: '1',
            title: 'Org meeting',
            start: DateTime(2027, 1, 12, 16),
            end: DateTime(2027, 1, 12, 17),
            location: 'Room 204',
          ),
          PhoneEvent(
            id: 'b@1',
            calendarId: '2',
            title: 'Founding Day',
            start: day,
            end: DateTime(2027, 1, 13),
            allDay: true,
          ),
        ],
      );
      await _pumpPlanner(
        tester,
        db,
        phoneCalendar: PhoneCalendarRepository(db, service: phone),
        day: day,
      );
      await _settle(tester);
      expect(find.textContaining('Nothing planned'), findsOneWidget);

      await tester.tap(find.byTooltip("Your tablet's calendar"));
      await _settle(tester);
      expect(find.text('Show it in the planner'), findsOneWidget);
      await tester.tap(find.text('Show it in the planner'));
      await _settle(tester);
      expect(phone.asked, 1);
      expect(find.text('Calendars'), findsOneWidget);
      expect(find.text('student@example.com'), findsOneWidget);

      // Holidays hidden, then shown again.
      await tester.tap(find.widgetWithText(CheckboxListTile, 'Holidays'));
      await _settle(tester);
      await tester.tapAt(const Offset(20, 20));
      await _settle(tester);
      expect(find.text('Org meeting'), findsOneWidget);
      expect(find.text('Founding Day'), findsNothing);
      expect(find.textContaining('4:00 PM – 5:00 PM · School'), findsOneWidget);
      expect(find.text('Room 204'), findsOneWidget);

      await tester.tap(find.byTooltip("Your tablet's calendar"));
      await _settle(tester);
      await tester.tap(find.widgetWithText(CheckboxListTile, 'Holidays'));
      await _settle(tester);
      await tester.tapAt(const Offset(20, 20));
      await _settle(tester);
      expect(find.text('Founding Day'), findsOneWidget);
      expect(find.textContaining('All day · Holidays'), findsOneWidget);

      // Tapping one opens it in the phone's calendar app.
      await tester.tap(find.text('Org meeting'));
      await _settle(tester);
      expect(phone.shown, ['a@1']);
      expect(await PlannerRepository(db).items(), isEmpty);

      // Turned off, it goes, and the phone's settings can take back the OK.
      await tester.tap(find.byTooltip("Your tablet's calendar"));
      await _settle(tester);
      await tester.tap(find.text('Show it in the planner'));
      await _settle(tester);
      expect(
        find.text('LockIn Z may still read your calendar.'),
        findsOneWidget,
      );
      await tester.tap(find.text('Settings'));
      await _settle(tester);
      expect(phone.settingsOpened, 1);
      await tester.tapAt(const Offset(20, 20));
      await _settle(tester);
      expect(find.text('Org meeting'), findsNothing);
      expect(find.text('Founding Day'), findsNothing);
    },
  );

  testWidgetsWithDatabase(
    "the phone's calendar stays off when the phone says no",
    (tester, db) async {
      final phone = FakePhoneCalendar(answer: CalendarAccess.notAsked);
      await _pumpPlanner(
        tester,
        db,
        phoneCalendar: PhoneCalendarRepository(db, service: phone),
      );
      await _settle(tester);
      await tester.tap(find.byTooltip("Your tablet's calendar"));
      await _settle(tester);
      await tester.tap(find.text('Show it in the planner'));
      await _settle(tester);
      expect(
        find.text("Without your OK, LockIn Z can't show your calendar."),
        findsOneWidget,
      );
      expect(
        tester.widget<SwitchListTile>(find.byType(SwitchListTile)).value,
        isFalse,
      );

      // Turned down for good: only the phone's settings can allow it.
      phone.allowed = CalendarAccess.denied;
      await tester.tap(find.text('Show it in the planner'));
      await _settle(tester);
      expect(
        find.text("LockIn Z isn't allowed to read your calendar."),
        findsOneWidget,
      );
      expect(phone.asked, 1);
      expect((await PhoneCalendarRepository(db).settings()).on, isFalse);
    },
  );

  testWidgetsWithDatabase(
    'adds an exam with a reminder, ticks off a to-do, and links a notebook',
    (tester, db) async {
      final biology = await NotebookRepository(db).createNotebook('Biology');
      final reminders = await _pumpPlanner(tester, db);
      expect(find.textContaining('Nothing planned'), findsOneWidget);

      await tester.tap(find.text('Add'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, 'Cell quiz');
      await tester.tap(find.text('Exam'));
      await tester.tap(find.text('All day'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('No reminder'));
      await tester.pumpAndSettle();
      // What lasts all day has a time to remind at.
      expect(find.text('When it starts'), findsNothing);
      await tester.tap(find.text('On the day').last);
      await tester.pumpAndSettle();
      expect(find.text('8:00 AM'), findsOneWidget);
      await tester.tap(find.text('None'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Biology').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();

      expect(find.text('Cell quiz'), findsNWidgets(2)); // Day and coming up.
      expect(find.text('Today'), findsWidgets);
      final item = (await PlannerRepository(db).items()).single;
      expect(item.kind, PlanKind.exam);
      expect(item.allDay, isTrue);
      expect(item.remindBefore, const DayReminder(0).before);
      expect(item.notebookId, biology.id);
      expect(reminders.askedToNotify, 1);

      await tester.tap(find.widgetWithText(TextButton, 'Biology'));
      await tester.pumpAndSettle();
      expect(find.text('Editor for ${biology.id}'), findsOneWidget);
    },
  );

  testWidgetsWithDatabase('a to-do is ticked off when done', (
    tester,
    db,
  ) async {
    final now = DateTime.now().toUtc();
    await PlannerRepository(db).add(
      PlanItem(
        id: '',
        title: 'Read chapter 3',
        kind: PlanKind.todo,
        startsAt: now,
        createdAt: now,
        updatedAt: now,
      ),
    );
    await _pumpPlanner(tester, db);

    await tester.tap(find.bySemanticsLabel('Done: Read chapter 3'));
    await tester.pumpAndSettle();
    expect((await PlannerRepository(db).items()).single.done, isTrue);
  });

  testWidgetsWithDatabase('an entry can be for one of the subjects', (
    tester,
    db,
  ) async {
    final math = await SubjectRepository(db)
        .save(const Subject(id: '', name: 'Math', color: 0xFF1E5BD8));
    final now = DateTime.now().toUtc();
    await PlannerRepository(db).add(
      PlanItem(
        id: '',
        title: 'Quiz review',
        kind: PlanKind.study,
        startsAt: now,
        createdAt: now,
        updatedAt: now,
      ),
    );
    await _pumpPlanner(tester, db);

    await tester.tap(find.text('Quiz review').first);
    await tester.pumpAndSettle();
    final subject = find.widgetWithText(
      DropdownButtonFormField<String?>,
      'Subject',
    );
    await tester.ensureVisible(subject);
    await tester.tap(subject);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Math').last);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Save'));
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect((await PlannerRepository(db).items()).single.subjectId, math.id);
    expect(find.textContaining('Study · Math'), findsWidgets);
  });

  testWidgetsWithDatabase('an entry named after its subject says it once', (
    tester,
    db,
  ) async {
    final math = await SubjectRepository(db)
        .save(const Subject(id: '', name: 'Math', color: 0xFF1E5BD8));
    final now = DateTime.now().toUtc();
    await PlannerRepository(db).add(
      PlanItem(
        id: '',
        title: 'Math',
        kind: PlanKind.lesson,
        subjectId: math.id,
        startsAt: now,
        createdAt: now,
        updatedAt: now,
      ),
    );
    await _pumpPlanner(tester, db);

    expect(find.textContaining('Class · Math'), findsNothing);
    expect(find.textContaining('Class'), findsWidgets);
  });

  testWidgetsWithDatabase(
    'a class gets an alarm, and the next one shows with what it needs',
    (tester, db) async {
      final alarms = FakeAlarms();
      final now = DateTime.now();
      final tomorrow = DateTime(now.year, now.month, now.day + 1, 9);
      await PlannerRepository(db).add(
        PlanItem(
          id: '',
          title: 'Biology',
          kind: PlanKind.lesson,
          startsAt: tomorrow.toUtc(),
          remindBefore: const Duration(hours: 1),
          createdAt: now.toUtc(),
          updatedAt: now.toUtc(),
        ),
      );
      final reminders = await _pumpPlanner(
        tester,
        db,
        alarms: alarms,
        day: tomorrow,
      );
      await _settle(tester);
      expect(find.textContaining('Class · Reminder 8:00 AM'), findsOneWidget);
      expect(find.textContaining('Next alarm'), findsNothing);
      expect(reminders.scheduled, hasLength(1));

      await tester.tap(find.text('Biology'));
      await _settle(tester);
      await tester.ensureVisible(find.text('Ring like an alarm'));
      await tester.tap(find.text('Ring like an alarm'));
      await _settle(tester);
      await tester.ensureVisible(find.text('Save'));
      await tester.tap(find.text('Save'));
      await _settle(tester);
      expect(find.textContaining('Class · Alarm 8:00 AM'), findsOneWidget);
      expect(find.text('Next alarm: tomorrow, 8:00 AM'), findsOneWidget);
      expect(find.text('Class: Biology'), findsOneWidget);
      expect(reminders.scheduled, isEmpty);
      expect(
        alarms.ringing.single.at,
        tomorrow.subtract(const Duration(hours: 1)).toUtc(),
      );

      // The phone doesn't let it ring: said once the app comes back.
      alarms.phone = const AlarmState(canRing: false);
      tester.binding
        ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
        ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await _settle(tester);
      await tester.tap(find.text("Alarms can't ring yet"));
      await _settle(tester);
      expect(find.text('Allow'), findsOneWidget);
      alarms.phone = const AlarmState();
      await tester.tapAt(const Offset(20, 20));
      await _settle(tester);
      expect(find.text("Alarms can't ring yet"), findsNothing);

      // Or hardly anyone could hear it.
      alarms.phone = const AlarmState(volume: 0.1);
      tester.binding
        ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
        ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await _settle(tester);
      await tester.tap(find.text('Your alarm volume is low'));
      await _settle(tester);
      await tester.tap(find.text('Turn up'));
      await _settle(tester);
      expect(alarms.turnedUp, 1);
      await tester.tapAt(const Offset(20, 20));
      await _settle(tester);
      expect(find.text('Your alarm volume is low'), findsNothing);

      // No class that day: no alarm.
      await tester.tap(find.widgetWithText(TextButton, 'No class'));
      await _settle(tester);
      expect(alarms.ringing, isEmpty);
      expect(find.textContaining('Next alarm'), findsNothing);
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
    },
  );

  testWidgetsWithDatabase('what is added rings, unless the user says not to', (
    tester,
    db,
  ) async {
    final alarms = FakeAlarms();
    final now = DateTime.now();
    final tomorrow = DateTime(now.year, now.month, now.day + 1);
    final reminders = await _pumpPlanner(
      tester,
      db,
      alarms: alarms,
      day: tomorrow,
    );
    Future<void> add(String title, {bool allDay = false}) async {
      await tester.tap(find.text('Add'));
      await _settle(tester);
      await tester.enterText(find.byType(TextField).first, title);
      if (allDay) await tester.tap(find.text('All day').last);
      await _settle(tester);
      await tester.ensureVisible(find.text('No reminder'));
      await tester.tap(find.text('No reminder'));
      await _settle(tester);
      await tester.tap(
        find.text(allDay ? '1 day before' : '30 minutes before').last,
      );
      await _settle(tester);
    }

    Future<void> save() async {
      await tester.ensureVisible(find.text('Save'));
      await tester.tap(find.text('Save'));
      await _settle(tester);
    }

    await add('Review');
    expect(find.text('Rings tomorrow at 8:30 AM.'), findsOneWidget);
    // The keyboard stays closed, rather than cover what was picked.
    expect(tester.testTextInput.isVisible, isFalse);
    expect(reminders.askedToNotify, 1);
    await save();
    expect(alarms.ringing.single.title, 'Study: Review');
    expect(find.textContaining('Alarm 8:30 AM'), findsOneWidget);

    // One to be quiet about.
    await add('Read');
    await tester.ensureVisible(find.text('Ring like an alarm'));
    await tester.tap(find.text('Ring like an alarm'));
    await _settle(tester);
    expect(find.text('Comes tomorrow at 8:30 AM.'), findsOneWidget);
    await save();
    expect(alarms.ringing, hasLength(1));
    expect(find.textContaining('Reminder 8:30 AM'), findsOneWidget);

    // Today at 8:00 AM, for the whole of tomorrow.
    await add('Fair', allDay: true);
    await tester.tap(find.text('8:00 AM'));
    await _settle(tester);
    await tester.tap(find.text('Cancel').last);
    await _settle(tester);
    await save();
    final fair = (await PlannerRepository(
      db,
    ).items()).singleWhere((item) => item.title == 'Fair');
    expect(fair.remindBefore, const DayReminder(1).before);
    expect(fair.alarm, isTrue);

    // Not any more, from here on.
    await tester.tap(find.byTooltip('Alarms'));
    await _settle(tester);
    await tester.tap(find.text('New reminders ring'));
    await _settle(tester);
    await tester.tapAt(const Offset(20, 20));
    await _settle(tester);
    await add('Nap');
    expect(find.text('Comes tomorrow at 8:30 AM.'), findsOneWidget);
  });

  testWidgetsWithDatabase(
    'a reminder says when it is too late, or during a class',
    (tester, db) async {
      final alarms = FakeAlarms();
      final now = DateTime.now();
      final tomorrow = DateTime(now.year, now.month, now.day + 1);
      PlanItem item(String title, DateTime start) => PlanItem(
        id: '',
        title: title,
        kind: PlanKind.lesson,
        startsAt: start.toUtc(),
        endsAt: start.add(const Duration(hours: 1)).toUtc(),
        remindBefore: const Duration(minutes: 30),
        alarm: true,
        createdAt: now.toUtc(),
        updatedAt: now.toUtc(),
      );
      final planner = PlannerRepository(db);
      await planner.add(
        item('Biology', tomorrow.add(const Duration(hours: 8))),
      );
      await planner.add(item('Math', tomorrow.add(const Duration(hours: 9))));
      await planner.add(
        item('Yesterday', tomorrow.subtract(const Duration(hours: 40))),
      );
      await _pumpPlanner(tester, db, alarms: alarms, day: tomorrow);
      await _settle(tester);
      expect(find.textContaining('Alarm 7:30 AM'), findsOneWidget);
      expect(
        find.textContaining('Reminder 8:30 AM (during a class)'),
        findsOneWidget,
      );
      expect(alarms.ringing.map((alarm) => alarm.title), ['Class: Biology']);

      // The user wants it all the same.
      await tester.tap(find.byTooltip('Alarms'));
      await _settle(tester);
      await tester.tap(find.text('Ring during classes too'));
      await _settle(tester);
      await tester.tapAt(const Offset(20, 20));
      await _settle(tester);
      expect(find.textContaining('Alarm 8:30 AM'), findsOneWidget);
      expect(alarms.ringing.map((alarm) => alarm.title), [
        'Class: Biology',
        'Class: Math',
      ]);

      tester
          .element(find.text('Biology'))
          .read<PlannerViewModel>()
          .selectDay(DateTime(now.year, now.month, now.day - 1));
      await _settle(tester);
      await tester.tap(find.text('Yesterday'));
      await _settle(tester);
      expect(
        find.text('Too late for this one: its time has passed.'),
        findsOneWidget,
      );
    },
  );

  testWidgetsWithDatabase('phones have the rest of the buttons in a menu', (
    tester,
    db,
  ) async {
    await _pumpPlanner(
      tester,
      db,
      alarms: FakeAlarms(),
      phoneCalendar: PhoneCalendarRepository(db, service: FakePhoneCalendar()),
      size: const Size(360, 800),
    );
    expect(tester.takeException(), isNull);
    expect(find.byTooltip('Alarms'), findsOneWidget);
    expect(find.byTooltip('Kinds and colors'), findsNothing);
    await tester.tap(find.byTooltip('More'));
    await _settle(tester);
    expect(find.text("Your phone's calendar"), findsOneWidget);
    await tester.tap(find.text('Kinds and colors'));
    await _settle(tester);
    expect(find.text('New kind'), findsOneWidget);
  });

  testWidgetsWithDatabase(
    'an alarm the phone stopped is said until the user looks',
    (tester, db) async {
      final alarms = FakeAlarms()
        ..phone = AlarmState(
          silenced: (title: 'Class: Math', at: DateTime.utc(2026, 12, 21)),
        );
      await _pumpPlanner(tester, db, alarms: alarms);
      await _settle(tester);
      await tester.tap(find.text("An alarm didn't ring"));
      await _settle(tester);
      expect(find.textContaining('Class: Math'), findsOneWidget);
      await tester.tapAt(const Offset(20, 20));
      await _settle(tester);
      expect(find.text("An alarm didn't ring"), findsNothing);
    },
  );

  test('reminders are set for what comes, weekly ones ahead too', () async {
    final now = DateTime.utc(2026, 12, 20, 8);
    final reminders = FakeReminders();
    final repository = ReminderRepository(reminders, clock: () => now);
    PlanItem item(String title, DateTime start, {bool weekly = false}) =>
        PlanItem(
          id: title,
          title: title,
          kind: PlanKind.lesson,
          startsAt: start,
          repeat: weekly ? Repeat.weekly : null,
          remindBefore: const Duration(minutes: 10),
          createdAt: now,
          updatedAt: now,
        );

    await repository.syncPlanner([
      item('Past', now.subtract(const Duration(days: 1))),
      item('Soon', now.add(const Duration(hours: 2))),
      item('Weekly', now.add(const Duration(hours: 1)), weekly: true),
    ]);
    final titles = [
      for (final reminder in reminders.scheduled.values) reminder.title,
    ];
    expect(titles.where((t) => t == 'Class: Soon'), hasLength(1));
    expect(titles.where((t) => t == 'Class: Weekly'), hasLength(8));
    expect(titles, isNot(contains('Class: Past')));

    await repository.syncPlanner([]);
    expect(reminders.scheduled, isEmpty);
  });

  test('classes on days off get no reminders', () async {
    final now = DateTime(2026, 12, 20, 8);
    final reminders = FakeReminders();
    final repository = ReminderRepository(reminders, clock: () => now.toUtc());
    PlanItem item(
      String title,
      PlanKind kind,
      DateTime start, {
      bool allDay = false,
      Repeat? repeat,
    }) => PlanItem(
      id: title,
      title: title,
      kind: kind,
      startsAt: start.toUtc(),
      allDay: allDay,
      repeat: repeat,
      remindBefore: allDay ? null : const Duration(hours: 1),
      createdAt: now.toUtc(),
      updatedAt: now.toUtc(),
    );
    final biology = item(
      'Biology',
      PlanKind.lesson,
      DateTime(2026, 12, 21, 9),
      repeat: Repeat.weekly,
    );
    final exam = item('Midterm', PlanKind.exam, DateTime(2026, 12, 28, 13));
    final christmas = item(
      'Christmas break',
      PlanKind.dayOff,
      DateTime(2026, 12, 19),
      allDay: true,
      repeat: Repeat(every: RepeatEvery.day, until: DateTime(2027, 1, 3)),
    );

    await repository.syncPlanner([biology, exam, christmas]);
    final first = reminders.scheduled.values.toList()
      ..sort((a, b) => a.at.compareTo(b.at));
    // The exam stays, and the class rings again once the break is over.
    expect(first.first.title, 'Exam: Midterm');
    expect(first[1].title, 'Class: Biology');
    expect(first[1].at, DateTime(2027, 1, 4, 8).toUtc());

    // Taken back, the class rings again.
    await repository.syncPlanner([biology, exam]);
    expect(
      reminders.scheduled.values.map((reminder) => reminder.at),
      contains(DateTime(2026, 12, 21, 8).toUtc()),
    );
  });

  group('days off', () {
    // A Monday.
    final day = DateTime(2027, 1, 11);
    Future<void> addClass(AppDatabase db, {String? subjectId}) =>
        PlannerRepository(db).add(
          PlanItem(
            id: '',
            title: 'Cell biology',
            kind: PlanKind.lesson,
            startsAt: DateTime(2027, 1, 4, 9).toUtc(),
            repeat: Repeat.weekly,
            subjectId: subjectId,
            createdAt: day,
            updatedAt: day,
          ),
        );

    /// Whether the entry called [title] is crossed out.
    bool isCrossed(WidgetTester tester, [String title = 'Cell biology']) =>
        tester.widget<Text>(find.text(title)).style?.decoration ==
        TextDecoration.lineThrough;

    testWidgetsWithDatabase('one tap says there is no class on a day', (
      tester,
      db,
    ) async {
      await addClass(db);
      await _pumpPlanner(tester, db, day: day);
      expect(isCrossed(tester), isFalse);

      await tester.tap(find.widgetWithText(TextButton, 'No class'));
      await _settle(tester);
      expect(
        find.text('No class on Mon, Jan 11. Class reminders stay quiet.'),
        findsOneWidget,
      );
      final off = (await PlannerRepository(
        db,
      ).items()).singleWhere((item) => item.kind.isDayOff);
      expect(off.occursOn(day), isTrue);
      expect(off.allDay, isTrue);
      expect(isCrossed(tester), isTrue);
      expect(find.textContaining('No class · 9:00 AM'), findsOneWidget);
      // It says so once, and isn't offered again.
      expect(find.widgetWithText(TextButton, 'No class'), findsNothing);
      expect(
        find.bySemanticsLabel(RegExp('January 11, 2027, no class')),
        findsOneWidget,
      );

      await tester.tap(find.text('Undo'));
      await _settle(tester);
      expect(await PlannerRepository(db).items(), hasLength(1));
      expect(isCrossed(tester), isFalse);
      expect(find.widgetWithText(TextButton, 'No class'), findsOneWidget);
    });

    testWidgetsWithDatabase('Undo is for the day marked last', (
      tester,
      db,
    ) async {
      await addClass(db);
      await _pumpPlanner(tester, db, day: day);
      await tester.tap(find.widgetWithText(TextButton, 'No class'));
      await _settle(tester);
      await tester.tap(find.text('18'));
      await _settle(tester);
      await tester.tap(find.widgetWithText(TextButton, 'No class'));
      await _settle(tester);
      expect(find.textContaining('No class on Mon, Jan 11.'), findsNothing);
      expect(find.textContaining('No class on Mon, Jan 18.'), findsOneWidget);

      await tester.tap(find.text('Undo'));
      await _settle(tester);
      final off = (await PlannerRepository(
        db,
      ).items()).singleWhere((item) => item.kind.isDayOff);
      expect(off.occursOn(day), isTrue);
    });

    testWidgetsWithDatabase('a break has a last day, and needs no reason', (
      tester,
      db,
    ) async {
      await addClass(db);
      await _pumpPlanner(tester, db, day: day);
      await tester.tap(find.text('Add'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ChoiceChip, 'No class'));
      await tester.pumpAndSettle();
      // All day, with nothing to remind of.
      expect(
        tester
            .widget<SwitchListTile>(
              find.widgetWithText(SwitchListTile, 'All day'),
            )
            .value,
        isTrue,
      );
      expect(find.text('Reminder'), findsNothing);
      expect(find.text('Reason (optional)'), findsOneWidget);

      await tester.ensureVisible(find.text('For this day only'));
      await tester.tap(find.text('For this day only'));
      await tester.pumpAndSettle();
      // The date picker's, over the planner's own month.
      await tester.tap(find.text('20').last);
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      expect(find.text('Until Wednesday, January 20, 2027'), findsOneWidget);
      // That's how it repeats, so that isn't asked as well.
      expect(find.text('Repeats'), findsNothing);
      await tester.ensureVisible(find.text('Save'));
      await tester.tap(find.text('Save'));
      await _settle(tester);

      final off = (await PlannerRepository(
        db,
      ).items()).singleWhere((item) => item.kind.isDayOff);
      expect(off.title, 'No class');
      expect(off.lastDate, DateTime(2027, 1, 20));
      expect(find.text('All day · Jan 11 – Jan 20'), findsOneWidget);
      expect(isCrossed(tester), isTrue);

      // A reason can be given later, with nothing to erase first.
      await tester.tap(find.text('All day · Jan 11 – Jan 20'));
      await tester.pumpAndSettle();
      final reason = find.byType(TextField).first;
      expect(tester.widget<TextField>(reason).controller!.text, isEmpty);
      await tester.enterText(reason, 'Semestral break');
      await tester.ensureVisible(find.text('Save'));
      await tester.tap(find.text('Save'));
      await _settle(tester);
      expect(find.text('Semestral break'), findsOneWidget);
      expect(find.text('All day · No class · Jan 11 – Jan 20'), findsOneWidget);
    });

    testWidgetsWithDatabase('a day off can be for one subject', (
      tester,
      db,
    ) async {
      final subject = await SubjectRepository(db)
          .save(const Subject(id: '', name: 'Biology', color: 0xFF2E7D32));
      await addClass(db, subjectId: subject.id);
      await PlannerRepository(db).add(
        PlanItem(
          id: '',
          title: 'Chemistry',
          kind: PlanKind.lesson,
          startsAt: DateTime(2027, 1, 11, 13).toUtc(),
          createdAt: day,
          updatedAt: day,
        ),
      );
      await _pumpPlanner(tester, db, day: day);
      await tester.tap(find.text('Add'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, 'Teacher is away');
      await tester.tap(find.widgetWithText(ChoiceChip, 'No class'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('All of them'));
      await tester.tap(find.text('All of them'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Biology').last);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Save'));
      await tester.tap(find.text('Save'));
      await _settle(tester);

      expect(find.text('Teacher is away'), findsOneWidget);
      expect(find.text('All day · No class · Only Biology'), findsOneWidget);
      expect(isCrossed(tester), isTrue);
      expect(isCrossed(tester, 'Chemistry'), isFalse);
      // The other class can still be marked.
      expect(find.widgetWithText(TextButton, 'No class'), findsOneWidget);
    });

    testWidgetsWithDatabase('the user picks which kinds are off', (
      tester,
      db,
    ) async {
      final repository = PlannerRepository(db);
      await repository.add(
        PlanItem(
          id: '',
          title: 'Midterm',
          kind: PlanKind.exam,
          startsAt: DateTime(2027, 1, 11, 9).toUtc(),
          remindBefore: const Duration(hours: 1),
          createdAt: day,
          updatedAt: day,
        ),
      );
      await _pumpPlanner(tester, db, day: day);
      // Nothing that day would be off.
      expect(find.widgetWithText(TextButton, 'No class'), findsNothing);

      await tester.tap(find.byTooltip('Kinds and colors'));
      await tester.pumpAndSettle();
      expect(find.text("Off when there's no class"), findsOneWidget);
      await tester.tap(find.text('Exam'));
      await tester.pumpAndSettle();
      final choice = find.widgetWithText(
        SwitchListTile,
        "Off when there's no class",
      );
      await tester.ensureVisible(choice);
      await tester.tap(choice);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect((await repository.items()).single.kind.stopsOnDaysOff, isTrue);
      await tester.tapAt(const Offset(640, 20));
      await _settle(tester);
      expect(find.widgetWithText(TextButton, 'No class'), findsOneWidget);
    });
  });

  testWidgetsWithDatabase('a class repeats on two weekdays until a date', (
    tester,
    db,
  ) async {
    await _pumpPlanner(tester, db);
    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'Capstone');
    await tester.tap(find.text('Class'));
    await tester.tap(find.text("Doesn't repeat"));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Every week').last);
    await tester.pumpAndSettle();
    final today = DateTime.now();
    final other = today.weekday == DateTime.thursday
        ? DateTime.monday
        : DateTime.thursday;
    await tester.tap(find.text(Repeat.weekdayNames[other - 1].substring(0, 3)));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('No end'));
    await tester.tap(find.text('No end'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Save'));
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    final item = (await PlannerRepository(db).items()).single;
    final repeat = item.repeat!;
    expect(repeat.every, RepeatEvery.week);
    expect(repeat.weekdays, {today.weekday, other});
    expect(repeat.until, isNotNull);
    expect(item.repeats, isTrue);
    expect(find.textContaining('Every week on'), findsOneWidget);
  });

  test('every way to repeat is kept in the database', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final repository = PlannerRepository(db);
    final now = DateTime.utc(2026, 12, 21);
    final repeat = const Repeat(
      every: RepeatEvery.week,
      interval: 2,
      weekdays: {DateTime.monday, DateTime.thursday},
    ).copyWith(until: DateTime(2027, 5, 28));
    final added = await repository.add(
      PlanItem(
        id: '',
        title: 'Capstone',
        kind: PlanKind.lesson,
        startsAt: now,
        repeat: repeat,
        createdAt: now,
        updatedAt: now,
      ),
    );
    expect((await repository.items()).single.repeat, repeat);
    await repository.update(added.copyWith(repeat: null));
    expect((await repository.items()).single.repeat, isNull);

    // Entries from before keep repeating every week.
    await (db.update(db.planItems))
        .write(const PlanItemsCompanion(repeatsWeekly: Value(true)));
    expect((await repository.items()).single.repeat, Repeat.weekly);
  });

  test('starting the app sets reminders ahead again', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final now = DateTime.now().toUtc();
    await PlannerRepository(db).add(
      PlanItem(
        id: '',
        title: 'Capstone',
        kind: PlanKind.lesson,
        startsAt: now.add(const Duration(hours: 3)),
        repeat: Repeat.weekly,
        remindBefore: const Duration(hours: 1),
        createdAt: now,
        updatedAt: now,
      ),
    );
    final reminders = FakeReminders();
    ReminderRepository(reminders).moveOn(PlannerRepository(db));
    await pumpEventQueue();
    expect(reminders.scheduled, hasLength(8));
  });

  test('kinds can be renamed, added, moved and deleted', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final repository = PlannerRepository(db);
    final now = DateTime.utc(2026, 12, 21);
    expect(await repository.kinds(), PlanKind.builtIn);

    final org = await repository.saveKind(
      const PlanKind(id: '', label: '  Org meeting  ', color: 0xFF00796B),
    );
    expect(org.id, isNotEmpty);
    expect(org.label, 'Org meeting');
    await repository.add(
      PlanItem(
        id: '',
        title: 'Officers',
        kind: org,
        startsAt: now,
        createdAt: now,
        updatedAt: now,
      ),
    );
    await repository.saveKind(org.copyWith(label: 'Org', color: 0xFFD32F2F));
    final renamed = (await repository.items()).single.kind;
    expect(renamed.label, 'Org');
    expect(renamed.color, 0xFFD32F2F);

    await repository.moveKind(PlanKind.builtIn.length, 0);
    expect((await repository.kinds()).first, org);

    // Built-in kinds can only be hidden.
    await repository.deleteKind(PlanKind.exam.id);
    expect(await repository.kinds(), contains(PlanKind.exam));
    await repository.deleteKind(org.id);
    expect(await repository.kinds(), PlanKind.builtIn);
    expect((await repository.items()).single.kind, PlanKind.event);
  });

  test('an entry whose kind is gone still shows', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final repository = PlannerRepository(db);
    final now = DateTime.utc(2026, 12, 21);
    await repository.add(
      PlanItem(
        id: '',
        title: 'Restored',
        kind: const PlanKind(id: 'gone', label: 'Gone', color: 0xFF000000),
        startsAt: now,
        createdAt: now,
        updatedAt: now,
      ),
    );
    final kind = (await repository.items()).single.kind;
    expect(kind.id, 'gone');
    expect(kind.label, 'Other');
  });

  testWidgetsWithDatabase('the kinds can be changed from the planner', (
    tester,
    db,
  ) async {
    await _pumpPlanner(tester, db);
    await tester.tap(find.byTooltip('Kinds and colors'));
    await tester.pumpAndSettle();
    expect(find.text('Kinds and colors'), findsOneWidget);

    // Exam becomes Long test.
    await tester.tap(find.text('Exam'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Long test');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    // A kind of the user's own, ticked off when done.
    await tester.tap(find.text('New kind'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Org meeting');
    await tester.tap(find.text('Tick off when done'));
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    // Study isn't offered any more.
    await tester.tap(find.byTooltip('Hide Study'));
    await tester.pumpAndSettle();
    expect(find.text('Ticked off when done · Hidden'), findsOneWidget);
    await tester.tapAt(const Offset(640, 20));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();
    expect(find.text('Long test'), findsOneWidget);
    expect(find.text('Study'), findsNothing);
    await tester.enterText(find.byType(TextField).first, 'Officers');
    await tester.tap(find.text('Org meeting'));
    await tester.ensureVisible(find.text('Save'));
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    final item = (await PlannerRepository(db).items()).single;
    expect(item.kind.label, 'Org meeting');
    expect(item.kind.canBeDone, isTrue);
    expect(find.bySemanticsLabel('Done: Officers'), findsOneWidget);
  });
}
