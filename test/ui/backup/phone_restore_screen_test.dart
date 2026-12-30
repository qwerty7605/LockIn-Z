import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/image_repository.dart';
import 'package:lockin_z/data/repositories/pdf_repository.dart';
import 'package:lockin_z/data/repositories/planner_repository.dart';
import 'package:lockin_z/data/repositories/reminder_repository.dart';
import 'package:lockin_z/data/repositories/settings_repository.dart';
import 'package:lockin_z/data/services/phone_folder.dart';
import 'package:lockin_z/domain/models/notebook.dart';
import 'package:lockin_z/domain/models/notebook_file.dart';
import 'package:lockin_z/domain/models/phone_backup.dart';
import 'package:lockin_z/routing/routes.dart';
import 'package:lockin_z/ui/backup/view_models/phone_restore_view_model.dart';
import 'package:lockin_z/ui/backup/widgets/phone_restore_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../helpers/database.dart';
import '../../helpers/images.dart';
import '../../helpers/pdf.dart';
import '../../helpers/phone_backups.dart';
import '../../helpers/recording.dart';
import '../../helpers/reminders.dart';

Future<void> _pumpScreen(
  WidgetTester tester,
  AppDatabase db,
  FakePhoneBackups backups, {
  bool picksFolder = false,
}) async {
  final router = GoRouter(
    initialLocation: Routes.phoneRestorePath,
    routes: [
      GoRoute(
        path: Routes.notebooks,
        builder: (context, state) =>
            const Scaffold(body: Text('Notebook list')),
        routes: [
          GoRoute(
            path: '${Routes.settings}/${Routes.backup}/${Routes.phoneRestore}',
            builder: (context, state) => ChangeNotifierProvider(
              create: (_) => PhoneRestoreViewModel(
                phoneBackupRepository: backups,
                settingsRepository: SettingsRepository(db),
                plannerRepository: PlannerRepository(db),
                reminderRepository: ReminderRepository(FakeReminders()),
                pdfRepository: PdfRepository(
                  db,
                  MemoryPdfStore(),
                  reader: FakePdfReader(),
                ),
                recordingRepository: FakeRecordingParts().repository(db),
                imageRepository: ImageRepository(
                  db,
                  MemoryImageStore(),
                  decoder: FakePictureDecoder(),
                ),
                picksFolder: picksFolder,
              ),
              child: const PhoneRestoreScreen(),
            ),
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
  final finder = find.text(text).last;
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

bool? _ticked(WidgetTester tester, String title) => tester
    .widget<CheckboxListTile>(find.widgetWithText(CheckboxListTile, title))
    .value;

final _now = DateTime.now();

BackupFile _backup(int daysAgo) => BackupFile(
  name: 'Backup $daysAgo.lockinz',
  savedAt: DateTime(_now.year, _now.month, _now.day - daysAgo, 9, 30),
  size: 1000000,
);

NotebookFileEntry _entry(
  String title, {
  bool isDeleted = false,
  int day = 1,
  int? hereSince,
  bool isDeletedHere = false,
}) => NotebookFileEntry(
  id: title,
  title: title,
  updatedAt: DateTime(2026, 12, day),
  isDeleted: isDeleted,
  existing: hereSince == null
      ? null
      : Notebook(
          id: title,
          title: title,
          createdAt: DateTime(2026, 12),
          updatedAt: DateTime(2026, 12, hereSince),
        ),
  isDeletedHere: isDeletedHere,
);

void main() {
  testWidgetsWithDatabase('brings back what was deleted with the app', (
    tester,
    db,
  ) async {
    final backups = FakePhoneBackups()
      ..here = FakeBackupPlace({
        _backup(0): NotebookFileSummary([
          _entry('Biology'),
          _entry('Old drafts', isDeleted: true, day: 9),
          _entry('Chemistry', day: 5),
        ], hasSettings: true),
      });
    await _pumpScreen(tester, db, backups);

    expect(find.text('Backup from today, 9:30 AM'), findsOneWidget);
    expect(_ticked(tester, 'Biology'), isTrue);
    expect(_ticked(tester, 'Chemistry'), isTrue);
    expect(_ticked(tester, 'Calendar, folders and settings'), isTrue);
    // What was thrown away stays that way, and comes last.
    expect(_ticked(tester, 'Old drafts'), isFalse);
    expect(find.textContaining('Was in Recently deleted'), findsOneWidget);
    double top(String title) => tester.getTopLeft(find.text(title)).dy;
    expect(top('Chemistry'), lessThan(top('Biology')));
    expect(top('Biology'), lessThan(top('Old drafts')));

    await _tap(tester, 'Restore 2 notebooks');

    final restored = backups.restored.single;
    expect(restored.ids, {'Biology', 'Chemistry'});
    expect(restored.withSettings, isTrue);
    expect(
      find.text(
        'Restored 2 notebooks and your calendar, folders and settings.',
      ),
      findsOneWidget,
    );
    expect(find.text('Notebook list'), findsOneWidget);
    // The copy it read is gone.
    expect(backups.isOpen, isFalse);
  });

  testWidgetsWithDatabase('brings back what is in Recently deleted without '
      'saying it is already here', (tester, db) async {
    final backups = FakePhoneBackups()
      ..here = FakeBackupPlace({
        _backup(0): NotebookFileSummary([
          _entry('Biology', hereSince: 1, isDeletedHere: true),
          _entry('Physics', hereSince: 4, isDeletedHere: true),
        ], hasSettings: true),
      });
    await _pumpScreen(tester, db, backups);

    expect(
      find.textContaining('In Recently deleted on this tablet'),
      findsOneWidget,
    );
    expect(
      find.textContaining('A newer copy is in Recently deleted'),
      findsOneWidget,
    );
    // It was deleted, so it's not picked by itself.
    expect(_ticked(tester, 'Biology'), isFalse);
    expect(find.text('Restore'), findsOneWidget);
    await _tap(tester, 'Calendar, folders and settings');
    expect(find.text('Restore settings'), findsOneWidget);
    await _tap(tester, 'Calendar, folders and settings');

    await _tap(tester, 'Biology');
    await _tap(tester, 'Restore 1 notebook');

    expect(find.text('Replace "Biology"?'), findsNothing);
    expect(backups.restored.single.ids, {'Biology'});
    expect(find.text('Restored 1 notebook.'), findsOneWidget);
  });

  testWidgetsWithDatabase('goes back to how things were on another day', (
    tester,
    db,
  ) async {
    final backups = FakePhoneBackups()
      ..here = FakeBackupPlace({
        _backup(0): NotebookFileSummary([_entry('Biology', hereSince: 1)]),
        _backup(1): NotebookFileSummary([
          _entry('Biology', day: 2, hereSince: 3),
          _entry('Physics', day: 4),
        ]),
      });
    await _pumpScreen(tester, db, backups);
    expect(find.textContaining('Same as the copy here'), findsOneWidget);
    expect(_ticked(tester, 'Biology'), isFalse);

    await _tap(tester, 'Change');
    await _tap(tester, 'Yesterday, 9:30 AM');

    expect(find.text('Backup from yesterday, 9:30 AM'), findsOneWidget);
    expect(find.textContaining('Older than the copy here'), findsOneWidget);
    expect(_ticked(tester, 'Physics'), isTrue);
    await _tap(tester, 'Physics');
    await _tap(tester, 'Biology');
    await _tap(tester, 'Restore 1 notebook');
    await _tap(tester, 'Keep both');

    final restored = backups.restored.single;
    expect(restored.from.name, 'Backup 1.lockinz');
    expect(restored.ids, {'Biology'});
    expect(restored.existing, ExistingNotebooks.keepBoth);
  });

  testWidgetsWithDatabase('explains how to show the app its folder', (
    tester,
    db,
  ) async {
    final backups = FakePhoneBackups()
      ..picks = FakeBackupPlace({
        _backup(3): NotebookFileSummary([_entry('Biology')]),
      });
    await _pumpScreen(tester, db, backups);

    expect(find.textContaining('Tap "Use this folder"'), findsOneWidget);
    expect(find.byType(CheckboxListTile), findsNothing);
    expect(backups.asked, 0);
    await _tap(tester, 'Pick the folder');

    expect(backups.asked, 1);
    expect(_ticked(tester, 'Biology'), isTrue);
  });

  testWidgetsWithDatabase('asks for the folder at once when it has to', (
    tester,
    db,
  ) async {
    final backups = FakePhoneBackups();
    await _pumpScreen(tester, db, backups, picksFolder: true);
    // They changed their mind.
    expect(backups.asked, 1);
    expect(find.textContaining('Tap "Use this folder"'), findsOneWidget);

    // One without backups.
    backups.picks = FakeBackupPlace();
    await _tap(tester, 'Pick the folder');
    expect(
      find.textContaining("There's no backup in that folder"),
      findsOneWidget,
    );

    backups.picks = PlatformException(code: 'not_picked');
    await _tap(tester, 'Pick the folder');
    expect(find.textContaining('no screen for picking'), findsOneWidget);
    expect(backups.asked, 3);
  });

  testWidgetsWithDatabase('says when the files are one folder up', (
    tester,
    db,
  ) async {
    final backup = NotebookFileSummary([_entry('Biology')], filesElsewhere: 2);
    final backups = FakePhoneBackups()
      ..picks = FakeBackupPlace({_backup(0): backup}, false);
    await _pumpScreen(tester, db, backups, picksFolder: true);
    final note = find.textContaining('are one folder up');
    expect(note, findsOneWidget);

    backups.picks = FakeBackupPlace({_backup(0): backup});
    await _tap(tester, 'Pick the folder');

    expect(note, findsNothing);
    expect(_ticked(tester, 'Biology'), isTrue);
  });

  testWidgetsWithDatabase('says when files are gone from the folder', (
    tester,
    db,
  ) async {
    final backups = FakePhoneBackups()
      ..missing = 2
      ..here = FakeBackupPlace({
        _backup(0): NotebookFileSummary([_entry('Biology')]),
      });
    await _pumpScreen(tester, db, backups);

    await _tap(tester, 'Restore 1 notebook');

    expect(
      find.text(
        "Restored 1 notebook. 2 PDFs, pictures and recordings weren't in the "
        'backup any more.',
      ),
      findsOneWidget,
    );
  });

  testWidgetsWithDatabase('offers another day when one is damaged', (
    tester,
    db,
  ) async {
    final backups = FakePhoneBackups()
      ..here = FakeBackupPlace({
        _backup(0): const NotebookFileException(NotebookFileProblem.unreadable),
        _backup(1): const NotebookFileException(NotebookFileProblem.tooNew),
        _backup(2): NotebookFileSummary([_entry('Biology')]),
      });
    await _pumpScreen(tester, db, backups);
    expect(find.textContaining('This backup is damaged'), findsOneWidget);
    expect(find.byType(CheckboxListTile), findsNothing);

    await _tap(tester, 'Pick another day');
    await _tap(tester, 'Yesterday, 9:30 AM');
    expect(find.textContaining('newer version of LockIn Z'), findsOneWidget);

    await _tap(tester, 'Pick another day');
    await tester.tap(find.textContaining('Backup 2.lockinz'));
    await tester.pumpAndSettle();
    expect(_ticked(tester, 'Biology'), isTrue);
  });

  testWidgetsWithDatabase('says when there is no room to bring it back', (
    tester,
    db,
  ) async {
    final backups = FakePhoneBackups()
      ..restoreError = PhoneFullException()
      ..here = FakeBackupPlace({
        _backup(0): NotebookFileSummary([_entry('Biology')]),
      });
    await _pumpScreen(tester, db, backups);

    await _tap(tester, 'Restore 1 notebook');

    expect(find.textContaining("There's too little room"), findsOneWidget);
    // It can be tried again.
    backups.restoreError = null;
    await _tap(tester, 'Restore 1 notebook');
    expect(find.text('Notebook list'), findsOneWidget);
  });
}
