import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:lockin_z/data/repositories/notebook_repository.dart';
import 'package:lockin_z/data/repositories/page_repository.dart';
import 'package:lockin_z/data/repositories/settings_repository.dart';
import 'package:lockin_z/data/services/phone_lock.dart';
import 'package:lockin_z/domain/models/app_lock.dart';
import 'package:lockin_z/domain/models/app_look.dart';
import 'package:lockin_z/domain/models/flashcard_reminder.dart';
import 'package:lockin_z/domain/models/notebook_page.dart';
import 'package:lockin_z/domain/models/reminder_place.dart';
import 'package:lockin_z/routing/routes.dart';
import 'package:lockin_z/ui/editor/widgets/page_canvas.dart';
import 'package:lockin_z/ui/look/widgets/look_screen.dart';
import 'package:lockin_z/ui/planner/widgets/planner_screen.dart';
import 'package:lockin_z/ui/timer/widgets/focus_screen.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/ai.dart';
import 'helpers/app.dart';
import 'helpers/database.dart';
import 'helpers/drive.dart';
import 'helpers/files.dart';
import 'helpers/guide.dart';
import 'helpers/hostile_notebook.dart';
import 'helpers/phone_lock.dart';
import 'helpers/photos.dart';
import 'helpers/recording.dart';
import 'helpers/reminders.dart';
import 'helpers/study.dart';
import 'helpers/study_sounds.dart';

void main() {
  testWidgetsWithDatabase('opens on the notebook list', (tester, db) async {
    await pumpApp(tester, db);

    expect(find.text('LockIn Z'), findsOneWidget);
    expect(find.text('No notebooks yet'), findsOneWidget);
  });

  testWidgetsWithDatabase('remembers the day it was first opened', (
    tester,
    db,
  ) async {
    final before = DateTime.now();
    await pumpApp(tester, db);
    final after = DateTime.now();

    expect(
      await SettingsRepository(db).firstDay(),
      anyOf(
        DateTime(before.year, before.month, before.day),
        DateTime(after.year, after.month, after.day),
      ),
    );
  });

  testWidgetsWithDatabase('shows a notebook opened over another one', (
    tester,
    db,
  ) async {
    final notebooks = NotebookRepository(db);
    final biology = await notebooks.createNotebook('Biology');
    final chemistry = await notebooks.createNotebook('Chemistry');
    await pumpApp(tester, db);
    final router = GoRouter.of(tester.element(find.text('Biology')));
    router.go(Routes.notebook(biology.id));
    await tester.pumpAndSettle();
    expect(find.text('Biology'), findsOneWidget);

    // As a PDF from another app does, and a copy of an old version.
    router.go(Routes.notebook(chemistry.id));
    await tester.pumpAndSettle();
    expect(find.text('Chemistry'), findsOneWidget);
    expect(find.text('Biology'), findsNothing);
    expect(find.byType(PageCanvas), findsOneWidget);

    // The notebook saves as it closes.
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
  });

  testWidgetsWithDatabase('goes back to the notebook a photo was taken for, if '
      'Android closed the app meanwhile', (tester, db) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    await SettingsRepository(db).setPhotoNotebook(notebook.id);
    final camera = FakePhotoPicker(lost: 'lost.jpg')..looksUntilLost = 3;

    await pumpApp(tester, db, photoPicker: camera);
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();

    expect(find.text('Straighten'), findsOneWidget);
    await tester.tap(find.byTooltip('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('Biology'), findsOneWidget);
    expect(find.byType(PageCanvas), findsOneWidget);
    expect(camera.forgotten, ['lost.jpg']);
  });

  group('pages being photographed when the app was closed', () {
    final page = {
      'id': hostileId(1),
      'corners': [0, 0, 1, 0, 1, 1, 0, 1],
      'look': 'whitePaper',
      'picture': hostileId(2),
    };
    MemoryScanStore store(Map<String, Object?> scan) =>
        MemoryScanStore(list: jsonEncode(scan))
          ..pictures[hostileId(2)] = FakePhotoStraightener.picture
          ..pictures[hostileId(4)] = FakePhotoStraightener.picture;

    testWidgetsWithDatabase('come back with the one taken then', (
      tester,
      db,
    ) async {
      final notebook = await NotebookRepository(db).createNotebook('Biology');
      final camera = FakePhotoPicker()
        ..lostOnes = ['lost.jpg']
        ..looksUntilLost = 3;

      await pumpApp(
        tester,
        db,
        photoPicker: camera,
        scanStore: store({
          'notebook': notebook.id,
          'pages': [page],
          'taking': true,
        }),
      );
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();

      expect(find.text('2 pages'), findsOneWidget);
      await tester.tap(find.text('Add 2 pages'));
      await tester.pumpAndSettle();
      expect(find.text('Added 2 pages.'), findsOneWidget);
      expect(find.text('Biology'), findsOneWidget);
      final pages = await PageRepository(db).getPages(notebook.id);
      expect(pages, hasLength(3));
      expect(pages[1].id, hostileId(1));
    });

    testWidgetsWithDatabase('go in the notebook, if the user was done', (
      tester,
      db,
    ) async {
      final notebook = await NotebookRepository(db).createNotebook('Biology');
      final first = (await PageRepository(db).getPages(notebook.id)).single;
      // The first of them was saved already.
      await PageRepository(db).insertPage(
        NotebookPage(id: hostileId(1), notebookId: notebook.id, position: 1),
      );
      final scans = store({
        'notebook': notebook.id,
        'after': first.id,
        'finished': true,
        'pages': [
          page,
          {...page, 'id': hostileId(3), 'picture': hostileId(4)},
        ],
      });

      await pumpApp(tester, db, scanStore: scans);
      await tester.pumpAndSettle();

      expect(find.byType(PageCanvas), findsWidgets);
      expect(
        [
          for (final page in await PageRepository(db).getPages(notebook.id))
            page.id,
        ],
        [first.id, hostileId(1), hostileId(3)],
      );
      expect(scans.list, isNull);
      expect(scans.pictures, isEmpty);
    });

    testWidgetsWithDatabase('get a new notebook if theirs is gone', (
      tester,
      db,
    ) async {
      await pumpApp(
        tester,
        db,
        scanStore: store({
          'notebook': hostileId(9),
          'finished': true,
          'pages': [page],
        }),
      );

      expect(find.text('1 page'), findsOneWidget);
      await tester.tap(find.text('Make a notebook'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Create'));
      await tester.pumpAndSettle();

      final notebook = (await db.select(db.notebooks).get()).single;
      expect(notebook.title, startsWith('Scan, '));
      expect(await PageRepository(db).getPages(notebook.id), hasLength(1));
      // The notebook saves as it closes.
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
    });

    testWidgetsWithDatabase('are left alone when what was saved is damaged', (
      tester,
      db,
    ) async {
      final scans = MemoryScanStore(list: '{"pages": [');

      await pumpApp(tester, db, scanStore: scans);

      expect(find.text('No notebooks yet'), findsOneWidget);
      expect(scans.list, isNull);
    });
  });

  testWidgetsWithDatabase('stays light when the phone is in dark mode', (
    tester,
    db,
  ) async {
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    await pumpApp(tester, db);

    final context = tester.element(find.text('No notebooks yet'));
    expect(Theme.of(context).brightness, Brightness.light);
    expect(Theme.of(context).colorScheme.surface, const Color(0xFFFFFFFF));
  });

  testWidgetsWithDatabase('takes the color, dark look and word size '
      'picked, and keeps them', (tester, db) async {
    await pumpApp(tester, db);
    ThemeData theme() => Theme.of(tester.element(find.byType(Scaffold).last));

    await openSetting(tester, 'Appearance');
    expect(theme().colorScheme.primary, const Color(0xFF6E4F80));

    await tester.tap(find.bySemanticsLabel('Blue'));
    await tester.pumpAndSettle();
    final blue = theme().colorScheme.primary;
    expect(blue, isNot(const Color(0xFF6E4F80)));
    expect(blue.b, greaterThan(blue.r));
    expect(theme().colorScheme.surface, const Color(0xFFFFFFFF));

    (Color?, Brightness?) phoneButtons() {
      final style = SystemChrome.latestStyle!;
      return (
        style.systemNavigationBarColor,
        style.systemNavigationBarIconBrightness,
      );
    }

    expect(phoneButtons(), (const Color(0xFFFFFFFF), Brightness.dark));
    await tester.tap(find.text('Dark'));
    await tester.pumpAndSettle();
    expect(theme().brightness, Brightness.dark);
    // The phone's own buttons go along at once.
    expect(phoneButtons(), (const Color(0xFF121212), Brightness.light));

    final slider = find.byType(Slider);
    await tester.scrollUntilVisible(
      slider,
      200,
      scrollable: find.descendant(
        of: find.byType(LookScreen),
        matching: find.byType(Scrollable),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tapAt(tester.getTopRight(slider) - const Offset(30, -24));
    await tester.pumpAndSettle();
    final words = tester.element(find.textContaining("The app's words"));
    expect(MediaQuery.textScalerOf(words).scale(10), closeTo(13, 0.01));

    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    final kept = await SettingsRepository(db).appLook();
    expect(kept.dark, DarkLook.always);
    expect(kept.wordSize, 1.3);
    expect(kept.color, isNotNull);
  });

  testWidgetsWithDatabase('shows the study timer over the whole screen, '
      'with a calm sound while focus runs', (tester, db) async {
    final sounds = FakeStudySoundPlayer();
    await pumpApp(tester, db, studySoundPlayer: sounds);
    Future<void> settle() async {
      // Saving the timer really waits; the database needs real time.
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
    }

    await tester.tap(find.byTooltip('Study timer'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Full screen'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Full screen'));
    await tester.pumpAndSettle();
    expect(find.byType(FocusScreen), findsOneWidget);
    expect(find.text('25:00'), findsOneWidget);

    await tester.tap(find.text('Background sound'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Rain'));
    await settle();
    expect(sounds.events, ['play rain 0.5']);
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    expect(find.text('Rain'), findsOneWidget);

    await tester.tap(find.text('Start'));
    await settle();
    expect(find.text('Pause'), findsOneWidget);
    // Plays on after the taste, as focus runs.
    await tester.pump(const Duration(seconds: 7));
    expect(sounds.events, ['play rain 0.5']);

    await tester.tap(find.text('Pause'));
    await settle();
    expect(sounds.events, ['play rain 0.5', 'stop']);
    await tester.tap(find.byTooltip('Exit full screen'));
    await tester.pumpAndSettle();
    expect(find.byType(FocusScreen), findsNothing);
  });

  group('a tapped reminder of due flashcards', () {
    final cards = find.widgetWithText(AppBar, 'Flashcards');

    testWidgetsWithDatabase('opens them, over the notebook that is open', (
      tester,
      db,
    ) async {
      await NotebookRepository(db).createNotebook('Biology');
      final reminders = FakeReminders();
      await pumpApp(tester, db, reminders: reminders);
      await tester.tap(find.text('Biology'));
      await tester.pumpAndSettle();
      expect(find.byType(PageCanvas), findsOneWidget);

      reminders.taps.add(const DueFlashcards());
      await tester.pumpAndSettle();
      expect(cards, findsOneWidget);

      // Once is enough.
      reminders.taps.add(const DueFlashcards());
      await tester.pumpAndSettle();
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(cards, findsNothing);
      expect(find.byType(PageCanvas), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
    });

    testWidgetsWithDatabase('opens the app at them', (tester, db) async {
      final reminders = FakeReminders()..openedWith = const DueFlashcards();
      await pumpApp(tester, db, reminders: reminders);
      expect(cards, findsOneWidget);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(cards, findsNothing);
      expect(find.text('LockIn Z'), findsOneWidget);

      // That page let go of the database only just now, which takes a moment.
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
    });

    testWidgetsWithDatabase('shows nothing before a locked app is unlocked', (
      tester,
      db,
    ) async {
      await SettingsRepository(db).setAppLock(const AppLock(isOn: true));
      final reminders = FakeReminders()..openedWith = const DueFlashcards();
      final phone = FakePhoneLock(answer: PhoneLockAnswer.cancelled);
      await pumpApp(tester, db, reminders: reminders, phoneLock: phone);
      expect(cards, findsNothing);

      phone.answer = PhoneLockAnswer.unlocked;
      await tester.tap(find.text('Unlock'));
      await tester.pumpAndSettle();
      expect(cards, findsOneWidget);
    });
  });

  group("a tapped reminder of the planner's", () {
    final shown = find.byType(PlannerScreen);
    // On whichever day the test runs, these aren't today.
    final monday = PlannerDay(DateTime(2030, 1, 7));
    final tuesday = PlannerDay(DateTime(2030, 1, 8));

    testWidgetsWithDatabase('opens it on that day, over the notebook that is '
        'open', (tester, db) async {
      await NotebookRepository(db).createNotebook('Biology');
      final reminders = FakeReminders();
      await pumpApp(tester, db, reminders: reminders);
      await tester.tap(find.text('Biology'));
      await tester.pumpAndSettle();

      reminders.taps.add(monday);
      await tester.pumpAndSettle();
      expect(shown, findsOneWidget);
      expect(find.text('Monday, January 7, 2030'), findsOneWidget);

      // The next one has it show another day, not a planner on top.
      reminders.taps.add(tuesday);
      await tester.pumpAndSettle();
      expect(find.text('Tuesday, January 8, 2030'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(shown, findsNothing);
      expect(find.byType(PageCanvas), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      // Lists from the database end a moment after their screen.
      await tester.pump(const Duration(seconds: 1));
    });

    testWidgetsWithDatabase('leaves what is being planned as it is', (
      tester,
      db,
    ) async {
      final reminders = FakeReminders()..openedWith = monday;
      await pumpApp(tester, db, reminders: reminders);
      expect(find.text('Monday, January 7, 2030'), findsOneWidget);
      await tester.tap(find.text('Add'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, 'Lab report');

      reminders.taps.add(tuesday);
      await tester.pumpAndSettle();
      expect(find.text('Tuesday, January 8, 2030'), findsOneWidget);
      expect(find.text('Lab report'), findsNothing);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('Lab report'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
    });
  });

  testWidgetsWithDatabase('sets the reminders of due flashcards before Android '
      'may close the app', (tester, db) async {
    await SettingsRepository(db)
        .setFlashcardReminder(const FlashcardReminder(on: true));
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    final reminders = FakeReminders();
    await pumpApp(tester, db, reminders: reminders);
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
    expect(reminders.scheduled, isEmpty);

    final study = studyRepository(db, openAi: FakeOpenAi());
    await study.addFlashcard(notebook.id, front: 'What?', back: 'This');
    await tester.pumpAndSettle();
    // Those are set a few seconds after the last change, to do it once.
    expect(reminders.scheduled, isEmpty);
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pumpAndSettle();
    expect(reminders.scheduled, isNotEmpty);
    for (final state in [
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pumpAndSettle();
  });

  testWidgetsWithDatabase('can be dark like the phone', (tester, db) async {
    await SettingsRepository(db)
        .setAppLook(const AppLook(dark: DarkLook.withPhone));
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    await pumpApp(tester, db);

    final context = tester.element(find.text('No notebooks yet'));
    expect(Theme.of(context).brightness, Brightness.dark);
  });

  testWidgetsWithDatabase('says what it uses the first time it opens', (
    tester,
    db,
  ) async {
    await pumpApp(tester, db, isFirstTime: true);

    expect(find.text('What it uses on your tablet'), findsOneWidget);
    expect(find.text('Continue'), findsOneWidget);
  });

  for (final (how, leaveDrive)
      in <(String, Future<void> Function(WidgetTester))>[
        ('says Not now', (tester) => tester.tap(find.text('Not now'))),
        ('goes back', (tester) => tester.binding.handlePopRoute()),
      ]) {
    testWidgetsWithDatabase('has something to try things in once a new user '
        '$how about Google Drive', (tester, db) async {
      final notebooks = NotebookRepository(db);
      await pumpApp(
        tester,
        db,
        isFirstTime: true,
        recordings: FakeRecordingParts().repository(db),
        googleAccount: FakeGoogleAccount(),
      );
      await tester.tap(find.text('Continue'));
      final question = find.text('Agree and sign in');
      await readFilesUntil(tester, () async => question.evaluate().isNotEmpty);
      await tester.pumpAndSettle();
      expect(await notebooks.hasAny(), isFalse);
      expect(litByGuide(tester), isNull);
      await leaveDrive(tester);
      await tester.pumpAndSettle();

      // Only now is the user shown around.
      expect(litByGuide(tester), isNotNull);
      await tester.tap(find.text('Skip'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Getting started'));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(AppBar, 'Getting started'), findsOneWidget);
      expect(find.byTooltip('Pages'), findsOneWidget);
      expect(find.textContaining('1 / 3'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
    });
  }

  testWidgetsWithDatabase('asks about Google Drive first, then signs in', (
    tester,
    db,
  ) async {
    await pumpApp(tester, db, googleAccount: FakeGoogleAccount());

    await tester.tap(find.text('Agree and sign in'));
    await tester.pumpAndSettle();
    expect(find.text('student@example.com'), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('No notebooks yet'), findsOneWidget);
  });

  testWidgetsWithDatabase('a new notebook opens on a blank page', (
    tester,
    db,
  ) async {
    await pumpApp(tester, db);

    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();
    await tester.tap(find.text('New notebook'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Biology');
    await tester.tap(find.widgetWithText(FilledButton, 'Create'));
    await tester.pumpAndSettle();

    expect(find.byType(PageCanvas), findsOneWidget);
    expect(find.widgetWithText(AppBar, 'Biology'), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();

    expect(find.byType(PageCanvas), findsNothing);
    expect(find.text('Biology'), findsOneWidget);
  });
}
