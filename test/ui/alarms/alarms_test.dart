import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/repositories/reminder_repository.dart';
import 'package:lockin_z/data/services/alarms.dart';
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

  setUp(() {
    reminders = FakeReminders();
    alarms = FakeAlarms();
    permissions = FakeDevicePermissions();
  });

  Future<void> pump(WidgetTester tester, Widget child) async {
    tester.view
      ..physicalSize = const Size(400, 1000)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      Provider(
        create: (_) => ReminderRepository(
          reminders,
          alarms: alarms,
          permissions: permissions,
        ),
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

    Future<void> pumpFields(WidgetTester tester, {bool canRing = true}) => pump(
      tester,
      StatefulBuilder(
        builder: (context, setState) => ReminderFields(
          before: before,
          alarm: alarm,
          canRing: canRing,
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

      // Without a reminder there's no alarm.
      await tester.tap(find.text('30 minutes before'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('No reminder').last);
      await tester.pumpAndSettle();
      expect((before, alarm), (null, false));
      expect(tester.widget<Switch>(find.byType(Switch)).value, isFalse);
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

    testWidgets('is only a reminder all day, or where nothing rings', (
      tester,
    ) async {
      (before, alarm) = (const Duration(minutes: 5), true);
      await pumpFields(tester, canRing: false);
      expect(find.text('5 minutes before'), findsOneWidget);
      expect(find.byType(Switch), findsNothing);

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
    await tester.tap(allow('Alarms may ring late'));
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
