import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/app.dart';
import 'package:lockin_z/config/dependencies.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/notebook_repository.dart';
import 'package:lockin_z/data/repositories/settings_repository.dart';
import 'package:lockin_z/domain/models/app_look.dart';
import 'package:lockin_z/ui/editor/widgets/page_canvas.dart';
import 'package:lockin_z/ui/look/widgets/look_screen.dart';
import 'package:lockin_z/ui/timer/widgets/focus_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'helpers/fonts.dart';
import 'helpers/database.dart';
import 'helpers/drive.dart';
import 'helpers/images.dart';
import 'helpers/pdf.dart';
import 'helpers/photos.dart';
import 'helpers/recording.dart';
import 'helpers/reminders.dart';
import 'helpers/study_sounds.dart';

Future<void> _pumpApp(
  WidgetTester tester,
  AppDatabase db, {
  FakeGoogleAccount? googleAccount,
  FakeStudySoundPlayer? studySoundPlayer,
  FakePhotoPicker? photoPicker,
  bool isFirstTime = false,
}) async {
  if (!isFirstTime) await SettingsRepository(db).setAskedForPermissions();
  await tester.pumpWidget(
    MultiProvider(
      providers: appProviders(
        db,
        pdfStore: MemoryPdfStore(),
        recordingStore: MemoryRecordingStore(),
        imageStore: MemoryImageStore(),
        coverStore: MemoryImageStore(),
        schedulePhotoStore: MemoryImageStore(),
        fontStore: MemoryFontStore(),
        pictureDecoder: FakePictureDecoder(),
        googleAccount: googleAccount,
        reminders: FakeReminders(),
        studySoundPlayer: studySoundPlayer ?? FakeStudySoundPlayer(),
        photoPicker: photoPicker ?? FakePhotoPicker(),
      ),
      child: const LockInZApp(),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgetsWithDatabase('opens on the notebook list', (tester, db) async {
    await _pumpApp(tester, db);

    expect(find.text('LockIn Z'), findsOneWidget);
    expect(find.text('No notebooks yet'), findsOneWidget);
  });

  testWidgetsWithDatabase('goes back to the notebook a photo was taken for, if '
      'Android closed the app meanwhile', (tester, db) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    await SettingsRepository(db).setPhotoNotebook(notebook.id);
    final camera = FakePhotoPicker(lost: 'lost.jpg')..looksUntilLost = 3;

    await _pumpApp(tester, db, photoPicker: camera);
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();

    expect(find.text('Straighten'), findsOneWidget);
    await tester.tap(find.byTooltip('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('Biology'), findsOneWidget);
    expect(find.byType(PageCanvas), findsOneWidget);
    expect(camera.forgotten, ['lost.jpg']);
  });

  testWidgetsWithDatabase('stays light when the phone is in dark mode', (
    tester,
    db,
  ) async {
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    await _pumpApp(tester, db);

    final context = tester.element(find.text('No notebooks yet'));
    expect(Theme.of(context).brightness, Brightness.light);
    expect(Theme.of(context).colorScheme.surface, const Color(0xFFFFFFFF));
  });

  testWidgetsWithDatabase('takes the color, dark look and word size '
      'picked, and keeps them', (tester, db) async {
    await _pumpApp(tester, db);
    ThemeData theme() => Theme.of(tester.element(find.byType(Scaffold).last));

    await tester.tap(find.byTooltip('Menu'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Colors and words'));
    await tester.pumpAndSettle();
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
    await _pumpApp(tester, db, studySoundPlayer: sounds);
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
    await tester.ensureVisible(find.text('Focus view'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Focus view'));
    await tester.pumpAndSettle();
    expect(find.byType(FocusScreen), findsOneWidget);
    expect(find.text('25:00'), findsOneWidget);

    await tester.tap(find.text('Calm sound'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Rain'));
    await settle();
    expect(sounds.events, ['play rain 0.5']);
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    expect(find.text('Rain'), findsOneWidget);

    await tester.tap(find.text('Start focus'));
    await settle();
    expect(find.text('Pause'), findsOneWidget);
    // Plays on after the taste, as focus runs.
    await tester.pump(const Duration(seconds: 7));
    expect(sounds.events, ['play rain 0.5']);

    await tester.tap(find.text('Pause'));
    await settle();
    expect(sounds.events, ['play rain 0.5', 'stop']);
    await tester.tap(find.byTooltip('Leave focus view'));
    await tester.pumpAndSettle();
    expect(find.byType(FocusScreen), findsNothing);
  });

  testWidgetsWithDatabase('can be dark like the phone', (tester, db) async {
    await SettingsRepository(db)
        .setAppLook(const AppLook(dark: DarkLook.withPhone));
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    await _pumpApp(tester, db);

    final context = tester.element(find.text('No notebooks yet'));
    expect(Theme.of(context).brightness, Brightness.dark);
  });

  testWidgetsWithDatabase('says what it uses the first time it opens', (
    tester,
    db,
  ) async {
    await _pumpApp(tester, db, isFirstTime: true);

    expect(find.text('What it uses on your tablet'), findsOneWidget);
    expect(find.text('Continue'), findsOneWidget);
  });

  testWidgetsWithDatabase('asks about Google Drive first, then signs in', (
    tester,
    db,
  ) async {
    await _pumpApp(tester, db, googleAccount: FakeGoogleAccount());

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
    await _pumpApp(tester, db);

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
