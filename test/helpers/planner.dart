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
import 'package:lockin_z/data/services/phone_region.dart';
import 'package:lockin_z/routing/routes.dart';
import 'package:lockin_z/ui/core/pick_field.dart';
import 'package:lockin_z/ui/planner/view_models/planner_view_model.dart';
import 'package:lockin_z/ui/planner/widgets/planner_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'alarms.dart';
import 'reminders.dart';

/// Shows the planner, with the reminders it sets.
Future<FakeReminders> pumpPlanner(
  WidgetTester tester,
  AppDatabase db, {
  PhoneCalendarRepository? phoneCalendar,
  FakeAlarms? alarms,
  PhoneRegion? phoneRegion,
  DateTime Function()? clock,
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
    clock: clock,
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
                plannerRepository: PlannerRepository(db, clock: clock),
                notebookRepository: NotebookRepository(db),
                reminderRepository: reminderRepository,
                subjectRepository: SubjectRepository(db),
                phoneCalendarRepository: phoneCalendar,
                phoneRegion: phoneRegion,
                clock: clock,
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

/// Six in the morning of the day the tests run on, for those that plan
/// something for today. Later on, the times they count on may have passed.
DateTime earlyToday() {
  final now = DateTime.now();
  return DateTime(now.year, now.month, now.day, 6);
}

/// Opens [name] in the calendar's menu.
Future<void> openFromMenu(WidgetTester tester, String name) async {
  await tester.tap(find.byTooltip('More'));
  await settle(tester);
  await tester.tap(find.text(name));
  await settle(tester);
}

/// The row of [title] in a list of plans.
Finder planRow(String title) =>
    find.ancestor(of: find.text(title), matching: find.byType(InkWell)).first;

/// [words] in the row of [title].
Finder inRow(String title, String words) =>
    find.descendant(of: planRow(title), matching: find.text(words));

/// What reminds of [title] in its row: "Alarm", "Reminder" or "Reminder
/// during a class".
Finder reminderInRow(String title, String kind) => find.descendant(
  of: planRow(title),
  matching: find.byWidgetPredicate(
    (widget) => widget is Icon && widget.semanticLabel == kind,
  ),
);

/// Waits for the database and the phone's calendar, which need real time.
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 3; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 30)),
    );
    await tester.pumpAndSettle();
  }
}

/// Picks [hour]:[minute] in the afternoon, or in the morning if [am], for the
/// field called [label].
Future<void> setTime(
  WidgetTester tester,
  String label,
  int hour,
  int minute, {
  bool am = false,
}) async {
  final field = find.widgetWithText(PickField, label);
  await tester.ensureVisible(field);
  await tester.pumpAndSettle();
  await tester.tap(field);
  await tester.pumpAndSettle();
  await tester.tap(find.byIcon(Icons.keyboard_outlined));
  await tester.pumpAndSettle();
  final picker = find.byType(TimePickerDialog);
  final typed = find.descendant(of: picker, matching: find.byType(TextField));
  await tester.enterText(typed.first, '$hour');
  await tester.enterText(typed.last, '$minute'.padLeft(2, '0'));
  await tester.tap(
    find.descendant(of: picker, matching: find.text(am ? 'AM' : 'PM')),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.text('OK'));
  await tester.pumpAndSettle();
}

/// Taps Save, wherever it is, and waits.
Future<void> save(WidgetTester tester) async {
  await tester.ensureVisible(find.text('Save'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Save'));
  await settle(tester);
}
