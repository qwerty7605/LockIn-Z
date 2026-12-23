import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/planner_repository.dart';
import 'package:lockin_z/data/repositories/reminder_repository.dart';
import 'package:lockin_z/data/repositories/schedule_repository.dart';
import 'package:lockin_z/data/services/text_scanner.dart';
import 'package:lockin_z/domain/models/class_schedule.dart';
import 'package:lockin_z/domain/models/schedule_reading.dart';
import 'package:lockin_z/ui/schedule/view_models/schedule_view_model.dart';
import 'package:lockin_z/ui/schedule/widgets/class_sheet.dart';
import 'package:lockin_z/ui/schedule/widgets/schedule_picture.dart';
import 'package:lockin_z/ui/schedule/widgets/schedule_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../helpers/alarms.dart';
import '../../helpers/database.dart';
import '../../helpers/photos.dart';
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
      expect(find.text('Reading your study load…'), findsOneWidget);

      scanner.lines.complete([
        ScannedLine.box('IT-101', 0, 100, 80, 120),
        ScannedLine.box('Intro to Computing', 120, 100, 420, 120),
        ScannedLine.box('7:30-9 am MTh CON101A', 700, 100, 980, 120),
      ]);
      for (var i = 0; i < 50; i++) {
        if (find.text('Reading your study load…').evaluate().isEmpty) break;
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
      expect(saved.title, 'First semester 2026–2027');
      expect(saved.classes, hasLength(2));

      // The picture, in another look.
      await tester.tap(find.text('Picture'));
      await tester.pumpAndSettle();
      expect(find.byType(SchedulePreview), findsOneWidget);
      await tester.ensureVisible(find.text('Night'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Night'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await _settle(tester);

      expect(
        (await tester.runAsync(schedules.schedules))!.single.look.style,
        ScheduleStyle.night,
      );

      // Into the planner, an hour's reminder before each.
      await tester.tap(find.text('Classes'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Put the classes in your planner'));
      await tester.pumpAndSettle();
      expect(find.text('1 hour before'), findsOneWidget);
      await tester.tap(find.text('Put in'));
      await _settle(tester);

      final items = (await tester.runAsync(PlannerRepository(db).items))!;
      expect(
        items.map((item) => item.title),
        unorderedEquals(['Intro to Computing', 'Purposive Communication']),
      );
      expect(items.first.remindBefore, const Duration(hours: 1));
      expect(reminders.askedToNotify, 1);
      expect(find.textContaining('In your planner'), findsOneWidget);

      // An alarm instead, with one switch, which the dialog has too.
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
      await tester.tap(find.text('Put in'));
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
      final time = tester.getRect(find.byType(OutlinedButton).first);
      expect(
        room.top,
        under ? greaterThan(time.bottom) : lessThan(time.bottom),
      );
      await tester.pumpWidget(const SizedBox());
    }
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

  testWidgets('every look, layout and size draws', (tester) async {
    const schedule = ClassSchedule(
      id: 's',
      title: 'First semester 2026–2027',
      classes: [
        ScheduleClass(
          id: 'a',
          name: 'Introduction to Computing',
          code: 'IT 101',
          teacher: 'Santos',
          meetings: [
            ClassMeeting(
              weekdays: {1, 4},
              start: 450,
              end: 540,
              room: 'CON101A',
            ),
            ClassMeeting(weekdays: {6}, start: 480, end: 720),
          ],
        ),
        ScheduleClass(
          id: 'b',
          name: 'Overlapping',
          color: 0xFFFBC02D,
          meetings: [
            ClassMeeting(weekdays: {1}, start: 480, end: 600),
          ],
        ),
      ],
    );
    for (final style in ScheduleStyle.values) {
      for (final layout in ScheduleLayout.values) {
        for (final size in ScheduleSize.values) {
          final drawn = schedule.copyWith(
            look: ScheduleLook(
              style: style,
              layout: layout,
              size: size,
              showCode: true,
              showTeacher: true,
              twentyFourHour: size == ScheduleSize.square,
            ),
          );
          final recorder = ui.PictureRecorder();
          SchedulePainter(drawn).paint(
            Canvas(recorder),
            Size(size.width.toDouble(), size.height.toDouble()),
          );
          recorder.endRecording().dispose();
        }
      }
    }
    // So many classes the list goes into columns.
    final crowded = ClassSchedule(
      id: 'c',
      classes: [
        for (var i = 0; i < 18; i++)
          ScheduleClass(
            id: '$i',
            name: 'Class number $i with a long name',
            meetings: [
              ClassMeeting(
                weekdays: {1 + i % 7},
                start: 420 + i * 30,
                end: 480 + i * 30,
                room: 'Room $i',
              ),
            ],
          ),
      ],
    );
    for (final size in ScheduleSize.values) {
      final recorder = ui.PictureRecorder();
      SchedulePainter(
        crowded.copyWith(
          look: ScheduleLook(layout: ScheduleLayout.list, size: size),
        ),
      ).paint(
        Canvas(recorder),
        Size(size.width.toDouble(), size.height.toDouble()),
      );
      recorder.endRecording().dispose();
    }

    // An empty one, and a real picture.
    final png = await tester.runAsync(
      () => schedulePng(const ClassSchedule(id: 'e')),
    );
    expect(png!.sublist(1, 4), 'PNG'.codeUnits);
  });
}
