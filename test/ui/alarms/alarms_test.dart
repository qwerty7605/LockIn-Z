import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/planner_repository.dart';
import 'package:lockin_z/data/repositories/reminder_repository.dart';
import 'package:lockin_z/data/repositories/schedule_repository.dart';
import 'package:lockin_z/data/repositories/settings_repository.dart';
import 'package:lockin_z/data/services/alarms.dart';
import 'package:lockin_z/domain/models/day_reminder.dart';
import 'package:lockin_z/domain/models/plan_item.dart';
import 'package:lockin_z/domain/models/reminder_preferences.dart';
import 'package:lockin_z/ui/alarms/widgets/alarms_sheet.dart';
import 'package:lockin_z/ui/alarms/widgets/reminder_fields.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../helpers/alarms.dart';
import '../../helpers/device_permissions.dart';
import '../../helpers/reminders.dart';

void main() {
  late FakeReminders reminders;
  late FakeAlarms alarms;
  late FakeDevicePermissions permissions;
  late AppDatabase db;

  setUp(() {
    reminders = FakeReminders();
    alarms = FakeAlarms();
    permissions = FakeDevicePermissions();
    db = AppDatabase(NativeDatabase.memory());
  });
  tearDown(() => db.close());

  Future<void> pump(WidgetTester tester, Widget child) async {
    tester.view
      ..physicalSize = const Size(400, 1000)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider(
            create: (_) => ReminderRepository(
              reminders,
              alarms: alarms,
              settings: SettingsRepository(db),
              permissions: permissions,
            ),
          ),
          Provider(create: (_) => PlannerRepository(db)),
          Provider(create: (_) => ScheduleRepository(db)),
        ],
        child: MaterialApp(home: Scaffold(body: child)),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> openSheet(WidgetTester tester) async {
    await pump(
      tester,
      Builder(
        builder: (context) => TextButton(
          onPressed: () => showAlarmsSheet(context),
          child: const Text('Open'),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
  }

  Finder allow(String title) => find.descendant(
    of: find.widgetWithText(ListTile, title),
    matching: find.text('Allow'),
  );

  group('the choice of a reminder', () {
    late Duration? before;
    late bool alarm;

    Future<void> pumpFields(
      WidgetTester tester, {
      bool allDay = false,
      DateTime? late,
      DateTime? now,
      Duration? Function(Duration before)? closest,
    }) => pump(
      tester,
      StatefulBuilder(
        builder: (context, setState) => ReminderFields(
          before: before,
          alarm: alarm,
          allDay: allDay,
          late: late,
          now: now,
          closest: closest ?? (before) => before,
          onChanged: (newBefore, newAlarm) => setState(() {
            before = newBefore;
            alarm = newAlarm;
          }),
        ),
      ),
    );

    setUp(() {
      before = null;
      alarm = false;
    });

    testWidgets('turns into an alarm, half an hour before if there was none', (
      tester,
    ) async {
      await pumpFields(tester);
      expect(find.text('No reminder'), findsOneWidget);
      expect(find.text('Alarm sound and test'), findsNothing);
      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();
      expect((before, alarm), (const Duration(minutes: 30), true));
      expect(find.text('30 minutes before'), findsOneWidget);
      expect(find.text('Alarm sound and test'), findsOneWidget);
      // The phone rings on the minute already, so it only asked to notify.
      expect(reminders.askedToNotify, 1);
      expect(find.byType(AlertDialog), findsNothing);

      // Without a reminder there's no alarm, but the next one is.
      await tester.tap(find.text('30 minutes before'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('No reminder').last);
      await tester.pumpAndSettle();
      expect((before, alarm), (null, true));
      expect(tester.widget<Switch>(find.byType(Switch)).value, isFalse);
      await tester.tap(find.text('No reminder'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('1 hour before').last);
      await tester.pumpAndSettle();
      expect((before, alarm), (const Duration(hours: 1), true));
      expect(tester.widget<Switch>(find.byType(Switch)).value, isTrue);
      // It isn't asked with each one.
      expect(reminders.askedToNotify, 1);
    });

    testWidgets("can't be one that's too late", (tester) async {
      // It starts in 20 minutes.
      await pumpFields(
        tester,
        closest: (before) =>
            before <= const Duration(minutes: 20) ? before : null,
      );
      await tester.tap(find.text('No reminder'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('1 hour before · too late').last);
      await tester.pumpAndSettle();
      // Still open, with nothing picked.
      expect(before, isNull);
      await tester.tap(find.text('10 minutes before').last);
      await tester.pumpAndSettle();
      expect(before, const Duration(minutes: 10));
      expect(find.textContaining('too late'), findsNothing);
    });

    testWidgets('says when the one there was is too late now', (tester) async {
      before = const Duration(minutes: 30);
      alarm = true;
      await pumpFields(
        tester,
        late: DateTime(2027, 1, 12, 13, 30),
        now: DateTime(2027, 1, 12, 13, 40),
        closest: (before) =>
            before <= const Duration(minutes: 20) ? before : null,
      );
      expect(
        find.text('Today at 1:30 PM has passed. Pick another one.'),
        findsOneWidget,
      );
      // Its name stays as it is.
      expect(find.text('30 minutes before'), findsOneWidget);
    });

    testWidgets("says so when there's no time left for any", (tester) async {
      Duration? none(Duration before) => null;
      await pumpFields(tester, closest: none);
      const why = "It has started already, so it can't remind you.";
      expect(find.text(why), findsOneWidget);
      expect(tester.widget<Switch>(find.byType(Switch)).onChanged, isNull);
      await tester.tap(find.text('No reminder'), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(find.text('1 hour before'), findsNothing);

      // One that was picked can be taken off.
      before = const Duration(minutes: 30);
      alarm = true;
      await pumpFields(
        tester,
        late: DateTime(2027, 1, 12, 13, 30),
        now: DateTime(2027, 1, 12, 14, 10),
        closest: none,
      );
      await tester.pumpAndSettle();
      expect(
        find.text("Today at 1:30 PM has passed, so it won't ring."),
        findsOneWidget,
      );
      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();
      expect(alarm, isFalse);
    });

    testWidgets('of a whole day is a day and a time', (tester) async {
      await pumpFields(tester, allDay: true);
      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();
      expect((before, alarm), (const DayReminder(0).before, true));
      expect(find.text('On the day'), findsOneWidget);

      await tester.tap(find.text('On the day'));
      await tester.pumpAndSettle();
      expect(find.text('2 days before'), findsOneWidget);
      expect(find.text('1 week before'), findsOneWidget);
      expect(find.text('30 minutes before'), findsNothing);
      await tester.tap(find.text('1 day before').last);
      await tester.pumpAndSettle();
      expect(before, const DayReminder(1).before);

      await tester.tap(find.text('8:00 AM'));
      await tester.pumpAndSettle();
      expect(find.text('Remind me at'), findsOneWidget);
      await tester.tap(find.byIcon(Icons.keyboard_outlined));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, '7');
      await tester.enterText(find.byType(TextField).last, '45');
      await tester.tap(find.text('PM'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      expect(before, const DayReminder(1, minute: 19 * 60 + 45).before);
      expect(find.text('7:45 PM'), findsOneWidget);
      // The day stays when the time changes, and the other way around.
      await tester.tap(find.text('1 day before'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('On the day').last);
      await tester.pumpAndSettle();
      expect(before, const DayReminder(0, minute: 19 * 60 + 45).before);
    });

    testWidgets('keeps the time picked, also one there is no choice for', (
      tester,
    ) async {
      before = const Duration(hours: 3);
      await pumpFields(tester);
      expect(find.text('3 hours before'), findsOneWidget);
      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();
      expect((before, alarm), (const Duration(hours: 3), true));
      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();
      expect((before, alarm), (const Duration(hours: 3), false));
      expect(reminders.askedToNotify, 1);
    });

    testWidgets('says what to do in the settings first, to ring on time', (
      tester,
    ) async {
      reminders.exact = false;
      alarms.phone = const AlarmState(onTime: false);
      await pumpFields(tester);
      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();
      expect(find.text('Let alarms ring on time'), findsOneWidget);
      await tester.tap(find.text('Not now'));
      await tester.pumpAndSettle();
      expect(reminders.exact, isFalse);
      // The alarm is still set; it may just ring late.
      expect(alarm, isTrue);

      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
      expect(reminders.exact, isTrue);
    });

    testWidgets('is only a reminder where nothing rings', (tester) async {
      (before, alarm) = (const Duration(minutes: 5), false);
      alarms.areSupported = false;
      await pumpFields(tester);
      expect(find.text('5 minutes before'), findsOneWidget);
      expect(find.byType(Switch), findsNothing);
      expect(find.text('Alarm sound and test'), findsNothing);
    });
  });

  testWidgets('the sheet picks a sound and rings a test', (tester) async {
    await openSheet(tester);
    expect(find.text('Default (Argon)'), findsOneWidget);
    expect(find.text('Allow'), findsNothing);
    expect(find.text("An alarm didn't ring"), findsNothing);

    // Changing one's mind in the phone's list keeps the sound.
    await tester.tap(find.text('Sound'));
    await tester.pumpAndSettle();
    expect(find.text('Default (Argon)'), findsOneWidget);

    // A file of the user's own the app may not open.
    alarms
      ..pick = 'My song'
      ..isPickUnusable = true;
    await tester.tap(find.text('Sound'));
    await tester.pumpAndSettle();
    expect(find.textContaining("can't open that sound"), findsOneWidget);
    alarms.isPickUnusable = false;
    await tester.tap(find.text('Sound'));
    await tester.pumpAndSettle();
    expect(find.text('My song'), findsOneWidget);

    await tester.tap(find.text('Ring a test'));
    await tester.pump();
    expect(alarms.tests, 1);
    expect(find.textContaining('It rings in a few seconds.'), findsOneWidget);
    // Not twice at once.
    await tester.tap(find.text('Ring a test'));
    await tester.pump(Alarms.testDelay);
    expect(alarms.tests, 1);
    expect(find.textContaining('It rings in 10 seconds'), findsOneWidget);
  });

  testWidgets('the sheet has the phone allow what alarms need', (tester) async {
    reminders.exact = false;
    alarms.phone = const AlarmState(
      canRing: false,
      onTime: false,
      fullScreen: false,
    );
    await openSheet(tester);
    // A test that can't ring says nothing.
    await tester.tap(find.text('Ring a test'));
    await tester.pump();
    expect(alarms.tests, 0);

    // The phone doesn't ask again after two times no, so its settings open.
    await tester.tap(allow("Alarms can't ring yet"));
    await tester.pumpAndSettle();
    expect(reminders.askedToNotify, 1);
    expect(permissions.calls, ['settings']);
    await tester.tap(allow('Let your alarms ring'));
    await tester.pumpAndSettle();
    expect(reminders.exact, isTrue);
    await tester.tap(allow('Alarms are small on the locked screen'));
    await tester.pumpAndSettle();
    expect(alarms.askedForFullScreen, 1);

    // Back from the settings, where the user allowed it all.
    alarms.phone = const AlarmState();
    tester.binding
      ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
      ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(find.text('Allow'), findsNothing);
  });

  testWidgets('the sheet says what helps when the phone stopped an alarm', (
    tester,
  ) async {
    alarms.phone = AlarmState(
      maker: 'xiaomi',
      silenced: (title: 'Class: Math', at: DateTime(2027, 1, 4, 7, 30).toUtc()),
    );
    await openSheet(tester);
    expect(find.text("An alarm didn't ring"), findsOneWidget);
    expect(
      find.textContaining('Class: Math, Mon, Jan 4, 7:30 AM.'),
      findsOneWidget,
    );
    expect(find.textContaining('"Background autostart"'), findsOneWidget);
    await tester.ensureVisible(find.text('Open settings'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Open settings'));
    await tester.pumpAndSettle();
    expect(permissions.calls, ['settings']);

    // It stays while the user is at it, but isn't said again next time.
    tester.binding
      ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
      ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(find.text("An alarm didn't ring"), findsOneWidget);
    expect(alarms.phone.silenced, isNull);
  });

  testWidgets('the sheet makes the alarms louder', (tester) async {
    alarms.phone = const AlarmState(volume: 0.14);
    await openSheet(tester);
    expect(find.text('Your alarm volume is low'), findsOneWidget);
    await tester.tap(find.text('Turn up'));
    await tester.pumpAndSettle();
    expect(alarms.turnedUp, 1);
    expect(find.text('Your alarm volume is low'), findsNothing);
  });

  testWidgets('the sheet has all reminders ring', (tester) async {
    final planner = PlannerRepository(db);
    final settings = SettingsRepository(db);
    final now = DateTime.now().toUtc();
    PlanItem item(String title, {required int inDays, bool alarm = false}) =>
        PlanItem(
          id: '',
          title: title,
          kind: PlanKind.event,
          startsAt: now.add(Duration(days: inDays)),
          remindBefore: const Duration(hours: 1),
          alarm: alarm,
          createdAt: now,
          updatedAt: now,
        );
    await planner.add(item('Rings', inDays: 1, alarm: true));
    await planner.add(item('Over', inDays: -1));
    await planner.add(item('One', inDays: 2));
    await planner.add(item('Two', inDays: 3));
    await openSheet(tester);
    await tester.ensureVisible(find.text('Make them ring'));
    expect(find.text("2 of your reminders don't ring"), findsOneWidget);
    await tester.tap(find.text('Make them ring'));
    await tester.pumpAndSettle();
    expect(find.textContaining('of your reminders'), findsNothing);
    expect(alarms.ringing.map((alarm) => alarm.title), [
      'Event: Rings',
      'Event: One',
      'Event: Two',
    ]);

    await tester.ensureVisible(find.text('New reminders ring'));
    await tester.tap(find.text('New reminders ring'));
    await tester.ensureVisible(find.text('Ring during classes too'));
    await tester.tap(find.text('Ring during classes too'));
    await tester.pumpAndSettle();
    expect(
      await settings.reminderPreferences(),
      const ReminderPreferences(ring: false, ringInClass: true),
    );
    // Those there are still ring.
    expect(alarms.ringing, hasLength(3));
  });

  testWidgets('what helps fits the phone', (tester) async {
    alarms.phone = const AlarmState(maker: 'samsung');
    await openSheet(tester);
    expect(find.textContaining('Some phones and tablets stop'), findsOneWidget);
    expect(find.textContaining('POCO'), findsNothing);
    await tester.pumpWidget(const SizedBox());

    alarms.phone = const AlarmState(maker: 'google');
    await openSheet(tester);
    expect(find.text('Open settings'), findsNothing);
    await tester.pumpWidget(const SizedBox());

    // Unless one didn't ring there either.
    alarms.phone = AlarmState(
      maker: 'google',
      silenced: (title: 'Class: Math', at: DateTime(2027, 1, 4, 7, 30).toUtc()),
    );
    await openSheet(tester);
    expect(find.text('Open settings'), findsOneWidget);
  });

  test('says how long before in words', () {
    expect(
      [
        for (final minutes in [null, 0, 1, 5, 60, 90, 120, 1440, 2880])
          reminderText(minutes == null ? null : Duration(minutes: minutes)),
      ],
      [
        'No reminder',
        'When it starts',
        '1 minute before',
        '5 minutes before',
        '1 hour before',
        '90 minutes before',
        '2 hours before',
        '1 day before',
        '2 days before',
      ],
    );
  });
}
