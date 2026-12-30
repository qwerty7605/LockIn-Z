import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/drive_backup_repository.dart';
import 'package:lockin_z/data/repositories/notebook_repository.dart';
import 'package:lockin_z/data/repositories/settings_repository.dart';
import 'package:lockin_z/domain/models/drive_backup.dart';
import 'package:lockin_z/routing/routes.dart';
import 'package:lockin_z/ui/backup/view_models/drive_backup_view_model.dart';
import 'package:lockin_z/ui/backup/widgets/drive_backup_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../helpers/fonts.dart';
import '../../helpers/database.dart';
import '../../helpers/drive.dart';
import '../../helpers/pdf.dart';
import '../../helpers/recording.dart';

DriveBackupRepository _backups(AppDatabase db, FakeGoogleAccount account) =>
    DriveBackupRepository(
      db,
      MemoryPdfStore(),
      MemoryRecordingStore(),
      fontStore: MemoryFontStore(),
      account: account,
      network: FakeNetworkStatus(),
    );

Future<void> _pumpScreen(
  WidgetTester tester,
  AppDatabase db,
  FakeGoogleAccount account,
) async {
  final router = GoRouter(
    initialLocation: Routes.driveBackupPath,
    routes: [
      GoRoute(
        path: Routes.notebooks,
        builder: (context, state) => const Text('Notebook list'),
        routes: [
          GoRoute(
            path: '${Routes.settings}/${Routes.backup}/${Routes.driveBackup}',
            builder: (context, state) => ChangeNotifierProvider(
              create: (_) => DriveBackupViewModel(
                driveBackupRepository: _backups(db, account),
                settingsRepository: SettingsRepository(db),
              ),
              child: const DriveBackupScreen(),
            ),
            routes: [
              GoRoute(
                path: Routes.driveRestore,
                builder: (context, state) => const Text('Restore screen'),
              ),
            ],
          ),
        ],
      ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(MaterialApp.router(routerConfig: router));
  await tester.pumpAndSettle();
}

/// Scrolls to the widget with [text], then taps it.
Future<void> _tap(WidgetTester tester, String text) async {
  if (find.text(text).evaluate().isEmpty) {
    // Further down the list, so not built yet.
    await tester.scrollUntilVisible(find.text(text), 200);
  }
  final finder = find.text(text).last;
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  testWidgetsWithDatabase('connects an account, then backs up', (
    tester,
    db,
  ) async {
    final account = FakeGoogleAccount();
    await _pumpScreen(tester, db, account);

    await _tap(tester, 'Agree and sign in');

    expect(find.text('Student'), findsOneWidget);
    expect(find.text('student@example.com'), findsOneWidget);
    expect(find.text('Not backed up yet'), findsOneWidget);
    // Asking first is where it starts.
    final choice = tester.widget<RadioGroup<DriveBackupMode>>(
      find.byType(RadioGroup<DriveBackupMode>),
    );
    expect(choice.groupValue, DriveBackupMode.ask);

    await _tap(tester, 'Automatically on Wi-Fi');
    await _tap(tester, 'Back up now');

    expect(find.text('Backed up to Google Drive.'), findsOneWidget);
    expect(find.textContaining('Last backup: '), findsOneWidget);
    expect(await _backups(db, account).mode(), DriveBackupMode.automatic);
    expect(account.drive.appJson('backup.json')['type'], 'lockinz-drive');
  });

  testWidgetsWithDatabase('explains what agreeing means before signing in', (
    tester,
    db,
  ) async {
    final account = FakeGoogleAccount();
    await _pumpScreen(tester, db, account);

    expect(
      find.text('Keep a copy of your notes in your Google Drive?'),
      findsOneWidget,
    );
    expect(find.text('You sign in with Google'), findsOneWidget);
    expect(find.text('Your notes are copied to your Drive'), findsOneWidget);
    expect(find.text('You can stop any time'), findsOneWidget);

    await _tap(tester, 'Not now');

    expect(find.text('Notebook list'), findsOneWidget);
    expect(account.signedIn, isNull);
  });

  testWidgetsWithDatabase('asks again when the user picks no account', (
    tester,
    db,
  ) async {
    final account = FakeGoogleAccount()..picks = null;
    await _pumpScreen(tester, db, account);

    await _tap(tester, 'Agree and sign in');

    expect(find.text('Agree and sign in').hitTestable(), findsOneWidget);
    expect(await _backups(db, account).mode(), DriveBackupMode.off);
  });

  testWidgetsWithDatabase('offers to restore what the backup holds', (
    tester,
    db,
  ) async {
    // Backed up, then gone from this phone, as on a new one.
    final account = FakeGoogleAccount();
    final backups = _backups(db, account);
    final notebooks = NotebookRepository(db);
    final notebook = await notebooks.createNotebook('Biology');
    await backups.connect();
    await backups.backUp(settings: {});
    await notebooks.deleteNotebook(notebook.id);
    await backups.disconnect();
    await _pumpScreen(tester, db, account);

    await _tap(tester, 'Agree and sign in');
    expect(
      find.text(
        "Your Google Drive backup has a notebook that isn't on this tablet. "
        'Bring it here now?',
      ),
      findsOneWidget,
    );
    await _tap(tester, 'Restore');

    expect(find.text('Restore screen'), findsOneWidget);
  });

  testWidgetsWithDatabase('opens restoring', (tester, db) async {
    final account = FakeGoogleAccount();
    await _backups(db, account).connect();
    await _pumpScreen(tester, db, account);

    await _tap(tester, 'Restore from Google Drive');

    expect(find.text('Restore screen'), findsOneWidget);
  });

  testWidgetsWithDatabase('disconnects after asking', (tester, db) async {
    final account = FakeGoogleAccount();
    await _backups(db, account).connect();
    await _pumpScreen(tester, db, account);

    await _tap(tester, 'Disconnect');
    // The dialog's button.
    await _tap(tester, 'Disconnect');

    expect(find.text('Agree and sign in'), findsOneWidget);
    expect(account.signedIn, isNull);
  });

  testWidgetsWithDatabase('says why it couldn\'t back up', (tester, db) async {
    final account = FakeGoogleAccount();
    await _backups(db, account).connect();
    await _pumpScreen(tester, db, account);
    account.drive.error = const DriveBackupException(DriveBackupProblem.failed);

    await _tap(tester, 'Back up now');

    expect(
      find.text(
        "Couldn't back up to Google Drive. Check your internet connection "
        'and try again.',
      ),
      findsOneWidget,
    );
    expect(find.text('Not backed up yet'), findsOneWidget);
  });

  testWidgetsWithDatabase('connects again when Google asks to', (
    tester,
    db,
  ) async {
    final account = FakeGoogleAccount();
    await _backups(db, account).connect();
    account.expired = true;
    await _pumpScreen(tester, db, account);

    await _tap(tester, 'Back up now');
    expect(
      find.text("Couldn't use your Google account. Connect it again."),
      findsOneWidget,
    );
    account.expired = false;
    await _tap(tester, 'Connect');
    await _tap(tester, 'Back up now');

    expect(find.text('Backed up to Google Drive.'), findsOneWidget);
    expect(account.drive.appJson('backup.json')['type'], 'lockinz-drive');
  });

  testWidgetsWithDatabase('says when this app can\'t connect to Google', (
    tester,
    db,
  ) async {
    await _pumpScreen(tester, db, FakeGoogleAccount(isAvailable: false));

    expect(
      find.text("This version of the app can't connect to Google yet."),
      findsOneWidget,
    );
    expect(find.text('Agree and sign in'), findsNothing);
  });
}
