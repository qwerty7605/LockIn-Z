import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/notebook_repository.dart';
import 'package:lockin_z/data/repositories/planner_repository.dart';
import 'package:lockin_z/data/repositories/reminder_repository.dart';
import 'package:lockin_z/domain/models/plan_item.dart';
import 'package:lockin_z/domain/models/repeat.dart';
import 'package:lockin_z/routing/routes.dart';
import 'package:lockin_z/ui/planner/view_models/planner_view_model.dart';
import 'package:lockin_z/ui/planner/widgets/planner_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../helpers/database.dart';
import '../../helpers/reminders.dart';

Future<FakeReminders> _pumpPlanner(WidgetTester tester, AppDatabase db) async {
  tester.view
    ..physicalSize = const Size(1280, 800)
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final reminders = FakeReminders();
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
                reminderRepository: ReminderRepository(reminders),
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
  await tester.pumpWidget(MaterialApp.router(routerConfig: router));
  await tester.pumpAndSettle();
  return reminders;
}

void main() {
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
      await tester.tap(find.text('When it starts').last);
      await tester.pumpAndSettle();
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
}
