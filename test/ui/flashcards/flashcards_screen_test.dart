import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/notebook_repository.dart';
import 'package:lockin_z/data/repositories/settings_repository.dart';
import 'package:lockin_z/domain/models/flashcard.dart';
import 'package:lockin_z/domain/models/flashcard_reminder.dart';
import 'package:lockin_z/ui/core/weekday_choice.dart';
import 'package:lockin_z/ui/flashcards/view_models/flashcards_view_model.dart';
import 'package:lockin_z/ui/flashcards/widgets/flashcards_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../helpers/ai.dart';
import '../../helpers/database.dart';
import '../../helpers/device_permissions.dart';
import '../../helpers/reminders.dart';
import '../../helpers/study.dart';

void main() {
  /// A notebook with [due] cards due and [later] due in three days.
  Future<String> notebook(
    AppDatabase db,
    String title, {
    int due = 0,
    int later = 0,
  }) async {
    final notebook = await NotebookRepository(db).createNotebook(title);
    final study = studyRepository(db, openAi: FakeOpenAi());
    for (var i = 0; i < due + later; i++) {
      final card = await study.addFlashcard(
        notebook.id,
        front: '$title question $i',
        back: '$title answer $i',
      );
      await (db.update(
        db.flashcards,
      )..where((row) => row.id.equals(card.id))).write(
        FlashcardsCompanion(
          due: Value(
            i < due
                ? DateTime.now().toUtc().subtract(Duration(hours: due - i))
                : DateTime.now().toUtc().add(const Duration(days: 3, hours: 1)),
          ),
        ),
      );
    }
    return notebook.id;
  }

  Future<void> pump(
    WidgetTester tester,
    AppDatabase db, {
    FakeReminders? reminders,
    FakeDevicePermissions? permissions,
    Size size = const Size(412, 915),
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final study = studyRepository(db, openAi: FakeOpenAi());
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) => ChangeNotifierProvider(
            create: (_) => FlashcardsViewModel(
              studyRepository: study,
              settingsRepository: SettingsRepository(db),
            ),
            child: const FlashcardsScreen(),
          ),
        ),
        GoRoute(
          path: '/notebooks/:id/study',
          builder: (_, state) => Scaffold(body: Text('Opened ${state.uri}')),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      MultiProvider(
        providers: flashcardReminderProviders(
          db,
          study,
          reminders: reminders,
          permissions: permissions ?? FakeDevicePermissions(),
        ),
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// Lets what was just changed reach the phone.
  Future<void> settle(WidgetTester tester) async {
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
  }

  testWidgetsWithDatabase('shows which notebooks have cards to review', (
    tester,
    db,
  ) async {
    await notebook(db, 'Biology', due: 2, later: 1);
    await notebook(db, 'Chemistry', later: 4);
    await notebook(db, 'Physics', due: 3);
    await notebook(db, 'Empty');
    final gone = await notebook(db, 'Gone', due: 9);
    await NotebookRepository(db).moveToBin(gone);
    await pump(tester, db);

    expect(find.text('5 cards to review'), findsOneWidget);
    expect(find.text('In 2 notebooks, reviewed in one go.'), findsOneWidget);
    expect(find.text('3 to review · 3 cards'), findsOneWidget);
    expect(find.text('2 to review · 3 cards'), findsOneWidget);
    expect(find.text('4 cards, the next in 3 days'), findsOneWidget);
    expect(find.text('Empty'), findsNothing);
    expect(find.text('Gone'), findsNothing);
    // The one with the most to review comes first.
    double top(String title) => tester.getTopLeft(find.text(title)).dy;
    expect(top('Physics'), lessThan(top('Biology')));
    expect(top('Biology'), lessThan(top('Chemistry')));

    await tester.tap(find.text('Chemistry'));
    await tester.pumpAndSettle();
    expect(find.textContaining('study?show=flashcards'), findsOneWidget);
  });

  testWidgetsWithDatabase('reviews the due cards of all notebooks in one go', (
    tester,
    db,
  ) async {
    await notebook(db, 'Biology', due: 1, later: 1);
    await notebook(db, 'Physics', due: 2);
    await pump(tester, db);

    await tester.tap(find.text('Review'));
    await tester.pumpAndSettle();

    // The longest due first, each with its notebook over it.
    for (final (title, question) in [
      ('Physics', 'Physics question 0'),
      ('Biology', 'Biology question 0'),
      ('Physics', 'Physics question 1'),
    ]) {
      expect(find.text(title), findsOneWidget);
      expect(find.text(question), findsOneWidget);
      await tester.tap(find.text('Show answer'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Easy'));
      await tester.pumpAndSettle();
    }

    expect(find.text('Done for now'), findsOneWidget);
    expect(
      find.textContaining('You reviewed 3 cards. The next ones are due in'),
      findsOneWidget,
    );
    await tester.tap(find.text('Back to cards'));
    await tester.pumpAndSettle();
    expect(find.text('All caught up'), findsOneWidget);
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNull,
    );
  });

  testWidgetsWithDatabase('two quick taps rate one card, not two', (
    tester,
    db,
  ) async {
    await notebook(db, 'Biology', due: 3);
    await pump(tester, db);
    await tester.tap(find.text('Review'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Show answer'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Easy'));
    await tester.tap(find.text('Easy'));
    await tester.pumpAndSettle();

    expect(find.text('2 cards left'), findsOneWidget);
  });

  testWidgetsWithDatabase('a review goes on without cards reviewed on another '
      'screen', (tester, db) async {
    final id = await notebook(db, 'Biology', due: 3);
    await pump(tester, db);
    await tester.tap(find.text('Review'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Show answer'));
    await tester.pumpAndSettle();
    expect(find.text('Biology answer 0'), findsOneWidget);

    final study = studyRepository(db, openAi: FakeOpenAi());
    final cards = await study.dueFlashcards();
    expect(cards.first.notebookId, id);
    await study.review(cards.first, ReviewRating.easy);
    await study.deleteFlashcard(cards.last.id);
    await tester.pumpAndSettle();

    // The next one doesn't give its answer away.
    expect(find.text('1 card left'), findsOneWidget);
    expect(find.text('Biology question 1'), findsOneWidget);
    expect(find.text('Biology answer 1'), findsNothing);
  });

  testWidgetsWithDatabase('a card that comes due meanwhile is counted', (
    tester,
    db,
  ) async {
    final id = await notebook(db, 'Biology', due: 1);
    await (db.update(
      db.flashcards,
    )..where((row) => row.notebookId.equals(id))).write(
      FlashcardsCompanion(
        due: Value(DateTime.now().toUtc().add(const Duration(minutes: 5))),
      ),
    );
    await pump(tester, db);
    expect(find.text('All caught up'), findsOneWidget);
    expect(find.text('1 to review · 1 card'), findsNothing);

    // The user reviews it elsewhere, and it's due at once.
    await (db.update(
      db.flashcards,
    )..where((row) => row.notebookId.equals(id))).write(
      FlashcardsCompanion(
        due: Value(DateTime.now().toUtc().subtract(const Duration(minutes: 1))),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('1 card to review'), findsOneWidget);
    expect(find.text('In 1 notebook.'), findsOneWidget);
  });

  testWidgetsWithDatabase(
    'turns the reminder on, at the time and days picked',
    (tester, db) async {
      await notebook(db, 'Biology', due: 2);
      final reminders = FakeReminders()..allowed = false;
      await pump(tester, db, reminders: reminders);
      expect(find.text('Time'), findsNothing);

      await tester.tap(find.text('Remind me when cards are due'));
      await settle(tester);

      expect(reminders.askedToNotify, 1);
      expect(reminders.scheduled, hasLength(FlashcardReminder.most));
      expect(find.text('7:00 PM'), findsOneWidget);
      expect(find.textContaining('at 7:00 PM, 2 cards.'), findsOneWidget);

      // Not at the weekend.
      await tester.tap(find.text('Sat'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sun'));
      await settle(tester);
      expect(
        reminders.scheduled.values.map((each) => each.at.toLocal().weekday),
        everyElement(lessThan(DateTime.saturday)),
      );

      await tester.tap(find.text('Time'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Switch to text input mode'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).at(0), '8');
      await tester.enterText(find.byType(TextField).at(1), '15');
      await tester.tap(find.text('OK'));
      await settle(tester);
      expect(find.text('8:15 PM'), findsOneWidget);
      expect(
        reminders.scheduled.values
            .map((each) => each.at.toLocal().hour)
            .toSet(),
        {20},
      );
      expect(
        await SettingsRepository(db).flashcardReminder(),
        const FlashcardReminder(
          on: true,
          minute: 20 * 60 + 15,
          weekdays: {1, 2, 3, 4, 5},
        ),
      );

      await tester.tap(find.text('Remind me when cards are due'));
      await settle(tester);
      expect(reminders.scheduled, isEmpty);
      expect(find.text('Time'), findsNothing);
    },
  );

  testWidgetsWithDatabase('the next reminder follows what was reviewed', (
    tester,
    db,
  ) async {
    await notebook(db, 'Biology', due: 1);
    await SettingsRepository(db)
        .setFlashcardReminder(const FlashcardReminder(on: true));
    await pump(tester, db);
    expect(find.textContaining('at 7:00 PM, 1 card.'), findsOneWidget);
    final before = tester.widget<Text>(find.textContaining('Next:')).data;

    await tester.tap(find.text('Review'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Show answer'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Easy'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Back to cards'));
    await tester.pumpAndSettle();

    expect(find.text('All caught up'), findsOneWidget);
    final after = tester.widget<Text>(find.textContaining('Next:')).data;
    expect(after, isNot(before));
    expect(after, isNot(contains('today')));
  });

  testWidgetsWithDatabase('one day of the week always stays', (
    tester,
    db,
  ) async {
    await notebook(db, 'Biology', due: 1);
    await SettingsRepository(db).setFlashcardReminder(
      const FlashcardReminder(on: true, weekdays: {DateTime.monday}),
    );
    await pump(tester, db);

    const why = 'It needs at least one day. To stop it, turn it off above.';
    expect(find.text(why), findsNothing);
    await tester.tap(find.text('Mon'));
    await settle(tester);

    WeekdayChoice days() => tester.widget(find.byType(WeekdayChoice));
    expect(days().picked, {DateTime.monday});
    expect(find.text(why), findsOneWidget);

    await tester.tap(find.text('Tue'));
    await settle(tester);
    expect(find.text(why), findsNothing);
    await tester.tap(find.text('Mon'));
    await settle(tester);
    expect(days().picked, {DateTime.tuesday});
  });

  testWidgetsWithDatabase("says when the phone doesn't show notifications", (
    tester,
    db,
  ) async {
    await notebook(db, 'Biology', due: 1);
    final reminders = FakeReminders()
      ..allowed = false
      ..allowsWhenAsked = false;
    final permissions = FakeDevicePermissions();
    await pump(tester, db, reminders: reminders, permissions: permissions);

    await tester.tap(find.text('Remind me when cards are due'));
    await settle(tester);
    expect(find.text("It can't come yet"), findsOneWidget);
    expect(permissions.calls, isEmpty);

    // The phone doesn't ask a third time, so its settings are the way.
    await tester.tap(find.text('Allow'));
    await settle(tester);
    expect(permissions.calls, ['settings']);

    reminders.allowsWhenAsked = true;
    await tester.tap(find.text('Allow'));
    await settle(tester);
    expect(find.text("It can't come yet"), findsNothing);
    expect(permissions.calls, ['settings']);
  });

  testWidgetsWithDatabase('says when it may be late, and sets it again once it '
      "needn't be", (tester, db) async {
    await notebook(db, 'Biology', due: 1);
    final reminders = FakeReminders()..exact = false;
    await pump(tester, db, reminders: reminders);
    await tester.tap(find.text('Remind me when cards are due'));
    await settle(tester);
    expect(find.text('It may come up to an hour late'), findsOneWidget);
    expect(reminders.changes, FlashcardReminder.most);

    // As the phone's setting does.
    await tester.tap(find.text('Allow'));
    expect(reminders.exact, isTrue);
    tester.binding
      ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
      ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await settle(tester);
    expect(find.text('It may come up to an hour late'), findsNothing);
    expect(reminders.changes, FlashcardReminder.most * 2);
  });

  testWidgetsWithDatabase('without Smart review no card is due', (
    tester,
    db,
  ) async {
    await notebook(db, 'Biology', due: 2);
    final settings = SettingsRepository(db);
    await settings.setSpacedReview(false);
    await settings.setFlashcardReminder(const FlashcardReminder(on: true));
    final reminders = FakeReminders();
    await pump(tester, db, reminders: reminders);
    await settle(tester);

    expect(find.text('2 cards'), findsNWidgets(2));
    expect(
      find.text('Smart review is off, so no card is ever due.'),
      findsOneWidget,
    );
    expect(
      tester.widget<SwitchListTile>(find.byType(SwitchListTile)).onChanged,
      isNull,
    );
    expect(reminders.scheduled, isEmpty);

    await tester.tap(find.text('Turn on Smart review'));
    await settle(tester);
    expect(find.text('2 cards to review'), findsOneWidget);
    expect(await settings.spacedReview(), isTrue);
    expect(reminders.scheduled, isNotEmpty);
  });

  testWidgetsWithDatabase('says how to get cards when there are none', (
    tester,
    db,
  ) async {
    await pump(tester, db);
    expect(find.text('No flashcards yet'), findsOneWidget);
    expect(find.text('Review'), findsNothing);
  });

  testWidgetsWithDatabase('the study screen leads to the reminder too', (
    tester,
    db,
  ) async {
    final id = await notebook(db, 'Biology', due: 1);
    await pumpStudy(tester, db, id, openAi: FakeOpenAi());
    await tester.tap(find.text('Flashcards'));
    await tester.pumpAndSettle();
    expect(find.text('Off'), findsOneWidget);

    await tester.ensureVisible(find.text('Remind me when cards are due'));
    await tester.tap(find.text('Remind me when cards are due'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(SwitchListTile).last);
    await tester.pumpAndSettle();
    expect(find.text('Time'), findsOneWidget);
    Navigator.of(tester.element(find.text('Time'))).pop();
    await settle(tester);

    expect(find.text('Every day at 7:00 PM'), findsOneWidget);
    expect(
      await SettingsRepository(db).flashcardReminder(),
      const FlashcardReminder(on: true),
    );
  });
}
