import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/planner_repository.dart';
import 'package:lockin_z/data/repositories/reminder_repository.dart';
import 'package:lockin_z/data/repositories/schedule_repository.dart';
import 'package:lockin_z/data/services/pdf_reader.dart';
import 'package:lockin_z/data/services/text_scanner.dart';
import 'package:lockin_z/domain/models/class_schedule.dart';
import 'package:lockin_z/domain/models/schedule_reading.dart';
import 'package:lockin_z/ui/core/pick_field.dart';
import 'package:lockin_z/ui/core/problem_text.dart';
import 'package:lockin_z/ui/core/weekday_choice.dart';
import 'package:lockin_z/ui/schedule/view_models/schedule_view_model.dart';
import 'package:lockin_z/ui/schedule/widgets/class_sheet.dart';
import 'package:lockin_z/ui/schedule/widgets/schedule_picture.dart';
import 'package:lockin_z/ui/schedule/widgets/schedule_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../helpers/alarms.dart';
import '../../helpers/database.dart';
import '../../helpers/photos.dart';
import '../../helpers/planner.dart';
import '../../helpers/reminders.dart';

/// Waits for the database, which needs real time.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 3; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 30)),
    );
    await tester.pumpAndSettle();
  }
}

/// [ScheduleScreen] as the app shows it, with [reminders] above it for what
/// opens over it too.
Widget _app(
  AppDatabase db,
  ScheduleRepository schedules, {
  FakeReminders? reminders,
  FakeAlarms? alarms,
  FakePhotoPicker? photoPicker,
  DateTime Function()? clock,
}) => Provider(
  create: (_) =>
      ReminderRepository(reminders ?? FakeReminders(), alarms: alarms),
  child: MaterialApp(
    home: ChangeNotifierProvider(
      create: (context) => ScheduleViewModel(
        scheduleRepository: schedules,
        plannerRepository: PlannerRepository(db),
        reminderRepository: context.read(),
        photoPicker: photoPicker,
        clock: clock,
      ),
      child: const ScheduleScreen(),
    ),
  ),
);

/// Reads a photo when the test says so.
class _SlowScanner implements TextScanner {
  final lines = Completer<List<ScannedLine>>();

  @override
  Future<List<ScannedLine>> scan(String path) => lines.future;

  @override
  Future<List<ScannedLine>> scanPixels(PagePixels picture) => lines.future;
}

void main() {
  testWidgetsWithDatabase(
    'says it is reading a photo, then shows the classes in it',
    (tester, db) async {
      tester.view
        ..physicalSize = const Size(420, 900)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final scanner = _SlowScanner();
      final photos = FakePhotoPicker();
      await tester.pumpWidget(
        _app(db, ScheduleRepository(db, scanner: scanner), photoPicker: photos),
      );
      await _settle(tester);

      await tester.tap(find.text('Choose a picture'));
      await tester.pump();
      await tester.pump();
      expect(find.text('Reading your schedule…'), findsOneWidget);

      scanner.lines.complete([
        ScannedLine.box('IT-101', 0, 100, 80, 120),
        ScannedLine.box('Intro to Computing', 120, 100, 420, 120),
        ScannedLine.box('7:30-9 am MTh CON101A', 700, 100, 980, 120),
      ]);
      for (var i = 0; i < 50; i++) {
        if (find.text('Reading your schedule…').evaluate().isEmpty) break;
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump();
      }
      await _settle(tester);
      expect(
        find.text(
          'Found 1 class. Check that the days, times and rooms are right.',
        ),
        findsOneWidget,
      );
      expect(find.text('Intro to Computing · IT-101'), findsOneWidget);
      // The app's copy of the photo is deleted once it's read.
      expect(photos.forgotten, ['photo.jpg']);
    },
  );

  testWidgetsWithDatabase(
    'reads pasted classes, changes the look, and puts them in the planner',
    (tester, db) async {
      tester.view
        ..physicalSize = const Size(420, 900)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final reminders = FakeReminders();
      final schedules = ScheduleRepository(db);
      final alarms = FakeAlarms();
      await tester.pumpWidget(
        _app(
          db,
          schedules,
          reminders: reminders,
          alarms: alarms,
          clock: () => DateTime(2026, 8, 10),
        ),
      );
      await _settle(tester);
      expect(
        find.text('Make a picture of your class schedule'),
        findsOneWidget,
      );

      await tester.tap(find.text('Paste text'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byType(TextField),
        'IT 101\tIntro to Computing\tMTh 7:30-9 am\tCON101A\n'
        'GEC 5\tPurposive Communication\tW 1-3 pm\tACAD201A\n',
      );
      await tester.tap(find.text('Read'));
      await _settle(tester);

      expect(find.textContaining('Found 2 classes'), findsOneWidget);
      expect(find.text('Intro to Computing · IT 101'), findsOneWidget);
      expect(find.text('Mon, Thu · 7:30 AM–9:00 AM · CON101A'), findsOneWidget);
      final saved = (await tester.runAsync(schedules.schedules))!.single;
      expect(saved.title, 'August 2026');
      expect(saved.classes, hasLength(2));

      // The picture, in another look.
      await tester.tap(find.text('Picture'));
      await tester.pumpAndSettle();
      expect(find.byType(SchedulePreview), findsOneWidget);
      // The message about the classes found goes away.
      await tester.pump(const Duration(seconds: 10));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Dark'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Night'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await _settle(tester);

      expect(
        (await tester.runAsync(schedules.schedules))!.single.look.design.id,
        'night',
      );

      // Into the planner, an hour's reminder before each.
      await tester.tap(find.text('Classes'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add classes to your calendar'));
      await tester.pumpAndSettle();
      expect(find.text('1 hour before'), findsOneWidget);
      await tester.tap(find.text('Add'));
      await _settle(tester);

      final items = (await tester.runAsync(PlannerRepository(db).items))!;
      expect(
        items.map((item) => item.title),
        unorderedEquals(['Intro to Computing', 'Purposive Communication']),
      );
      expect(items.first.remindBefore, const Duration(hours: 1));
      expect(reminders.askedToNotify, 1);
      expect(find.textContaining('In your calendar'), findsOneWidget);

      // It rings, unless the user says not to, with one switch.
      expect(items.every((item) => item.alarm), isTrue);
      await tester.tap(find.text('Alarm before each class'));
      await _settle(tester);
      expect(
        (await tester.runAsync(PlannerRepository(db).items))!
            .any((item) => item.alarm),
        isFalse,
      );
      await tester.tap(find.text('Alarm before each class'));
      await _settle(tester);
      expect(find.textContaining('1 hour before, until you'), findsOneWidget);
      expect(find.text('Alarm sound and test'), findsOneWidget);
      final ringing = (await tester.runAsync(PlannerRepository(db).items))!;
      expect(ringing.every((item) => item.alarm), isTrue);
      expect(
        ringing.map((item) => item.id),
        unorderedEquals(items.map((item) => item.id)),
      );
      await tester.tap(find.text('Change'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ring like an alarm'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save'));
      await _settle(tester);
      final quiet = (await tester.runAsync(PlannerRepository(db).items))!;
      expect(quiet.any((item) => item.alarm), isFalse);
      expect(find.textContaining('Rings until you stop it'), findsOneWidget);
    },
  );

  testWidgets('on a phone the room goes under the times, to fit', (
    tester,
  ) async {
    addTearDown(tester.view.reset);
    for (final (size, under) in [
      (const Size(360, 780), true),
      (const Size(800, 1280), false),
    ]) {
      tester.view
        ..physicalSize = size
        ..devicePixelRatio = 1;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () => showClassSheet(
                context,
                const ScheduleClass(
                  id: '',
                  name: 'Data Structures',
                  color: 0xFFD32F2F,
                  meetings: [
                    ClassMeeting(weekdays: {2}, start: 480, end: 570),
                  ],
                ),
              ),
              child: const Text('Open'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      final room = tester.getRect(find.widgetWithText(TextField, 'Room'));
      expect(room.width, greaterThan(200));
      final time = tester.getRect(find.widgetWithText(PickField, 'Starts'));
      expect(
        room.top,
        under ? greaterThan(time.bottom) : lessThan(time.bottom),
      );
      await tester.pumpWidget(const SizedBox());
    }
  });

  group('a class', () {
    ClassEdit? edit;

    Future<void> open(
      WidgetTester tester,
      ScheduleClass each, {
      List<ScheduleClass> others = const [],
    }) async {
      edit = null;
      tester.view
        ..physicalSize = const Size(360, 640)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () async =>
                  edit = await showClassSheet(context, each, others: others),
              child: const Text('Open'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
    }

    const blank = ScheduleClass(
      id: '',
      name: '',
      color: 0xFFD32F2F,
      meetings: [ClassMeeting(weekdays: {}, start: 480, end: 570)],
    );

    testWidgets('needs a name and its days, told once it is saved', (
      tester,
    ) async {
      await open(tester, blank);
      expect(find.byType(ProblemText), findsNothing);
      await save(tester);
      final name = find.text('Type the name of the class.');
      final days = find.text('Pick the days it meets.');
      expect(name.hitTestable(), findsOneWidget);
      expect(days, findsOneWidget);
      // A code is a name too.
      await tester.ensureVisible(find.widgetWithText(TextField, 'Code'));
      await tester.enterText(find.widgetWithText(TextField, 'Code'), 'IT 101');
      await tester.pumpAndSettle();
      expect(name, findsNothing);
      await save(tester);
      expect(edit, isNull);
      expect(days.hitTestable(), findsOneWidget);
      await tester.tap(find.text('Mon'));
      await tester.pumpAndSettle();
      expect(find.byType(ProblemText), findsNothing);
      await save(tester);
      expect(edit!.saved!.code, 'IT 101');
      expect(edit!.saved!.meetings.single.weekdays, {1});
    });

    testWidgets("can't end before it starts", (tester) async {
      await open(
        tester,
        blank.copyWith(
          name: 'Data Structures',
          meetings: const [
            ClassMeeting(weekdays: {2}, start: 780, end: 870),
          ],
        ),
      );
      const problem = "That's not after it starts. Check AM and PM.";
      await setTime(tester, 'Ends', 2, 30, am: true);
      expect(find.text(problem), findsOneWidget);
      await save(tester);
      expect(edit, isNull);
      expect(find.text(problem).hitTestable(), findsOneWidget);
      // Midnight is the end of the day.
      await setTime(tester, 'Ends', 12, 0, am: true);
      expect(find.text(problem), findsNothing);
      // It stays as long as it was, up to midnight, however late it starts.
      await setTime(tester, 'Starts', 11, 58);
      expect(tester.takeException(), isNull);
      await save(tester);
      final meeting = edit!.saved!.meetings.single;
      expect((meeting.start, meeting.end), (23 * 60 + 58, 24 * 60));
    });

    testWidgets('at the same time as another is asked about', (tester) async {
      const math = ScheduleClass(
        id: 'm',
        name: 'Math',
        meetings: [
          ClassMeeting(weekdays: {1, 3}, start: 480, end: 570, room: '204'),
        ],
      );
      const art = ScheduleClass(
        id: '',
        name: 'Art',
        color: 0xFFD32F2F,
        meetings: [
          ClassMeeting(weekdays: {3, 4}, start: 540, end: 600),
        ],
      );
      await open(tester, art, others: [math]);
      await save(tester);
      expect(find.text('Two classes at the same time?'), findsOneWidget);
      // On the day it's about, without the room.
      expect(
        find.text('These are on then too:\nMath, Wed · 8:00 AM–9:30 AM'),
        findsOneWidget,
      );
      await tester.tap(find.text('Change it'));
      await tester.pumpAndSettle();
      expect(find.text('New class'), findsOneWidget);
      expect(edit, isNull);

      // It's fine once it starts as the other ends.
      await setTime(tester, 'Starts', 9, 30, am: true);
      await save(tester);
      expect(find.byType(AlertDialog), findsNothing);
      expect(edit!.saved!.meetings.single.start, 570);

      await open(tester, art, others: [math]);
      await save(tester);
      await tester.tap(find.text('Save anyway'));
      await tester.pumpAndSettle();
      expect(edit!.saved!.meetings, art.meetings);
    });

    testWidgets("isn't asked about what the user knows of already", (
      tester,
    ) async {
      const math = ScheduleClass(
        id: 'm',
        name: 'Math',
        meetings: [
          ClassMeeting(weekdays: {1, 3}, start: 480, end: 570),
        ],
      );
      await open(
        tester,
        math.copyWith(id: 'a', name: 'Art'),
        others: [math],
      );
      await tester.enterText(find.widgetWithText(TextField, 'Code'), 'ART 1');
      await tester.pumpAndSettle();
      await save(tester);
      expect(find.byType(AlertDialog), findsNothing);
      expect(edit!.saved!.code, 'ART 1');
    });

    testWidgets('closed half filled in is asked about', (tester) async {
      await open(tester, blank);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('New class'), findsNothing);

      for (final change in <Future<void> Function()>[
        () => tester.enterText(find.widgetWithText(TextField, 'Name'), 'Art'),
        () => tester.tap(find.text('Mon')),
      ]) {
        await open(tester, blank);
        await change();
        await tester.pumpAndSettle();
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(find.text('Close without saving?'), findsOneWidget);
        await tester.tap(find.text('Keep editing'));
        await tester.pumpAndSettle();
        expect(find.text('New class'), findsOneWidget);
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        await tester.tap(find.text("Don't save"));
        await tester.pumpAndSettle();
        expect(find.text('New class'), findsNothing);
        expect(edit, isNull);
      }
    });

    testWidgets('left unfinished says what it needs at once', (tester) async {
      await open(tester, blank.copyWith(id: 'a', name: 'Physics'));
      expect(find.text('Pick the days it meets.'), findsOneWidget);
      // One without a time is fine: it isn't known yet.
      await tester.ensureVisible(find.byTooltip('Remove this time'));
      // Its cross is in the corner of the card, as far in as the days are.
      final card = tester.getRect(
        find.ancestor(
          of: find.byType(WeekdayChoice),
          matching: find.byType(Card),
        ),
      );
      final cross = tester.getRect(
        find.descendant(
          of: find.byTooltip('Remove this time'),
          matching: find.byType(Icon),
        ),
      );
      final days = tester.getRect(find.byType(WeekdayChoice));
      expect(days.left - card.left, 12);
      expect(card.right - days.right, 12);
      expect(card.right - cross.right, 12);
      await tester.tap(find.byTooltip('Remove this time'));
      await tester.pumpAndSettle();
      await save(tester);
      expect(edit!.saved!.meetings, isEmpty);
    });
  });

  testWidgetsWithDatabase("classes can't be over before they begin", (
    tester,
    db,
  ) async {
    tester.view
      ..physicalSize = const Size(800, 1280)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final schedules = ScheduleRepository(db);
    await tester.pumpWidget(
      _app(db, schedules, clock: () => DateTime(2027, 1, 12)),
    );
    await _settle(tester);
    await tester.tap(find.text('Type it in'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Name').last, 'Math');
    await tester.tap(find.text('Tue'));
    await tester.tap(find.text('Save'));
    await _settle(tester);
    await tester.tap(find.text('Add classes to your calendar'));
    await tester.pumpAndSettle();
    expect(find.text('Tuesday, January 12, 2027'), findsOneWidget);
    expect(find.text('Tuesday, May 11, 2027'), findsOneWidget);

    Future<void> pickDate(String field, String typed) async {
      await tester.tap(find.widgetWithText(PickField, field));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Switch to input'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).last, typed);
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
    }

    await pickDate('Last day of classes', '01/04/2027');
    expect(find.text("That's before the first day."), findsOneWidget);
    await tester.tap(find.text('Add'));
    await _settle(tester);
    expect((await tester.runAsync(PlannerRepository(db).items))!, isEmpty);
    expect(find.text("That's before the first day."), findsOneWidget);

    await pickDate('Last day of classes', '05/28/2027');
    expect(find.text("That's before the first day."), findsNothing);
    // A later semester stays as long.
    await pickDate('First day of classes', '08/03/2027');
    expect(find.text('Friday, December 17, 2027'), findsOneWidget);
    await tester.tap(find.text('Add'));
    await _settle(tester);
    final item = (await tester.runAsync(PlannerRepository(db).items))!.single;
    expect(item.firstDate, DateTime(2027, 8, 3));
    expect(item.repeat!.until, DateTime(2027, 12, 17));
  });

  testWidgetsWithDatabase('a class is typed in, then changed', (
    tester,
    db,
  ) async {
    tester.view
      ..physicalSize = const Size(1280, 800)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final schedules = ScheduleRepository(db);
    await tester.pumpWidget(_app(db, schedules));
    await _settle(tester);

    await tester.tap(find.text('Type it in'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Name').last,
      'Data Structures',
    );
    await tester.tap(find.text('Tue'));
    await tester.tap(find.text('Fri'));
    await tester.pump();
    await tester.tap(find.text('Save'));
    await _settle(tester);

    // On a tablet the picture is beside the list.
    expect(find.byType(SchedulePreview), findsOneWidget);
    final saved = (await tester.runAsync(schedules.schedules))!.single;
    expect(saved.classes.single.name, 'Data Structures');
    expect(saved.classes.single.meetings.single.weekdays, {2, 5});

    await tester.tap(find.text('Data Structures'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete').last);
    await _settle(tester);
    expect(
      (await tester.runAsync(schedules.schedules))!.single.classes,
      isEmpty,
    );
  });
}
