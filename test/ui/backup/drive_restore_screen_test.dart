import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/drive_backup_repository.dart';
import 'package:lockin_z/data/repositories/image_repository.dart';
import 'package:lockin_z/data/repositories/notebook_repository.dart';
import 'package:lockin_z/data/repositories/pdf_repository.dart';
import 'package:lockin_z/data/repositories/planner_repository.dart';
import 'package:lockin_z/data/repositories/reminder_repository.dart';
import 'package:lockin_z/data/repositories/settings_repository.dart';
import 'package:lockin_z/data/repositories/sticker_repository.dart';
import 'package:lockin_z/data/services/alarms.dart';
import 'package:lockin_z/domain/models/drive_backup.dart';
import 'package:lockin_z/domain/models/plan_item.dart';
import 'package:lockin_z/routing/routes.dart';
import 'package:lockin_z/ui/backup/view_models/drive_restore_view_model.dart';
import 'package:lockin_z/ui/backup/widgets/drive_restore_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../helpers/alarms.dart';
import '../../helpers/fonts.dart';
import '../../helpers/database.dart';
import '../../helpers/drive.dart';
import '../../helpers/images.dart';
import '../../helpers/pdf.dart';
import '../../helpers/recording.dart';
import '../../helpers/reminders.dart';

/// A phone's files and its Google account.
class _Phone {
  _Phone(this.db);

  final AppDatabase db;
  final account = FakeGoogleAccount();
  final pdfStore = MemoryPdfStore();
  final recordingParts = FakeRecordingParts();
  final stickerStore = MemoryImageStore();
  final alarms = FakeAlarms();

  late final backups = DriveBackupRepository(
    db,
    pdfStore,
    recordingParts.store,
    account: account,
    stickerStore: stickerStore,
    fontStore: MemoryFontStore(),
    network: FakeNetworkStatus(),
    staging: MemoryStagingFolder(),
  );

  /// Backs up "Biology", the only notebook, and [stickers] stickers, then
  /// deletes them here unless [keepHere], as a new phone would be.
  Future<void> backUpBiology({bool keepHere = false, int stickers = 0}) async {
    final notebooks = NotebookRepository(db);
    final notebook = await notebooks.createNotebook('Biology');
    final collection = StickerRepository(db, stickerStore);
    for (var i = 0; i < stickers; i++) {
      await collection.addSticker(width: 10, height: 10);
    }
    await backups.connect();
    await backups.backUp(settings: await SettingsRepository(db).userSettings());
    if (keepHere) return;
    await notebooks.deleteNotebook(notebook.id);
    for (final sticker in await collection.stickers()) {
      await collection.deleteSticker(sticker.id);
    }
  }

  Future<List<String>> titles() async => [
    for (final row in await db.select(db.notebooks).get()) row.title,
  ];
}

Future<void> _pumpScreen(WidgetTester tester, _Phone phone) async {
  final router = GoRouter(
    initialLocation: Routes.driveRestorePath,
    routes: [
      GoRoute(
        path: Routes.notebooks,
        builder: (context, state) =>
            const Scaffold(body: Text('Notebook list')),
        routes: [
          GoRoute(
            path: '${Routes.settings}/${Routes.backup}/${Routes.driveBackup}',
            builder: (context, state) => const Text('Backup screen'),
            routes: [
              GoRoute(
                path: Routes.driveRestore,
                builder: (context, state) => ChangeNotifierProvider(
                  create: (_) => DriveRestoreViewModel(
                    driveBackupRepository: phone.backups,
                    settingsRepository: SettingsRepository(phone.db),
                    plannerRepository: PlannerRepository(phone.db),
                    reminderRepository: ReminderRepository(
                      FakeReminders(),
                      alarms: phone.alarms,
                    ),
                    pdfRepository: PdfRepository(
                      phone.db,
                      phone.pdfStore,
                      reader: FakePdfReader(),
                    ),
                    recordingRepository: phone.recordingParts.repository(
                      phone.db,
                    ),
                    imageRepository: ImageRepository(
                      phone.db,
                      MemoryImageStore(),
                      decoder: FakePictureDecoder(),
                    ),
                  ),
                  child: const DriveRestoreScreen(),
                ),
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
  final finder = find.text(text).last;
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

bool? _ticked(WidgetTester tester, String title) => tester
    .widget<CheckboxListTile>(find.widgetWithText(CheckboxListTile, title))
    .value;

void main() {
  testWidgetsWithDatabase('restores notebooks onto a new phone', (
    tester,
    db,
  ) async {
    final phone = _Phone(db);
    await phone.backUpBiology();
    await _pumpScreen(tester, phone);

    expect(find.textContaining('Not on this tablet'), findsOneWidget);
    expect(_ticked(tester, 'Biology'), isTrue);
    // A new phone: the settings come too.
    expect(_ticked(tester, 'Calendar, folders and settings'), isTrue);

    await _tap(tester, 'Restore 1 notebook');

    expect(
      find.text('Restored 1 notebook and your calendar, folders and settings.'),
      findsOneWidget,
    );
    expect(find.text('Notebook list'), findsOneWidget);
    expect(await phone.titles(), ['Biology']);
  });

  testWidgetsWithDatabase('has alarms ring as the backup says', (
    tester,
    db,
  ) async {
    final phone = _Phone(db);
    final planner = PlannerRepository(db);
    final now = DateTime.now().toUtc();
    final lesson = await planner.add(
      PlanItem(
        id: '',
        title: 'Biology',
        kind: PlanKind.lesson,
        startsAt: now.add(const Duration(days: 1)),
        createdAt: now,
        updatedAt: now,
      ),
    );
    await phone.backUpBiology();
    // Set here before the backup's copy lost its alarm on another device.
    await planner.update(
      lesson.copyWith(remindBefore: const Duration(minutes: 30), alarm: true),
    );
    phone.alarms.ringing = [
      Alarm(at: now, title: 'Class: Biology', starts: lesson.startsAt),
    ];
    await (db.update(db.planItems)).write(
      PlanItemsCompanion(
        updatedAt: Value(now.subtract(const Duration(days: 1))),
      ),
    );
    await _pumpScreen(tester, phone);

    await _tap(tester, 'Restore 1 notebook');

    expect((await planner.items()).single.rings, isFalse);
    expect(phone.alarms.ringing, isEmpty);
  });

  testWidgetsWithDatabase('says when stickers came back too', (
    tester,
    db,
  ) async {
    final phone = _Phone(db);
    await phone.backUpBiology(stickers: 2);
    await _pumpScreen(tester, phone);

    await _tap(tester, 'Restore 1 notebook');

    expect(
      find.text(
        'Restored 1 notebook, 2 stickers and your calendar, folders and '
        'settings.',
      ),
      findsOneWidget,
    );
    expect(
      await StickerRepository(db, phone.stickerStore).stickers(),
      hasLength(2),
    );
  });

  testWidgetsWithDatabase('asks before replacing notebooks here', (
    tester,
    db,
  ) async {
    final phone = _Phone(db);
    await phone.backUpBiology(keepHere: true);
    await _pumpScreen(tester, phone);

    expect(find.textContaining('Same as the copy here'), findsOneWidget);
    expect(_ticked(tester, 'Biology'), isFalse);
    expect(_ticked(tester, 'Calendar, folders and settings'), isFalse);
    // Nothing is picked.
    expect(find.text('Restore'), findsOneWidget);

    await _tap(tester, 'Biology');
    await _tap(tester, 'Restore 1 notebook');
    expect(
      find.text(
        '"Biology" is already here. Replace it with the copy in the backup, '
        'or keep both? Both were last changed at the same time.',
      ),
      findsOneWidget,
    );
    await _tap(tester, 'Keep both');

    expect(find.text('Restored 1 notebook.'), findsOneWidget);
    expect(await phone.titles(), unorderedEquals(['Biology', 'Biology (2)']));
  });

  testWidgetsWithDatabase('says when the backup can\'t be read', (
    tester,
    db,
  ) async {
    final phone = _Phone(db);
    await phone.backUpBiology();
    phone.account.drive.error = const DriveBackupException(
      DriveBackupProblem.failed,
    );
    await _pumpScreen(tester, phone);

    expect(
      find.text(
        "Couldn't get your notebooks from Google Drive. Check your internet "
        'connection and try again.',
      ),
      findsOneWidget,
    );
    await _tap(tester, 'Try again');

    expect(find.text('Biology'), findsOneWidget);
  });

  testWidgetsWithDatabase('says when there\'s nothing to restore', (
    tester,
    db,
  ) async {
    final phone = _Phone(db);
    await phone.backups.connect();
    await _pumpScreen(tester, phone);

    expect(
      find.text("There's nothing in your Google Drive backup yet."),
      findsOneWidget,
    );
  });
}
