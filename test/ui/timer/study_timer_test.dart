import 'package:file_selector/file_selector.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/repositories/reminder_repository.dart';
import 'package:lockin_z/data/repositories/settings_repository.dart';
import 'package:lockin_z/data/repositories/study_sound_repository.dart';
import 'package:lockin_z/data/repositories/subject_repository.dart';
import 'package:lockin_z/domain/models/study_timer.dart';
import 'package:lockin_z/ui/timer/view_models/study_sounds_view_model.dart';
import 'package:lockin_z/ui/timer/widgets/study_timer.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../helpers/database.dart';
import '../../helpers/files.dart';
import '../../helpers/reminders.dart';
import '../../helpers/study_sounds.dart';

void main() {
  testWidgetsWithDatabase(
    'counts down, says when focus is done, and remembers the lengths',
    (tester, db) async {
      final settings = SettingsRepository(db);
      final reminders = FakeReminders();
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            Provider.value(value: settings),
            Provider(create: (_) => ReminderRepository(reminders)),
            Provider(
              create: (_) => StudySoundRepository(FakeStudySoundPlayer()),
            ),
          ],
          child: MaterialApp(
            home: Scaffold(appBar: AppBar(actions: const [StudyTimerButton()])),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Study timer'));
      await tester.pumpAndSettle();
      expect(find.text('25:00'), findsOneWidget);
      // How long each part is says it on one line, and folds open.
      expect(find.byTooltip('Less Focus'), findsNothing);
      expect(find.text('25 min focus, 5 min break'), findsOneWidget);
      await tester.tap(find.text('Timer settings'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byTooltip('Less Focus'));
      await tester.tap(find.byTooltip('Less Focus'));
      await tester.pumpAndSettle();
      expect(find.text('20 min'), findsOneWidget);
      expect(find.text('20 min focus, 5 min break'), findsOneWidget);
      expect(find.text('20:00'), findsOneWidget);

      // Starting really waits; the database needs real time.
      await tester.ensureVisible(find.text('Start focus'));
      await tester.tap(find.text('Start focus'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump();
      expect(find.text('Pause'), findsOneWidget);
      expect(reminders.scheduled.values.single.title, 'Focus done');
      // Closes the sheet; the top bar shows the time left.
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      expect(find.byType(ActionChip), findsOneWidget);

      // Moves the end into the past, as if 20 minutes went by.
      await tester.runAsync(
        () => settings.changeStudyTimer(
          (timer) => StudyTimer.fromJson({
            ...timer.toJson(),
            'endsAt': DateTime.now()
                .toUtc()
                .subtract(const Duration(seconds: 1))
                .toIso8601String(),
          }),
        ),
      );
      for (var i = 0; i < 20 && find.byType(SnackBar).evaluate().isEmpty; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pump(const Duration(seconds: 1));
      }
      expect(
        find.text('Focus done. Time for a 5-minute break.'),
        findsOneWidget,
      );
      final saved = (await tester.runAsync(
        () => settings.changeStudyTimer((timer) => timer),
      ))!.after;
      expect(saved.phase, TimerPhase.shortBreak);
      expect(saved.focus, const Duration(minutes: 20));
      expect(saved.focusMinutesOn(DateTime.now()), 20);
    },
  );

  testWidgetsWithDatabase('a subject is added and picked in the timer', (
    tester,
    db,
  ) async {
    final settings = SettingsRepository(db);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider.value(value: settings),
          Provider(create: (_) => ReminderRepository(FakeReminders())),
          Provider(create: (_) => StudySoundRepository(FakeStudySoundPlayer())),
          Provider(create: (_) => ownSounds(db)),
          Provider(create: (_) => SubjectRepository(db)),
        ],
        child: MaterialApp(
          home: Scaffold(appBar: AppBar(actions: const [StudyTimerButton()])),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Study timer'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Add subjects'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('New subject'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'Math');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Math'), findsOneWidget);
    // Back to the timer, where it's in the one list of subjects now.
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    expect(find.text('Add subjects'), findsNothing);
    expect(find.byTooltip('Edit subjects'), findsOneWidget);
    await tester.tap(find.text('No subject'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Math').last);
    // Saving the timer really waits; the database needs real time.
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pumpAndSettle();
    final math = (await tester.runAsync(
      () => SubjectRepository(db).subjects(),
    ))!.single;
    final timer = await tester.runAsync(() => settings.watchStudyTimer().first);
    expect(timer!.subjectId, math.id);
    // The list is closed, and says what was picked.
    expect(find.text('Math'), findsOneWidget);
    expect(find.text('No subject'), findsNothing);

    // One deleted while it's picked is picked no more.
    await tester.runAsync(() => SubjectRepository(db).delete(math.id));
    await tester.pumpAndSettle();
    expect(find.text('Math'), findsNothing);
    expect(find.text('Add subjects'), findsOneWidget);
  });

  testWidgetsWithDatabase('its buttons stay where they are, the same size', (
    tester,
    db,
  ) async {
    final settings = SettingsRepository(db);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider.value(value: settings),
          Provider(create: (_) => ReminderRepository(FakeReminders())),
          Provider(create: (_) => StudySoundRepository(FakeStudySoundPlayer())),
          Provider(create: (_) => ownSounds(db)),
          Provider(create: (_) => SubjectRepository(db)),
        ],
        child: MaterialApp(
          home: Scaffold(appBar: AppBar(actions: const [StudyTimerButton()])),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Study timer'));
    await tester.pumpAndSettle();

    Rect button(IconData icon) => tester.getRect(
      find.ancestor(
        of: find.byIcon(icon),
        matching: find.byWidgetPredicate(
          (widget) => widget is ButtonStyleButton,
        ),
      ),
    );
    Future<void> tapAndSave(String text) async {
      await tester.tap(find.text(text));
      // Saving the timer really waits; the database needs real time.
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
    }

    final start = button(LucideIcons.play);
    final skip = button(LucideIcons.skipForward);
    final stop = button(LucideIcons.square);
    // As wide as the two under it, which are as wide as each other.
    expect(start.left, skip.left);
    expect(start.right, stop.right);
    expect(skip.size, stop.size);
    // At the very start there's nothing to stop.
    expect(
      tester
          .widget<ButtonStyleButton>(
            find.widgetWithText(OutlinedButton, 'Stop'),
          )
          .onPressed,
      isNull,
    );

    await tapAndSave('Start focus');
    expect(button(LucideIcons.pause), start);
    expect(button(LucideIcons.skipForward), skip);
    expect(button(LucideIcons.square), stop);
    await tapAndSave('Pause');
    expect(find.text('Resume'), findsOneWidget);
    expect(button(LucideIcons.play), start);
    await tapAndSave('Skip to break');
    expect(find.text('Start break'), findsOneWidget);
    expect(find.text('Skip break'), findsOneWidget);
    expect(button(LucideIcons.play), start);
    expect(button(LucideIcons.skipForward), skip);
    expect(button(LucideIcons.square), stop);
    await tapAndSave('Stop');
    expect(find.text('Start focus'), findsOneWidget);
    expect(button(LucideIcons.square), stop);
  });

  testWidgetsWithDatabase('picks how parts go on and sound, hearing each', (
    tester,
    db,
  ) async {
    final settings = SettingsRepository(db);
    final player = FakeStudySoundPlayer();
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider.value(value: settings),
          Provider(create: (_) => ReminderRepository(FakeReminders())),
          Provider(create: (_) => StudySoundRepository(player)),
          Provider(create: (_) => ownSounds(db, player: player)),
          Provider(create: (_) => SubjectRepository(db)),
        ],
        child: MaterialApp(
          home: Scaffold(appBar: AppBar(actions: const [StudyTimerButton()])),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Study timer'));
    await tester.pumpAndSettle();

    // Saving the timer really waits; the database needs real time.
    Future<void> tapAndSave(String text) async {
      await tester.ensureVisible(find.text(text));
      await tester.pumpAndSettle();
      await tester.tap(find.text(text));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pumpAndSettle();
    }

    await tapAndSave('Timer settings');
    await tapAndSave('Auto-start next session');
    await tapAndSave('Timer settings');
    expect(find.text("The tablet's sound"), findsOneWidget);
    await tapAndSave('Sounds');
    expect(find.byType(Slider), findsNothing);
    await tapAndSave('Bell');
    await tapAndSave('Rain');
    expect(find.text('Bell, rain while you focus'), findsOneWidget);
    expect(player.events, ['alarm bell', 'play rain 0.5']);
    expect(find.byType(Slider), findsOneWidget);
    final timer = await tester.runAsync(() => settings.watchStudyTimer().first);
    expect(timer!.autoStart, isTrue);
    expect(timer.alarm, TimerAlarm.bell);
    expect(timer.calm, CalmSound.rain);

    // Focus isn't running, so the rain was only a taste.
    await tester.pump(StudySoundRepository.previewLength);
    expect(player.events.last, 'stop');
  });

  testWidgetsWithDatabase('says that headphones coming off paused the sound, '
      'which goes on when tapped', (tester, db) async {
    final settings = SettingsRepository(db);
    final player = FakeStudySoundPlayer();
    final sounds = StudySoundRepository(player);
    await settings.changeStudyTimer(
      (timer) => timer
          .withChoices(calm: CalmSound.rain)
          .started(DateTime.now().toUtc()),
    );
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider.value(value: settings),
          Provider(create: (_) => ReminderRepository(FakeReminders())),
          Provider.value(value: sounds),
          // Plays the sound, as in the app.
          ChangeNotifierProvider(
            lazy: false,
            create: (_) => StudySoundsViewModel(
              settingsRepository: settings,
              soundRepository: sounds,
            ),
          ),
        ],
        child: MaterialApp(
          home: Scaffold(appBar: AppBar(actions: const [StudyTimerButton()])),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(player.events, ['play rain 0.5']);
    await tester.tap(find.byType(ActionChip));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Sounds'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sounds'));
    await tester.pumpAndSettle();
    expect(find.textContaining('rain while you focus'), findsOneWidget);

    player.headphones.add(null);
    await tester.pumpAndSettle();
    expect(player.events.last, 'stop at once');
    expect(find.textContaining('rain paused'), findsOneWidget);
    final why = find.textContaining('your headphones came off');
    expect(why, findsOneWidget);

    await tester.ensureVisible(find.text('Rain'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Rain'));
    await tester.pumpAndSettle();
    expect(player.events.last, 'play rain 0.5');
    expect(why, findsNothing);

    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
  });

  testWidgetsWithDatabase('adds a sound file of the user, plays it and '
      'deletes it', (tester, db) async {
    final player = FakeStudySoundPlayer();
    final own = ownSounds(db, player: player);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider.value(value: SettingsRepository(db)),
          Provider(create: (_) => ReminderRepository(FakeReminders())),
          Provider(create: (_) => StudySoundRepository(player)),
          Provider.value(value: own),
          Provider(create: (_) => SubjectRepository(db)),
        ],
        child: MaterialApp(
          home: Scaffold(appBar: AppBar(actions: const [StudyTimerButton()])),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Study timer'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Sounds'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sounds'));
    await tester.pumpAndSettle();

    Future<void> tap(Finder found) async {
      await tester.ensureVisible(found);
      await tester.pumpAndSettle();
      await tester.tap(found);
      await tester.pumpAndSettle();
    }

    /// Picks [files] in the phone's file picker, and waits for the app to
    /// have looked at them.
    Future<FakeFileSelector> add(List<XFile> files) async {
      final picker = pickFiles(files);
      await tester.ensureVisible(find.text('Add your own'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add your own'));
      await tester.pump();
      final ring = find.byType(CircularProgressIndicator);
      expect(ring, files.isEmpty ? findsNothing : findsOneWidget);
      await readFilesUntil(tester, () async {
        await tester.pump();
        return ring.evaluate().isEmpty;
      });
      await tester.pumpAndSettle();
      return picker;
    }

    bool isPicked(String name) => tester
        .widget<RawChip>(
          find.ancestor(of: find.text(name), matching: find.byType(RawChip)),
        )
        .selected;

    // The phone only offers sounds.
    final picker = await add([XFile(soundFile().path)]);
    expect(picker.acceptedTypeGroups!.single.mimeTypes, contains('audio/*'));
    expect(isPicked('Cafe'), isTrue);
    expect(player.events, ['play Cafe 0.5']);
    expect(
      find.text('The tablet\'s sound, "Cafe" while you focus'),
      findsOneWidget,
    );
    expect(find.byType(Slider), findsOneWidget);

    // Something else that's called a sound.
    await add([XFile(soundFile(bytes: '<!DOCTYPE html>'.codeUnits).path)]);
    const problem = "That file can't be played. Try an MP3 or M4A file.";
    expect(find.text(problem), findsOneWidget);
    expect(isPicked('Cafe'), isTrue);
    // None at all, after all.
    await add([]);
    expect(find.text(problem), findsNothing);
    expect(find.byType(InputChip), findsOneWidget);

    await tap(find.text('Rain'));
    expect(isPicked('Cafe'), isFalse);
    await tap(find.text('Cafe'));
    expect(isPicked('Cafe'), isTrue);

    await tap(find.byTooltip('Delete Cafe'));
    await tap(find.text('Cancel'));
    expect(find.text('Cafe'), findsOneWidget);
    await tap(find.byTooltip('Delete Cafe'));
    await tap(find.text('Delete'));
    expect(find.text('Cafe'), findsNothing);
    expect(isPicked('None'), isTrue);
    expect(player.events.last, 'stop');
    expect(await whileAppRuns(tester, own.sounds), isEmpty);
  });
}
