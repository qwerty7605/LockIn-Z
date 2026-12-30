import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/notebook_file_repository.dart';
import 'package:lockin_z/data/repositories/notebook_repository.dart';
import 'package:lockin_z/data/repositories/phone_folder_repository.dart';
import 'package:lockin_z/data/repositories/settings_repository.dart';
import 'package:lockin_z/domain/models/phone_backup.dart';
import 'package:lockin_z/routing/routes.dart';
import 'package:lockin_z/ui/backup/view_models/backup_view_model.dart';
import 'package:lockin_z/ui/backup/widgets/backup_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:share_plus_platform_interface/share_plus_platform_interface.dart';

import '../../helpers/database.dart';
import '../../helpers/fonts.dart';
import '../../helpers/images.dart';
import '../../helpers/notebook_file.dart';
import '../../helpers/pdf.dart';
import '../../helpers/phone_backups.dart';
import '../../helpers/phone_folder.dart';
import '../../helpers/recording.dart';

class _FakeShare extends SharePlatform {
  final shared = <ShareParams>[];

  @override
  Future<ShareResult> share(ShareParams params) async {
    shared.add(params);
    return const ShareResult('', ShareResultStatus.success);
  }
}

final _share = _FakeShare();

/// Counts how often files were copied again.
class _FakeCopies extends PhoneFolderRepository {
  _FakeCopies(AppDatabase db)
    : super(
        db,
        MemoryPdfStore(),
        MemoryRecordingStore(),
        MemoryImageStore(),
        folder: FakePhoneFolder(),
      );

  var copiedAgain = 0;

  @override
  Future<void> copyAgain() async => copiedAgain++;

  var openedSettings = 0;

  @override
  Future<void> openSettings() async => openedSettings++;
}

Future<void> _pumpScreen(
  WidgetTester tester,
  AppDatabase db,
  FakePhoneBackups backups, {
  FakeNotebookArchive? archive,
  _FakeCopies? copies,
}) async {
  final router = GoRouter(
    initialLocation: Routes.backupPath,
    routes: [
      GoRoute(
        path: Routes.notebooks,
        builder: (context, state) => const Text('Notebook list'),
        routes: [
          GoRoute(
            path: '${Routes.settings}/${Routes.backup}',
            builder: (context, state) => ChangeNotifierProvider(
              create: (_) => BackupViewModel(
                phoneBackupRepository: backups,
                phoneFolderRepository: copies ?? _FakeCopies(db),
                notebookFileRepository: NotebookFileRepository(
                  db,
                  MemoryPdfStore(),
                  MemoryRecordingStore(),
                  fontStore: MemoryFontStore(),
                  archive: archive ?? FakeNotebookArchive(),
                ),
                recordingRepository: FakeRecordingParts().repository(db),
                settingsRepository: SettingsRepository(db),
              ),
              child: const BackupScreen(),
            ),
            routes: [
              GoRoute(
                path: Routes.phoneRestore,
                builder: (context, state) => const Text('Bring back screen'),
              ),
              GoRoute(
                path: Routes.driveBackup,
                builder: (context, state) => const Text('Drive screen'),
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
  await tester.ensureVisible(find.text(text));
  await tester.pumpAndSettle();
  await tester.tap(find.text(text));
  await tester.pumpAndSettle();
}

/// A backup made today at 9:30.
BackupFile _backup() {
  final now = DateTime.now();
  return BackupFile(
    name: 'LockIn Z backup.lockinz',
    savedAt: DateTime(now.year, now.month, now.day, 9, 30),
    size: 2500000,
  );
}

void main() {
  setUpAll(() => SharePlatform.instance = _share);
  setUp(_share.shared.clear);

  testWidgetsWithDatabase('turns backing up by itself off and on', (
    tester,
    db,
  ) async {
    final backups = FakePhoneBackups();
    await _pumpScreen(tester, db, backups);
    bool isOn() =>
        tester.widget<SwitchListTile>(find.byType(SwitchListTile)).value;
    expect(isOn(), isTrue);
    expect(find.text('Not backed up yet'), findsOneWidget);

    await _tap(tester, 'Back up by itself');
    expect(isOn(), isFalse);
    expect((await backups.status()).isOn, isFalse);

    await _tap(tester, 'Back up by itself');
    expect(isOn(), isTrue);
  });

  testWidgetsWithDatabase('shows the last backup, and backs up when asked', (
    tester,
    db,
  ) async {
    final backups = FakePhoneBackups();
    await _pumpScreen(tester, db, backups);
    final done = Completer<void>();
    backups.wait = done.future;

    await tester.tap(find.text('Back up now'));
    await tester.pump();
    await tester.pump();
    expect(find.text('Backing up…'), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
    // Also for one already running.
    expect(
      tester
          .widget<ButtonStyleButton>(
            find.ancestor(
              of: find.text('Backing up…'),
              matching: find.byWidgetPredicate(
                (widget) => widget is ButtonStyleButton,
              ),
            ),
          )
          .enabled,
      isFalse,
    );

    backups.current = PhoneBackupStatus(
      isOn: true,
      last: _backup(),
      size: 5000000,
    );
    done.complete();
    await tester.pumpAndSettle();

    expect(backups.made, [true]);
    expect(find.text('Everything is backed up.'), findsOneWidget);
    expect(find.text('Last backup: today, 9:30 AM'), findsOneWidget);
    expect(find.text('The backups take 5.0 MB'), findsOneWidget);
  });

  testWidgetsWithDatabase('says when there is nothing to back up', (
    tester,
    db,
  ) async {
    await _pumpScreen(tester, db, FakePhoneBackups()..isEmpty = true);

    await _tap(tester, 'Back up now');

    expect(find.text("There's nothing to back up yet."), findsOneWidget);
  });

  testWidgetsWithDatabase('says what went wrong, until it works', (
    tester,
    db,
  ) async {
    final backups = FakePhoneBackups()
      ..error = const PhoneBackupException(PhoneBackupProblem.full);
    final copies = _FakeCopies(db);
    await _pumpScreen(tester, db, backups, copies: copies);

    await _tap(tester, 'Back up now');
    expect(
      find.text("There's too little room on this tablet."),
      findsOneWidget,
    );
    expect(find.textContaining("The last backup didn't fit"), findsOneWidget);

    backups.error = const PhoneBackupException(PhoneBackupProblem.notAllowed);
    await _tap(tester, 'Back up now');
    expect(
      find.textContaining('may not keep files on this tablet yet'),
      findsOneWidget,
    );
    await _tap(tester, 'Settings');
    expect(copies.openedSettings, 1);

    backups.error = StateError('Something else');
    await _tap(tester, 'Back up now');
    expect(tester.takeException(), isStateError);
    expect(find.textContaining("The last backup didn't work"), findsOneWidget);

    backups
      ..error = null
      ..current = PhoneBackupStatus(isOn: true, last: _backup());
    await _tap(tester, 'Back up now');
    expect(find.textContaining("didn't"), findsNothing);
  });

  testWidgetsWithDatabase('copies the files again that the user deleted', (
    tester,
    db,
  ) async {
    final backups = FakePhoneBackups()
      ..current = PhoneBackupStatus(isOn: true, last: _backup(), notCopied: 3);
    final copies = _FakeCopies(db);
    await _pumpScreen(tester, db, backups, copies: copies);
    expect(
      find.text("3 PDFs, pictures and recordings aren't in the folder"),
      findsOneWidget,
    );

    await _tap(tester, 'Copy them again');

    expect(copies.copiedAgain, 1);
    // The backup says where they are.
    expect(backups.made, [true]);
  });

  testWidgetsWithDatabase('opens the other screens', (tester, db) async {
    await _pumpScreen(tester, db, FakePhoneBackups());
    await _tap(tester, 'Bring notebooks back');
    expect(find.text('Bring back screen'), findsOneWidget);

    await _pumpScreen(tester, db, FakePhoneBackups());
    await _tap(tester, 'Google Drive');
    expect(find.text('Drive screen'), findsOneWidget);
  });

  testWidgetsWithDatabase('makes a file of everything and shares it', (
    tester,
    db,
  ) async {
    await NotebookRepository(db).createNotebook('Biology');
    final archive = FakeNotebookArchive();
    await _pumpScreen(tester, db, FakePhoneBackups(), archive: archive);

    await _tap(tester, 'Make a backup file');

    final params = _share.shared.single;
    final path = params.files!.single.path;
    expect(path, startsWith('/exports/LockIn Z backup '));
    expect(archive.written[path]!.entries.keys, [
      'manifest.json',
      'settings.json',
      startsWith('notebooks/'),
    ]);
    expect(archive.staged, isEmpty);
    expect(params.sharePositionOrigin, isNotNull);
  });

  testWidgetsWithDatabase('says when the file could not be made', (
    tester,
    db,
  ) async {
    final archive = FakeNotebookArchive()..writeError = StateError('Full');
    await _pumpScreen(tester, db, FakePhoneBackups(), archive: archive);

    await _tap(tester, 'Make a backup file');

    expect(tester.takeException(), isStateError);
    expect(find.text("Couldn't make the backup."), findsOneWidget);
    expect(_share.shared, isEmpty);
    // It can be tried again.
    archive.writeError = null;
    await _tap(tester, 'Make a backup file');
    expect(_share.shared, hasLength(1));
  });

  testWidgetsWithDatabase(
    'has no part for this device where it has no folder',
    (tester, db) async {
      await _pumpScreen(tester, db, FakePhoneBackups()..isAvailable = false);

      expect(find.text('Back up by itself'), findsNothing);
      expect(find.text('Bring notebooks back'), findsNothing);
      expect(find.text('Google Drive'), findsOneWidget);
      expect(find.text('Make a backup file'), findsOneWidget);
    },
  );
}
