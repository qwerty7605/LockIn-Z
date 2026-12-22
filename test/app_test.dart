import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/app.dart';
import 'package:lockin_z/config/dependencies.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/settings_repository.dart';
import 'package:lockin_z/ui/editor/widgets/page_canvas.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'helpers/fonts.dart';
import 'helpers/database.dart';
import 'helpers/drive.dart';
import 'helpers/images.dart';
import 'helpers/pdf.dart';
import 'helpers/recording.dart';
import 'helpers/reminders.dart';

Future<void> _pumpApp(
  WidgetTester tester,
  AppDatabase db, {
  FakeGoogleAccount? googleAccount,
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
        fontStore: MemoryFontStore(),
        pictureDecoder: FakePictureDecoder(),
        googleAccount: googleAccount,
        reminders: FakeReminders(),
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
