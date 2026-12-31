import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/notebook_repository.dart';
import 'package:lockin_z/data/repositories/phone_calendar_repository.dart';
import 'package:lockin_z/data/repositories/planner_repository.dart';
import 'package:lockin_z/data/repositories/reminder_repository.dart';
import 'package:lockin_z/data/repositories/subject_repository.dart';
import 'package:lockin_z/data/services/alarms.dart';
import 'package:lockin_z/data/services/phone_calendar_service.dart';
import 'package:lockin_z/domain/models/day_reminder.dart';
import 'package:lockin_z/domain/models/phone_calendar.dart';
import 'package:lockin_z/domain/models/plan_item.dart';
import 'package:lockin_z/domain/models/repeat.dart';
import 'package:lockin_z/domain/models/subject.dart';
import 'package:lockin_z/ui/core/pick_field.dart';
import 'package:lockin_z/ui/core/problem_text.dart';
import 'package:lockin_z/ui/planner/view_models/planner_view_model.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../helpers/alarms.dart';
import '../../helpers/database.dart';
import '../../helpers/phone_calendar.dart';
import '../../helpers/planner.dart';
import '../../helpers/reminders.dart';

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
      await pumpPlanner(
        tester,
        db,
        phoneCalendar: PhoneCalendarRepository(db, service: phone),
        day: day,
      );
      await settle(tester);
      expect(find.textContaining('Nothing planned'), findsOneWidget);

      await openFromMenu(tester, "Your tablet's calendar");
      expect(find.text('Show it in LockIn Z'), findsOneWidget);
      await tester.tap(find.text('Show it in LockIn Z'));
      await settle(tester);
      expect(phone.asked, 1);
      expect(find.text('Calendars'), findsOneWidget);
      expect(find.text('student@example.com'), findsOneWidget);

      // Holidays hidden, then shown again.
      await tester.tap(find.widgetWithText(CheckboxListTile, 'Holidays'));
      await settle(tester);
      await tester.tapAt(const Offset(20, 20));
      await settle(tester);
      expect(find.text('Org meeting'), findsOneWidget);
      expect(find.text('Founding Day'), findsNothing);
      for (final words in ['4:00 PM', '5:00 PM', 'School']) {
        expect(inRow('Org meeting', words), findsOneWidget);
      }
      expect(find.text('Room 204'), findsOneWidget);

      await openFromMenu(tester, "Your tablet's calendar");
      await tester.tap(find.widgetWithText(CheckboxListTile, 'Holidays'));
      await settle(tester);
      await tester.tapAt(const Offset(20, 20));
      await settle(tester);
      expect(find.text('Founding Day'), findsOneWidget);
      expect(inRow('Founding Day', 'All day'), findsOneWidget);
      expect(inRow('Founding Day', 'Holidays'), findsOneWidget);

      // Tapping one opens it in the phone's calendar app.
      await tester.tap(find.text('Org meeting'));
      await settle(tester);
      expect(phone.shown, ['a@1']);
      expect(await PlannerRepository(db).items(), isEmpty);

      // Turned off, it goes, and the phone's settings can take back the OK.
      await openFromMenu(tester, "Your tablet's calendar");
      await tester.tap(find.text('Show it in LockIn Z'));
      await settle(tester);
      expect(
        find.text('LockIn Z may still read your calendar.'),
        findsOneWidget,
      );
      await tester.tap(find.text('Settings'));
      await settle(tester);
      expect(phone.settingsOpened, 1);
      await tester.tapAt(const Offset(20, 20));
      await settle(tester);
      expect(find.text('Org meeting'), findsNothing);
      expect(find.text('Founding Day'), findsNothing);
    },
  );

  testWidgetsWithDatabase(
    "the phone's calendars are folded under their accounts",
    (tester, db) async {
      PhoneCalendar calendar(String id, String name, String? account) =>
          PhoneCalendar(
            id: id,
            name: name,
            account: account,
            color: 0xFF3F51B5,
          );
      final phone = FakePhoneCalendar(
        allowed: CalendarAccess.allowed,
        calendars: [
          calendar('1', 'me@example.com', 'me@example.com'),
          calendar('2', 'Family', 'me@example.com'),
          calendar('3', 'Birthdays', 'me@example.com'),
          calendar('4', 'Classes', 'school@example.com'),
          calendar('5', 'Org', 'school@example.com'),
          calendar('6', 'one@example.com', 'one@example.com'),
          calendar('7', 'Notes', null),
        ],
      );
      final repository = PhoneCalendarRepository(db, service: phone);
      await repository.saveSettings(
        const PhoneCalendarSettings(on: true, choices: {'3': false}),
      );
      await pumpPlanner(tester, db, phoneCalendar: repository);
      await settle(tester);
      await openFromMenu(tester, "Your tablet's calendar");
      Future<Set<String>> shown() async {
        final settings = await repository.settings();
        return {
          for (final each in phone.calendarList)
            if (settings.shows(each)) each.id,
        };
      }

      Checkbox box(String account) => tester.widget<Checkbox>(
        find.byWidgetPredicate(
          (widget) =>
              widget is Checkbox &&
              widget.semanticLabel == 'All calendars of $account',
        ),
      );

      // An account's calendars show once it's opened. One with a single
      // calendar is only that.
      expect(find.text('2 of 3 shown'), findsOneWidget);
      expect(find.text('All 2 shown'), findsOneWidget);
      expect(find.text('Family'), findsNothing);
      expect(find.text('Classes'), findsNothing);
      expect(
        find.widgetWithText(CheckboxListTile, 'one@example.com'),
        findsOneWidget,
      );
      expect(find.widgetWithText(CheckboxListTile, 'Notes'), findsOneWidget);
      expect(find.text('On this tablet'), findsOneWidget);
      expect(box('me@example.com').value, isNull);
      expect(box('school@example.com').value, isTrue);

      await tester.tap(find.text('me@example.com'));
      await settle(tester);
      expect(find.text('Main calendar'), findsOneWidget);
      await tester.tap(find.widgetWithText(CheckboxListTile, 'Family'));
      await settle(tester);
      expect(find.text('1 of 3 shown'), findsOneWidget);
      expect(await shown(), {'1', '4', '5', '6', '7'});

      // All of an account's at once: on first, then off.
      Future<void> tapBox(String account) async {
        await tester.tap(find.byWidget(box(account)));
        await settle(tester);
      }

      await tapBox('me@example.com');
      expect(find.text('All 3 shown'), findsOneWidget);
      expect(await shown(), {'1', '2', '3', '4', '5', '6', '7'});
      await tapBox('me@example.com');
      expect(find.text('None of 3 shown'), findsOneWidget);
      expect(await shown(), {'4', '5', '6', '7'});
      await tapBox('school@example.com');
      expect(await shown(), {'6', '7'});
    },
  );

  testWidgetsWithDatabase("one account's calendars show at once", (
    tester,
    db,
  ) async {
    PhoneCalendar calendar(String id, String name) => PhoneCalendar(
      id: id,
      name: name,
      account: 'me@example.com',
      color: 0xFF3F51B5,
    );
    final repository = PhoneCalendarRepository(
      db,
      service: FakePhoneCalendar(
        allowed: CalendarAccess.allowed,
        calendars: [calendar('1', 'me@example.com'), calendar('2', 'Family')],
      ),
    );
    await repository.saveSettings(const PhoneCalendarSettings(on: true));
    await pumpPlanner(tester, db, phoneCalendar: repository);
    await settle(tester);
    await openFromMenu(tester, "Your tablet's calendar");
    expect(find.text('me@example.com'), findsOneWidget);
    expect(find.byType(ExpansionTile), findsNothing);
    expect(
      find.widgetWithText(CheckboxListTile, 'Main calendar'),
      findsOneWidget,
    );
    expect(find.widgetWithText(CheckboxListTile, 'Family'), findsOneWidget);
  });

  testWidgetsWithDatabase(
    "the phone's calendar stays off when the phone says no",
    (tester, db) async {
      final phone = FakePhoneCalendar(answer: CalendarAccess.notAsked);
      await pumpPlanner(
        tester,
        db,
        phoneCalendar: PhoneCalendarRepository(db, service: phone),
      );
      await settle(tester);
      await openFromMenu(tester, "Your tablet's calendar");
      await tester.tap(find.text('Show it in LockIn Z'));
      await settle(tester);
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
      await tester.tap(find.text('Show it in LockIn Z'));
      await settle(tester);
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
      final reminders = await pumpPlanner(tester, db, clock: earlyToday);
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
      // The letters of tests are very wide, so the form is long.
      await tester.ensureVisible(find.text('Save'));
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

  testWidgetsWithDatabase('another month shows a day of its own', (
    tester,
    db,
  ) async {
    await pumpPlanner(
      tester,
      db,
      day: DateTime(2027, 1, 12),
      clock: () => DateTime(2027, 1, 4),
    );
    expect(find.text('Tuesday, January 12, 2027'), findsOneWidget);
    await tester.tap(find.byTooltip('Next month'));
    await settle(tester);
    expect(find.text('February 2027'), findsOneWidget);
    expect(find.text('Monday, February 1, 2027'), findsOneWidget);
    // Back in the month with today, it's today.
    await tester.tap(find.byTooltip('Previous month'));
    await settle(tester);
    expect(find.text('January 2027'), findsOneWidget);
    // The button that goes there, and over the plans.
    expect(find.text('Today'), findsNWidgets(2));
  });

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
    await pumpPlanner(tester, db);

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
    await pumpPlanner(tester, db);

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
    await pumpPlanner(tester, db);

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
      final reminders = await pumpPlanner(
        tester,
        db,
        alarms: alarms,
        day: tomorrow,
      );
      await settle(tester);
      expect(inRow('Biology', 'Class'), findsOneWidget);
      expect(inRow('Biology', '8:00 AM'), findsOneWidget);
      expect(reminderInRow('Biology', 'Reminder'), findsOneWidget);
      expect(find.textContaining('Next alarm'), findsNothing);
      expect(reminders.scheduled, hasLength(1));

      await tester.tap(find.text('Biology'));
      await settle(tester);
      await tester.ensureVisible(find.text('Ring like an alarm'));
      await tester.tap(find.text('Ring like an alarm'));
      await settle(tester);
      await tester.ensureVisible(find.text('Save'));
      await tester.tap(find.text('Save'));
      await settle(tester);
      expect(inRow('Biology', '8:00 AM'), findsOneWidget);
      expect(reminderInRow('Biology', 'Alarm'), findsOneWidget);
      for (final words in ['Next alarm', 'Tomorrow', '8:00 AM']) {
        expect(inRow('Class: Biology', words), findsOneWidget);
      }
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
      await settle(tester);
      await tester.tap(find.text("Alarms can't ring yet"));
      await settle(tester);
      expect(find.text('Allow'), findsOneWidget);
      alarms.phone = const AlarmState();
      await tester.tapAt(const Offset(20, 20));
      await settle(tester);
      expect(find.text("Alarms can't ring yet"), findsNothing);

      // Or hardly anyone could hear it.
      alarms.phone = const AlarmState(volume: 0.1);
      tester.binding
        ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
        ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await settle(tester);
      await tester.tap(find.text('Your alarm volume is low'));
      await settle(tester);
      await tester.tap(find.text('Turn up'));
      await settle(tester);
      expect(alarms.turnedUp, 1);
      await tester.tapAt(const Offset(20, 20));
      await settle(tester);
      expect(find.text('Your alarm volume is low'), findsNothing);

      // No class that day: no alarm.
      await tester.tap(find.widgetWithText(TextButton, 'No class'));
      await settle(tester);
      expect(alarms.ringing, isEmpty);
      expect(find.textContaining('Next alarm'), findsNothing);
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
    },
  );

  testWidgetsWithDatabase('what comes up is in order of its day, the next '
      'alarm too', (tester, db) async {
    final now = DateTime.now();
    DateTime inDays(int days) =>
        DateTime(now.year, now.month, now.day + days, 9);
    final planner = PlannerRepository(db);
    Future<void> add(
      String title,
      PlanKind kind,
      int days, {
      bool alarm = false,
    }) => planner.add(
      PlanItem(
        id: '',
        title: title,
        kind: kind,
        startsAt: inDays(days).toUtc(),
        remindBefore: alarm ? const Duration(hours: 1) : null,
        alarm: alarm,
        createdAt: now.toUtc(),
        updatedAt: now.toUtc(),
      ),
    );
    await add('Essay', PlanKind.due, 9);
    await add('Biology', PlanKind.lesson, 5, alarm: true);
    await add('Chapter quiz', PlanKind.exam, 2);
    await pumpPlanner(tester, db, alarms: FakeAlarms());
    await settle(tester);
    expect(inRow('Class: Biology', 'Next alarm'), findsOneWidget);
    double top(String words) => tester.getTopLeft(find.text(words)).dy;
    expect(top('Chapter quiz'), lessThan(top('Class: Biology')));
    expect(top('Class: Biology'), lessThan(top('Essay')));
  });

  testWidgetsWithDatabase('what is added rings, unless the user says not to', (
    tester,
    db,
  ) async {
    final alarms = FakeAlarms();
    final now = earlyToday();
    final tomorrow = DateTime(now.year, now.month, now.day + 1);
    final reminders = await pumpPlanner(
      tester,
      db,
      alarms: alarms,
      clock: earlyToday,
      day: tomorrow,
    );
    Future<void> add(String title, {bool allDay = false}) async {
      await tester.tap(find.text('Add'));
      await settle(tester);
      await tester.enterText(find.byType(TextField).first, title);
      if (allDay) await tester.tap(find.text('All day').last);
      await settle(tester);
      await tester.ensureVisible(find.text('No reminder'));
      await tester.tap(find.text('No reminder'));
      await settle(tester);
      await tester.tap(
        find.text(allDay ? '1 day before' : '30 minutes before').last,
      );
      await settle(tester);
    }

    Future<void> save() async {
      await tester.ensureVisible(find.text('Save'));
      await tester.tap(find.text('Save'));
      await settle(tester);
    }

    await add('Review');
    expect(find.text('Rings tomorrow at 8:30 AM.'), findsOneWidget);
    // The keyboard stays closed, rather than cover what was picked.
    expect(tester.testTextInput.isVisible, isFalse);
    expect(reminders.askedToNotify, 1);
    await save();
    expect(alarms.ringing.single.title, 'Study: Review');
    expect(inRow('Review', '8:30 AM'), findsOneWidget);
    expect(reminderInRow('Review', 'Alarm'), findsOneWidget);

    // One to be quiet about.
    await add('Read');
    await tester.ensureVisible(find.text('Ring like an alarm'));
    await tester.tap(find.text('Ring like an alarm'));
    await settle(tester);
    expect(find.text('Comes tomorrow at 8:30 AM.'), findsOneWidget);
    await save();
    expect(alarms.ringing, hasLength(1));
    expect(inRow('Read', '8:30 AM'), findsOneWidget);
    expect(reminderInRow('Read', 'Reminder'), findsOneWidget);

    // Today at 8:00 AM, for the whole of tomorrow.
    await add('Fair', allDay: true);
    await tester.tap(find.text('8:00 AM'));
    await settle(tester);
    await tester.tap(find.text('Cancel').last);
    await settle(tester);
    await save();
    final fair = (await PlannerRepository(
      db,
    ).items()).singleWhere((item) => item.title == 'Fair');
    expect(fair.remindBefore, const DayReminder(1).before);
    expect(fair.alarm, isTrue);

    // Not any more, from here on.
    await tester.tap(find.byTooltip('Alarms'));
    await settle(tester);
    await tester.tap(find.text('New reminders ring'));
    await settle(tester);
    await tester.tapAt(const Offset(20, 20));
    await settle(tester);
    await add('Nap');
    expect(find.text('Comes tomorrow at 8:30 AM.'), findsOneWidget);
  });

  testWidgetsWithDatabase(
    'a reminder says when it is during a class, and nothing of old ones',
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
      await pumpPlanner(tester, db, alarms: alarms, day: tomorrow);
      await settle(tester);
      expect(inRow('Biology', '7:30 AM'), findsOneWidget);
      expect(reminderInRow('Biology', 'Alarm'), findsOneWidget);
      expect(inRow('Math', '8:30 AM'), findsOneWidget);
      expect(reminderInRow('Math', 'Reminder during a class'), findsOneWidget);
      expect(alarms.ringing.map((alarm) => alarm.title), ['Class: Biology']);

      // The user wants it all the same.
      await tester.tap(find.byTooltip('Alarms'));
      await settle(tester);
      await tester.tap(find.text('Ring during classes too'));
      await settle(tester);
      await tester.tapAt(const Offset(20, 20));
      await settle(tester);
      expect(reminderInRow('Math', 'Alarm'), findsOneWidget);
      expect(alarms.ringing.map((alarm) => alarm.title), [
        'Class: Biology',
        'Class: Math',
      ]);

      tester
          .element(find.text('Biology'))
          .read<PlannerViewModel>()
          .selectDay(DateTime(now.year, now.month, now.day - 1));
      await settle(tester);
      await tester.tap(find.text('Yesterday'));
      await settle(tester);
      expect(find.text('30 minutes before'), findsOneWidget);
      expect(find.byType(ProblemText), findsNothing);
      // It's saved without a word, as its time stays as it was.
      await save(tester);
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.text('Edit'), findsNothing);
    },
  );

  group('before it is saved,', () {
    final day = DateTime(2027, 1, 12);
    late DateTime now;
    setUp(() => now = DateTime(2027, 1, 12, 13, 45));

    Future<PlannerRepository> openNew(
      WidgetTester tester,
      AppDatabase db, {
      Size size = const Size(1280, 800),
    }) async {
      await pumpPlanner(
        tester,
        db,
        alarms: FakeAlarms(),
        day: day,
        clock: () => now,
        size: size,
      );
      await tester.tap(find.text('Add'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, 'Biology quiz');
      // What's typed is scrolled into view once.
      await tester.pumpAndSettle();
      return PlannerRepository(db);
    }

    Finder choice(String text) => find.descendant(
      of: find.byWidgetPredicate((widget) => widget is DropdownMenuItem),
      matching: find.text(text),
    );

    testWidgetsWithDatabase("a time that's past can't be picked for an alarm", (
      tester,
      db,
    ) async {
      final repository = await openNew(tester, db);
      // It starts at 2:00 PM, in a quarter of an hour.
      final ring = find.widgetWithText(SwitchListTile, 'Ring like an alarm');
      await tester.ensureVisible(ring);
      await tester.tap(ring);
      await tester.pumpAndSettle();
      expect(find.text('15 minutes before'), findsOneWidget);
      expect(find.text('Rings today at 1:45 PM.'), findsOneWidget);

      await tester.tap(find.text('15 minutes before'));
      await tester.pumpAndSettle();
      await tester.tap(choice('30 minutes before · too late'));
      await tester.pumpAndSettle();
      // It's still open, with nothing picked.
      await tester.tap(choice('5 minutes before').last);
      await tester.pumpAndSettle();
      expect(find.text('Rings today at 1:55 PM.'), findsOneWidget);
      await save(tester);
      final item = (await repository.items()).single;
      expect(item.remindBefore, const Duration(minutes: 5));
      expect(item.rings, isTrue);
    });

    testWidgetsWithDatabase(
      "an alarm that can't ring any more is asked about",
      (tester, db) async {
        final repository = await openNew(tester, db);
        await setTime(tester, 'Starts', 4, 0);
        final ring = find.widgetWithText(SwitchListTile, 'Ring like an alarm');
        await tester.ensureVisible(ring);
        await tester.tap(ring);
        await tester.pumpAndSettle();
        expect(find.text('Rings today at 3:30 PM.'), findsOneWidget);

        // Earlier after all: the alarm's time has passed now.
        await setTime(tester, 'Starts', 2, 0);
        expect(
          find.text('Today at 1:30 PM has passed. Pick another one.'),
          findsOneWidget,
        );
        await save(tester);
        expect(find.text("This alarm won't ring"), findsOneWidget);
        expect(
          find.text('It was set for today at 1:30 PM, and that has passed.'),
          findsOneWidget,
        );
        await tester.tap(find.text('Change it'));
        await tester.pumpAndSettle();
        expect(await repository.items(), isEmpty);
        expect(find.byType(ProblemText).hitTestable(), findsOneWidget);

        await save(tester);
        await tester.tap(find.text('Save without it'));
        await settle(tester);
        final item = (await repository.items()).single;
        expect(item.startsAt, DateTime(2027, 1, 12, 14).toUtc());
        expect((item.remindBefore, item.alarm), (null, false));
      },
    );

    testWidgetsWithDatabase('what has started has no reminder to pick', (
      tester,
      db,
    ) async {
      await openNew(tester, db);
      await setTime(tester, 'Starts', 1, 0);
      expect(
        find.text("It has started already, so it can't remind you."),
        findsOneWidget,
      );
      final ring = find.widgetWithText(SwitchListTile, 'Ring like an alarm');
      expect(tester.widget<SwitchListTile>(ring).onChanged, isNull);
      await tester.ensureVisible(find.text('No reminder'));
      await tester.tap(find.text('No reminder'));
      await tester.pumpAndSettle();
      expect(choice('When it starts'), findsNothing);
      // Unless it happens again.
      await tester.ensureVisible(find.text("Doesn't repeat"));
      await tester.tap(find.text("Doesn't repeat"));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Every week').last);
      await tester.pumpAndSettle();
      expect(tester.widget<SwitchListTile>(ring).onChanged, isNotNull);
    });

    testWidgetsWithDatabase('an end before the start is told, and stays open', (
      tester,
      db,
    ) async {
      final repository = await openNew(tester, db, size: const Size(360, 640));
      // 3:00 at night, for 3:00 PM.
      await setTime(tester, 'Ends', 3, 0, am: true);
      const problem = "That's before it starts. Check AM and PM.";
      expect(find.text(problem), findsOneWidget);
      await save(tester);
      expect(await repository.items(), isEmpty);
      // It's what is in view, however far down the button is.
      expect(find.text(problem).hitTestable(), findsOneWidget);

      await tester.tap(find.byTooltip('No end'));
      await tester.pumpAndSettle();
      expect(find.text(problem), findsNothing);
      await setTime(tester, 'Starts', 9, 0);
      await setTime(tester, 'Ends', 12, 0, am: true);
      expect(find.text('The next day'), findsOneWidget);
      await save(tester);
      final item = (await repository.items()).single;
      expect(item.endsAt, DateTime(2027, 1, 13).toUtc());
      expect(inRow('Biology quiz', '12:00 AM'), findsOneWidget);

      // Opened and saved again, it still ends then.
      await tester.tap(find.text('Biology quiz'));
      await tester.pumpAndSettle();
      await save(tester);
      expect((await repository.items()).single.endsAt, item.endsAt);
    });

    testWidgetsWithDatabase("it can't stop repeating before it starts", (
      tester,
      db,
    ) async {
      final repository = PlannerRepository(db);
      await repository.add(
        PlanItem(
          id: '',
          title: 'Chemistry',
          kind: PlanKind.lesson,
          startsAt: DateTime(2027, 1, 12, 9).toUtc(),
          repeat: Repeat(every: RepeatEvery.day, until: DateTime(2027, 1, 14)),
          createdAt: day,
          updatedAt: day,
        ),
      );
      await pumpPlanner(tester, db, day: day, clock: () => now);
      await tester.tap(find.text('Chemistry'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tuesday, January 12, 2027'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('20').last);
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      final problem = find.text(
        "That's before it first happens, on Wed, Jan 20.",
      );
      expect(problem, findsOneWidget);
      await save(tester);
      expect(problem.hitTestable(), findsOneWidget);
      // Its calendar starts on that day, instead of failing.
      await tester.tap(find.text('Thu, Jan 14'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      expect(problem, findsNothing);
      await save(tester);
      expect(
        (await repository.items()).single.repeat!.until,
        DateTime(2027, 1, 20),
      );
    });
  });

  testWidgetsWithDatabase('a deleted entry can be put back as it was', (
    tester,
    db,
  ) async {
    final now = DateTime(2027, 1, 12, 7);
    final repository = PlannerRepository(db);
    final alarms = FakeAlarms();
    final added = await repository.add(
      PlanItem(
        id: '',
        title: 'Biology quiz',
        kind: PlanKind.study,
        startsAt: DateTime(2027, 1, 12, 9).toUtc(),
        endsAt: DateTime(2027, 1, 12, 10).toUtc(),
        note: 'Chapters 1 to 3',
        remindBefore: const Duration(minutes: 30),
        alarm: true,
        createdAt: now,
        updatedAt: now,
      ),
    );
    await pumpPlanner(
      tester,
      db,
      alarms: alarms,
      day: DateTime(2027, 1, 12),
      clock: () => now,
    );
    await settle(tester);
    expect(alarms.ringing, hasLength(1));
    await tester.tap(find.text('Biology quiz'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Delete'));
    await tester.tap(find.text('Delete'));
    await settle(tester);
    expect(await repository.items(), isEmpty);
    expect(alarms.ringing, isEmpty);
    expect(find.text('Deleted "Biology quiz".'), findsOneWidget);
    await tester.tap(find.text('Undo'));
    await settle(tester);
    final back = (await repository.items()).single;
    expect((back.id, back.note), (added.id, 'Chapters 1 to 3'));
    expect(
      (back.startsAt, back.endsAt, back.updatedAt),
      (added.startsAt, added.endsAt, added.updatedAt),
    );
    expect(alarms.ringing.map((alarm) => alarm.title), ['Study: Biology quiz']);
    expect(find.text('Biology quiz'), findsOneWidget);
  });

  testWidgetsWithDatabase('an entry closed half filled in is asked about', (
    tester,
    db,
  ) async {
    await pumpPlanner(tester, db);
    final sheet = find.byType(BottomSheet);
    Future<void> tapBeside() async {
      await tester.tapAt(const Offset(20, 20));
      await settle(tester);
    }

    Future<void> tap(Finder what) async {
      await tester.ensureVisible(what);
      await tester.tap(what);
      await settle(tester);
    }

    // Nothing was filled in.
    await tap(find.text('Add'));
    expect(sheet, findsOneWidget);
    await tapBeside();
    expect(sheet, findsNothing);

    for (final change in <Future<void> Function()>[
      () => tester.enterText(find.byType(TextField).first, 'Biology quiz'),
      () => tester.tap(find.widgetWithText(ChoiceChip, 'Exam')),
      () => tester.tap(find.text('All day').last),
    ]) {
      await tap(find.text('Add'));
      await change();
      await settle(tester);
      await tapBeside();
      expect(find.text('Close without saving?'), findsOneWidget);
      await tap(find.text('Keep editing'));
      expect(sheet, findsOneWidget);
      await tap(find.text('Cancel'));
      await tap(find.text("Don't save"));
      expect(sheet, findsNothing);
    }
    expect(await PlannerRepository(db).items(), isEmpty);

    // One that's there asks about what was changed, and only then.
    await tap(find.text('Add'));
    await tester.enterText(find.byType(TextField).first, 'Biology quiz');
    await save(tester);
    await tap(find.text('Biology quiz'));
    await tapBeside();
    expect(sheet, findsNothing);
    await tap(find.text('Biology quiz'));
    await tester.enterText(find.byType(TextField).first, 'Chemistry quiz');
    await settle(tester);
    await tapBeside();
    await tap(find.text("Don't save"));
    expect(sheet, findsNothing);
    expect(find.text('Biology quiz'), findsOneWidget);
  });

  testWidgetsWithDatabase('what is seldom used is in a menu', (
    tester,
    db,
  ) async {
    await pumpPlanner(
      tester,
      db,
      alarms: FakeAlarms(),
      phoneCalendar: PhoneCalendarRepository(db, service: FakePhoneCalendar()),
      size: const Size(360, 800),
    );
    expect(tester.takeException(), isNull);
    expect(find.byTooltip('Alarms'), findsOneWidget);
    await tester.tap(find.byTooltip('More'));
    await settle(tester);
    expect(find.text('Class schedule'), findsOneWidget);
    expect(find.text("Your phone's calendar"), findsOneWidget);
    await tester.tap(find.text('Categories'));
    await settle(tester);
    expect(find.text('New category'), findsOneWidget);
  });

  testWidgetsWithDatabase(
    'an alarm the phone stopped is said until the user looks',
    (tester, db) async {
      final alarms = FakeAlarms()
        ..phone = AlarmState(
          silenced: (title: 'Class: Math', at: DateTime.utc(2026, 12, 21)),
        );
      await pumpPlanner(tester, db, alarms: alarms);
      await settle(tester);
      await tester.tap(find.text("An alarm didn't ring"));
      await settle(tester);
      expect(find.textContaining('Class: Math'), findsOneWidget);
      await tester.tapAt(const Offset(20, 20));
      await settle(tester);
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
    // A Monday, too far from now to be coming up.
    final day = DateTime(2027, 1, 11);
    final now = DateTime(2026, 12);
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
      await pumpPlanner(tester, db, day: day, clock: () => now);
      expect(isCrossed(tester), isFalse);

      await tester.tap(find.widgetWithText(TextButton, 'No class'));
      await settle(tester);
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
      expect(inRow('Cell biology', 'No class · Class'), findsOneWidget);
      expect(inRow('Cell biology', '9:00 AM'), findsOneWidget);
      // It says so once, and isn't offered again.
      expect(find.widgetWithText(TextButton, 'No class'), findsNothing);
      expect(
        find.bySemanticsLabel(RegExp('January 11, 2027, no class')),
        findsOneWidget,
      );

      await tester.tap(find.text('Undo'));
      await settle(tester);
      expect(await PlannerRepository(db).items(), hasLength(1));
      expect(isCrossed(tester), isFalse);
      expect(find.widgetWithText(TextButton, 'No class'), findsOneWidget);
    });

    testWidgetsWithDatabase('Undo is for the day marked last', (
      tester,
      db,
    ) async {
      await addClass(db);
      await pumpPlanner(tester, db, day: day, clock: () => now);
      await tester.tap(find.widgetWithText(TextButton, 'No class'));
      await settle(tester);
      await tester.tap(find.text('18'));
      await settle(tester);
      await tester.tap(find.widgetWithText(TextButton, 'No class'));
      await settle(tester);
      expect(find.textContaining('No class on Mon, Jan 11.'), findsNothing);
      expect(find.textContaining('No class on Mon, Jan 18.'), findsOneWidget);

      await tester.tap(find.text('Undo'));
      await settle(tester);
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
      await pumpPlanner(tester, db, day: day, clock: () => now);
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

      final last = find.widgetWithText(PickField, 'Last day');
      expect(find.text('For more days, pick the last one.'), findsOneWidget);
      await tester.ensureVisible(last);
      await tester.tap(last);
      await tester.pumpAndSettle();
      // The date picker's, over the planner's own month.
      await tester.tap(find.text('20').last);
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: last,
          matching: find.text('Wednesday, January 20, 2027'),
        ),
        findsOneWidget,
      );
      // That's how it repeats, so that isn't asked as well.
      expect(find.text('Repeats'), findsNothing);
      await tester.ensureVisible(find.text('Save'));
      await tester.tap(find.text('Save'));
      await settle(tester);

      final off = (await PlannerRepository(
        db,
      ).items()).singleWhere((item) => item.kind.isDayOff);
      expect(off.title, 'No class');
      expect(off.lastDate, DateTime(2027, 1, 20));
      expect(find.text('Jan 11 – Jan 20'), findsOneWidget);
      expect(isCrossed(tester), isTrue);

      // A reason can be given later, with nothing to erase first.
      await tester.tap(find.text('Jan 11 – Jan 20'));
      await tester.pumpAndSettle();
      final reason = find.byType(TextField).first;
      expect(tester.widget<TextField>(reason).controller!.text, isEmpty);
      await tester.enterText(reason, 'Semestral break');
      await tester.ensureVisible(find.text('Save'));
      await tester.tap(find.text('Save'));
      await settle(tester);
      expect(find.text('Semestral break'), findsOneWidget);
      expect(find.text('No class · Jan 11 – Jan 20'), findsOneWidget);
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
      await pumpPlanner(tester, db, day: day, clock: () => now);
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
      await settle(tester);

      expect(find.text('Teacher is away'), findsOneWidget);
      expect(find.text('No class · Only Biology'), findsOneWidget);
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
      await pumpPlanner(tester, db, day: day, clock: () => now);
      // Nothing that day would be off.
      expect(find.widgetWithText(TextButton, 'No class'), findsNothing);

      await openFromMenu(tester, 'Categories');
      expect(find.text("Off when there's no class"), findsOneWidget);
      await tester.tap(find.widgetWithText(ListTile, 'Exam'));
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
      await settle(tester);
      expect(find.widgetWithText(TextButton, 'No class'), findsOneWidget);
    });
  });

  testWidgetsWithDatabase('a class repeats on two weekdays until a date', (
    tester,
    db,
  ) async {
    await pumpPlanner(tester, db);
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
    // How it repeats is in the form, not in the list.
    expect(find.textContaining('Every week on'), findsNothing);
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
    await pumpPlanner(tester, db);
    await openFromMenu(tester, 'Categories');
    expect(find.text('Categories'), findsOneWidget);

    // Exam becomes Long test.
    await tester.tap(find.text('Exam'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Long test');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    // A kind of the user's own, ticked off when done.
    await tester.tap(find.text('New category'));
    await tester.pumpAndSettle();
    // Not one with a name there is.
    await tester.enterText(find.byType(TextField), 'long test');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('You already have "Long test".'), findsOneWidget);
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
