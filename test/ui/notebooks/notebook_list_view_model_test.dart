import 'dart:async';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/drive_backup_repository.dart';
import 'package:lockin_z/data/repositories/image_repository.dart';
import 'package:lockin_z/data/repositories/notebook_file_repository.dart';
import 'package:lockin_z/data/repositories/notebook_repository.dart';
import 'package:lockin_z/data/repositories/opened_file_repository.dart';
import 'package:lockin_z/data/repositories/page_repository.dart';
import 'package:lockin_z/data/repositories/pdf_repository.dart';
import 'package:lockin_z/data/repositories/phone_folder_repository.dart';
import 'package:lockin_z/data/repositories/photo_repository.dart';
import 'package:lockin_z/data/repositories/planner_repository.dart';
import 'package:lockin_z/data/repositories/reminder_repository.dart';
import 'package:lockin_z/data/repositories/scan_repository.dart';
import 'package:lockin_z/data/repositories/settings_repository.dart';
import 'package:lockin_z/domain/models/drive_backup.dart';
import 'package:lockin_z/domain/models/library.dart';
import 'package:lockin_z/domain/models/notebook.dart';
import 'package:lockin_z/domain/models/notebook_file.dart';
import 'package:lockin_z/domain/models/opened_file.dart';
import 'package:lockin_z/domain/models/phone_backup.dart';
import 'package:lockin_z/domain/models/plan_item.dart';
import 'package:lockin_z/domain/models/tool_preferences.dart';
import 'package:lockin_z/ui/notebooks/view_models/notebook_list_view_model.dart';
import 'package:lockin_z/ui/settings/view_models/settings_view_model.dart';

import '../../helpers/alarms.dart';
import '../../helpers/fonts.dart';
import '../../helpers/drive.dart';
import '../../helpers/images.dart';
import '../../helpers/notebook_file.dart';
import '../../helpers/opened_files.dart';
import '../../helpers/pdf.dart';
import '../../helpers/phone_backups.dart';
import '../../helpers/phone_folder.dart';
import '../../helpers/photos.dart';
import '../../helpers/recording.dart';
import '../../helpers/reminders.dart';

void main() {
  late AppDatabase db;
  late MemoryPdfStore pdfStore;
  late FakeRecordingParts recordingParts;
  late MemoryImageStore imageStore;
  late FakeNotebookArchive archive;
  late FakeOpenedFiles openedFiles;
  late FakePhotoPicker picker;
  late ScanRepository scans;
  late FakeGoogleAccount googleAccount;
  late FakeNetworkStatus network;
  late DriveBackupRepository backups;
  late FakePhoneFolder phoneFolder;
  late FakePhoneBackups phoneBackups;
  late NotebookFileRepository files;
  late FakeAlarms alarms;
  late NotebookListViewModel viewModel;

  NotebookListViewModel open({PdfRepository? pdfRepository}) =>
      NotebookListViewModel(
        notebookRepository: NotebookRepository(db),
        pdfRepository:
            pdfRepository ??
            PdfRepository(db, pdfStore, reader: FakePdfReader()),
        recordingRepository: recordingParts.repository(db),
        imageRepository: ImageRepository(
          db,
          imageStore,
          decoder: FakePictureDecoder(),
        ),
        settingsRepository: SettingsRepository(db),
        plannerRepository: PlannerRepository(db),
        reminderRepository: ReminderRepository(FakeReminders(), alarms: alarms),
        driveBackupRepository: backups,
        phoneFolderRepository: PhoneFolderRepository(
          db,
          pdfStore,
          recordingParts.store,
          imageStore,
          folder: phoneFolder,
        ),
        phoneBackupRepository: phoneBackups,
        notebookFileRepository: files,
        openedFileRepository: OpenedFileRepository(files: openedFiles),
        scanRepository: scans,
      );

  /// A backup file with everything in the app.
  Future<String> everything() async => files.exportEverything(
    settings: await SettingsRepository(db).userSettings(),
  );

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    pdfStore = MemoryPdfStore();
    recordingParts = FakeRecordingParts();
    imageStore = MemoryImageStore();
    archive = FakeNotebookArchive();
    openedFiles = FakeOpenedFiles();
    picker = FakePhotoPicker();
    scans = ScanRepository(
      PhotoRepository(SettingsRepository(db), picker: picker),
      SettingsRepository(db),
      picker: picker,
      store: MemoryScanStore(),
      decoder: FakePictureDecoder(),
    );
    files = NotebookFileRepository(
      db,
      pdfStore,
      recordingParts.store,
      fontStore: MemoryFontStore(),
      archive: archive,
    );
    googleAccount = FakeGoogleAccount();
    network = FakeNetworkStatus();
    backups = DriveBackupRepository(
      db,
      pdfStore,
      recordingParts.store,
      fontStore: MemoryFontStore(),
      account: googleAccount,
      network: network,
    );
    phoneFolder = FakePhoneFolder();
    phoneBackups = FakePhoneBackups();
    alarms = FakeAlarms();
    viewModel = open();
  });

  tearDown(() async {
    viewModel.dispose();
    await db.close();
  });

  test('starts loading, then shows an empty list', () async {
    expect(viewModel.isLoading, isTrue);

    await _nextChange(viewModel);

    expect(viewModel.isLoading, isFalse);
    expect(viewModel.hasError, isFalse);
    expect(viewModel.notebooks, isEmpty);
  });

  test('follows creates, renames and deletes', () async {
    await _nextChange(viewModel);

    var changed = _nextChange(viewModel);
    final notebook = await viewModel.createNotebook('Biology');
    await changed;
    expect(viewModel.notebooks.single.title, 'Biology');

    changed = _nextChange(viewModel);
    await viewModel.renameNotebook(notebook.id, 'Biology 101');
    await changed;
    expect(viewModel.notebooks.single.title, 'Biology 101');

    changed = _nextChange(viewModel);
    await viewModel.deleteNotebook(notebook.id);
    await changed;
    expect(viewModel.notebooks, isEmpty);
  });

  test('imports a PDF as a notebook named after the file', () async {
    await _nextChange(viewModel);
    final states = <bool>[];
    viewModel.addListener(() => states.add(viewModel.isImporting));

    final notebook = await viewModel.importPdf(
      '/Download/Week 1.pdf',
      fileName: 'Week 1.pdf',
    );

    expect(notebook!.title, 'Week 1');
    expect(states.first, isTrue);
    expect(viewModel.isImporting, isFalse);
    final pages = await PageRepository(db).getPages(notebook.id);
    expect(pages.single.pdf, isNotNull);
    expect(pdfStore.files.values, ['/Download/Week 1.pdf']);
  });

  test('makes a notebook file, finishing cut-off recordings first', () async {
    final notebook = await viewModel.createNotebook('Biology');
    const recordingId = '01936f1e-0000-7000-8000-000000000001';
    final now = DateTime.utc(2026, 12, 16, 9);
    await db
        .into(db.recordings)
        .insert(
          RecordingRow(
            id: recordingId,
            notebookId: notebook.id,
            startedAt: now,
            createdAt: now,
            updatedAt: now,
          ),
        );
    recordingParts.store.files.add(
      await recordingParts.store.capturePath(recordingId),
    );
    final states = <bool>[];
    viewModel.addListener(() {
      if (states.lastOrNull != viewModel.isExporting) {
        states.add(viewModel.isExporting);
      }
    });

    final path = await viewModel.exportNotebook(notebook.id);

    expect(path, '/exports/Biology.lockinz');
    expect(archive.written[path]!.files.keys, ['recordings/$recordingId.m4a']);
    expect(states, [true, false]);
  });

  test('makes one notebook file at a time', () async {
    final notebook = await viewModel.createNotebook('Biology');

    final first = viewModel.exportNotebook(notebook.id);
    final second = await viewModel.exportNotebook(notebook.id);

    expect(second, isNull);
    expect(await first, '/exports/Biology.lockinz');
    expect(archive.written, hasLength(1));
  });

  test(
    'imports a notebook file, then deletes files no notebook uses',
    () async {
      final notebook = await viewModel.createNotebook('Biology');
      final path = (await viewModel.exportNotebook(notebook.id))!;
      pdfStore.files['left-behind'] = '/Download/old.pdf';
      final states = <bool>[];
      viewModel.addListener(() {
        if (states.lastOrNull != viewModel.isImporting) {
          states.add(viewModel.isImporting);
        }
      });

      final summary = await viewModel.readNotebookFile(path);
      final imported = await viewModel.importNotebookFile(
        path,
        existing: ExistingNotebooks.keepBoth,
      );

      expect(summary.existing.single.title, 'Biology');
      expect(imported.single.title, 'Biology (2)');
      expect(states, [true, false]);
      expect(pdfStore.files, isEmpty);
    },
  );

  test('restores a backup\'s settings with its notebooks', () async {
    final settings = SettingsRepository(db);
    await settings.setToolPreferences(
      const ToolPreferences(tool: EditorTool.pencil),
    );
    final notebook = await viewModel.createNotebook('Biology');
    final path = await everything();
    await settings.setToolPreferences(
      const ToolPreferences(tool: EditorTool.highlighter),
    );

    final imported = await viewModel.importNotebookFile(
      path,
      existing: ExistingNotebooks.replace,
    );

    expect(imported.single.id, notebook.id);
    expect((await settings.toolPreferences()).tool, EditorTool.pencil);
  });

  test("a backup's alarms ring without opening the planner", () async {
    final planner = PlannerRepository(db);
    final now = DateTime.now().toUtc();
    final lesson = await planner.add(
      PlanItem(
        id: '',
        title: 'Biology',
        kind: PlanKind.lesson,
        startsAt: now.add(const Duration(days: 1)),
        remindBefore: const Duration(minutes: 30),
        alarm: true,
        createdAt: now,
        updatedAt: now,
      ),
    );
    final withAlarm = await everything();
    await planner.delete(lesson.id);

    await viewModel.importNotebookFile(
      withAlarm,
      existing: ExistingNotebooks.replace,
    );
    await pumpEventQueue();

    expect(alarms.ringing.single.title, 'Class: Biology');
  });

  test('backs up to Google Drive by itself, on Wi-Fi only', () async {
    await backups.connect();
    await backups.setMode(DriveBackupMode.automatic);
    await viewModel.createNotebook('Biology');
    network.unmetered = false;

    await viewModel.appPaused();
    expect(googleAccount.drive.files, isEmpty);

    network.unmetered = true;
    await viewModel.appPaused();
    final manifest = googleAccount.drive.appJson('backup.json');
    expect(manifest['notebooks'], hasLength(1));
    expect(viewModel.offersBackup, isFalse);
  });

  test(
    "copies new files to the phone's folder, and deletes old ones",
    () async {
      final notebook = await viewModel.importPdf(
        '/Download/Week 1.pdf',
        fileName: 'Week 1.pdf',
      );

      await viewModel.appPaused();
      expect(phoneFolder.files, {'Week 1/Week 1.pdf'});

      await viewModel.deleteNotebook(notebook!.id);
      await viewModel.appPaused();
      expect(phoneFolder.files, isEmpty);
    },
  );

  test("copies by itself what's new when the app opens", () async {
    await viewModel.importPdf('/Download/Week 1.pdf', fileName: 'Week 1.pdf');

    viewModel.dispose();
    viewModel = open();
    await phoneFolder.saved;

    expect(phoneFolder.files, {'Week 1/Week 1.pdf'});
  });

  group('backs up on this device by itself', () {
    test('at once when the user leaves the app', () async {
      await viewModel.appPaused();
      await viewModel.appPaused();

      // The backup itself sees whether anything changed.
      expect(phoneBackups.made, [false, false]);
    });

    test('and says when that fails, until it works', () async {
      // The app's menu shows it.
      final settings = SettingsViewModel(phoneBackupRepository: phoneBackups);
      addTearDown(settings.dispose);
      await pumpEventQueue();
      expect(settings.backupFails, isFalse);

      phoneBackups.error = const PhoneBackupException(PhoneBackupProblem.full);
      await viewModel.appPaused();
      await pumpEventQueue();
      expect(settings.backupFails, isTrue);

      phoneBackups
        ..error = null
        ..current = const PhoneBackupStatus(isOn: true);
      await viewModel.appPaused();
      await pumpEventQueue();
      expect(settings.backupFails, isFalse);
    });

    test('unless the device has no folder for it', () async {
      phoneBackups
        ..isAvailable = false
        ..earlier = EarlierBackup(savedAt: DateTime.now(), canRead: true);

      await viewModel.appPaused();

      expect(phoneBackups.made, isEmpty);
      expect(await viewModel.takeEarlierBackup(), isNull);
    });
  });

  test('asks about Google Drive backup only once', () async {
    expect(await viewModel.takeDriveQuestion(), isTrue);
    expect(await viewModel.takeDriveQuestion(), isFalse);
  });

  test("doesn't ask about Google Drive backup once it's on", () async {
    await backups.connect();

    expect(await viewModel.takeDriveQuestion(), isFalse);
  });

  test('offers to back up to Google Drive, when asked to ask', () async {
    await backups.connect();
    await backups.setMode(DriveBackupMode.ask);
    await viewModel.createNotebook('Biology');

    await viewModel.appPaused();
    expect(viewModel.offersBackup, isTrue);
    expect(googleAccount.drive.files, isEmpty);

    await viewModel.backUpNow();
    expect(viewModel.offersBackup, isFalse);
    expect(googleAccount.drive.files, isNotEmpty);

    await viewModel.createNotebook('Physics');
    await viewModel.appPaused();
    expect(viewModel.offersBackup, isTrue);
    viewModel.dismissBackupOffer();
    await viewModel.appPaused();
    expect(viewModel.offersBackup, isFalse);
  });

  test('takes files other apps open with it', () async {
    expect(viewModel.hasOpenedFiles, isTrue);
    expect(await viewModel.takeOpenedFiles(), isNull);
    expect(viewModel.hasOpenedFiles, isFalse);

    final changed = _nextChange(viewModel);
    openedFiles.open(sentFile('/cache/Biology.lockinz', FileKind.notebook));
    await changed;

    expect(viewModel.hasOpenedFiles, isTrue);
    final sent = await viewModel.takeOpenedFiles();
    expect(sent?.files.single.name, 'Biology.lockinz');
    expect(openedFiles.timesDone, 0);
    await viewModel.doneWithOpenedFiles();
    expect(openedFiles.timesDone, 1);
  });

  test('gives up files that take too long to come', () async {
    final changed = _nextChange(viewModel);
    openedFiles.openSlowly();
    await changed;

    final sent = viewModel.takeOpenedFiles();
    await viewModel.giveUpOpenedFiles();
    expect(await sent, isNull);
  });

  test('finds the notebook made from the same PDF', () async {
    expect(await viewModel.notebookWithPdf('/a.pdf'), isNull);
    final notebook = await viewModel.importPdf('/a.pdf', fileName: 'a.pdf');
    await viewModel.importPdf('/b.pdf', fileName: 'b.pdf');

    final found = await viewModel.notebookWithPdf('/a.pdf');
    expect(found?.notebook.id, notebook!.id);
    expect(found?.path, '/pdfs/${pdfStore.files.keys.first}.pdf');

    // One the user deleted isn't what they want to see.
    await viewModel.moveToBin(notebook.id);
    expect(await viewModel.notebookWithPdf('/a.pdf'), isNull);
  });

  test('makes pages of pictures other apps share', () async {
    final biology = await viewModel.createNotebook('Biology');
    await _nextChange(viewModel);
    final pictures = [
      for (final name in ['one', 'two'])
        OpenedFile(
          path: '/cache/$name.jpg',
          name: '$name.jpg',
          kind: FileKind.picture,
        ),
    ];

    // For a new notebook, in the folder being shown.
    final folder = await viewModel.createFolder('School');
    viewModel.openFolder(folder.id);
    expect(await viewModel.startScanWith(pictures), 2);
    var scan = (await scans.current())!;
    expect(scan.notebookId, isNull);
    expect(scan.folderId, folder.id);
    expect(scan.pages, hasLength(2));
    expect(picker.kept.keys, ['/cache/one.jpg', '/cache/two.jpg']);
    await scans.clear();

    // For the end of one that's there.
    expect(await viewModel.startScanWith(pictures, notebookId: biology.id), 2);
    scan = (await scans.current())!;
    expect(scan.notebookId, biology.id);
    expect(scan.folderId, isNull);
    expect(
      scan.afterPageId,
      (await PageRepository(db).getPages(biology.id)).last.id,
    );

    // With those being gone through already.
    expect(await viewModel.addToScan(pictures), 2);
    expect((await scans.current())!.pages, hasLength(4));
  });

  test('returns nothing for files that are not PDFs', () async {
    viewModel.dispose();
    viewModel = open(
      pdfRepository: PdfRepository(db, pdfStore, reader: FakePdfReader(null)),
    );

    final notebook = await viewModel.importPdf('/a.pdf', fileName: 'a.pdf');

    expect(notebook, isNull);
    expect(viewModel.isImporting, isFalse);
    expect(pdfStore.files, isEmpty);
  });

  test('deleting a notebook deletes its PDF', () async {
    final kept = await viewModel.importPdf('/a.pdf', fileName: 'a.pdf');
    final deleted = await viewModel.importPdf('/b.pdf', fileName: 'b.pdf');

    await viewModel.deleteNotebook(deleted!.id);

    final keptPage = (await PageRepository(db).getPages(kept!.id)).single;
    expect(pdfStore.files.keys, [keptPage.pdf!.fileId]);
  });

  test('deleting a notebook deletes its recordings', () async {
    final notebooks = NotebookRepository(db);
    final kept = await notebooks.createNotebook('Kept');
    final deleted = await notebooks.createNotebook('Deleted');
    final recordings = recordingParts.repository(db);
    final keptRecording = await recordings.startRecording(kept.id);
    await keptRecording.stop();
    await (await recordings.startRecording(deleted.id)).stop();

    await viewModel.deleteNotebook(deleted.id);

    expect(recordingParts.store.files, {
      '/recordings/${keptRecording.recording.id}.m4a',
    });
  });

  group('picking many', () {
    late Notebook cells;
    late Notebook genes;
    late Notebook wars;
    late Folder biology;
    late Folder history;

    setUp(() async {
      await _nextChange(viewModel);
      cells = await viewModel.createNotebook('Cells');
      genes = await viewModel.createNotebook('Genes');
      wars = await viewModel.createNotebook('Wars');
      biology = await viewModel.createFolder('Biology');
      history = await viewModel.createFolder('History');
      await pumpEventQueue();
    });

    test('picks and lets go, and picks all that is shown', () async {
      expect(viewModel.isSelecting, isFalse);

      viewModel
        ..toggleNotebook(cells.id)
        ..toggleFolder(biology.id);
      expect(viewModel.isSelecting, isTrue);
      expect(viewModel.selectedCount, 2);
      expect(viewModel.isNotebookSelected(cells.id), isTrue);
      expect(viewModel.allSelected, isFalse);

      viewModel.selectAll();
      expect(viewModel.selectedNotebooks, {cells.id, genes.id, wars.id});
      expect(viewModel.selectedFolders, {biology.id, history.id});
      expect(viewModel.allSelected, isTrue);

      viewModel.toggleNotebook(cells.id);
      expect(viewModel.isNotebookSelected(cells.id), isFalse);
      viewModel.clearSelection();
      expect(viewModel.isSelecting, isFalse);
    });

    test('moves what is picked together', () async {
      viewModel
        ..toggleNotebook(cells.id)
        ..toggleNotebook(genes.id)
        ..toggleFolder(history.id);
      expect(viewModel.selectedFrom, (folderId: null));

      await viewModel.moveSelected(biology.id);

      expect(viewModel.isSelecting, isFalse);
      final library = viewModel.library;
      expect(library.folderOf(cells.id), biology.id);
      expect(library.folderOf(genes.id), biology.id);
      expect(library.folderOf(wars.id), isNull);
      expect(library.folders[history.id]?.parentId, biology.id);

      // From different places, it's in none of them.
      viewModel
        ..showLabel(null)
        ..setSearch('s')
        ..toggleNotebook(genes.id)
        ..toggleNotebook(wars.id);
      expect(viewModel.selectedFrom, isNull);
    });

    test('puts back what was moved, each where it was', () async {
      await viewModel.moveNotebook(genes.id, history.id);
      await pumpEventQueue();
      viewModel
        ..pickNotebook(cells.id)
        ..pickNotebook(cells.id)
        ..pickNotebook(genes.id)
        ..pickFolder(history.id);
      expect(viewModel.selectedCount, 3);

      final were = await viewModel.moveSelected(biology.id);
      await pumpEventQueue();
      expect(viewModel.library.folderOf(cells.id), biology.id);
      expect(viewModel.library.folderOf(genes.id), biology.id);
      expect(viewModel.library.folders[history.id]?.parentId, biology.id);

      await viewModel.putBack(were);
      await pumpEventQueue();
      expect(viewModel.library.folderOf(cells.id), isNull);
      expect(viewModel.library.folderOf(genes.id), history.id);
      expect(viewModel.library.folders[history.id]?.parentId, isNull);
    });

    test("a folder isn't moved inside itself", () async {
      viewModel
        ..toggleFolder(biology.id)
        ..toggleNotebook(cells.id);

      await viewModel.moveSelected(biology.id);

      expect(viewModel.library.folders[biology.id]?.parentId, isNull);
      expect(viewModel.library.folderOf(cells.id), biology.id);
    });

    test('deletes what is picked, and brings the notebooks back', () async {
      await viewModel.moveNotebook(wars.id, history.id);
      viewModel
        ..toggleNotebook(cells.id)
        ..toggleNotebook(genes.id)
        ..toggleFolder(history.id);

      var changed = _nextChange(viewModel);
      final binned = await viewModel.deleteSelected();
      await changed;
      await pumpEventQueue();

      expect(binned, unorderedEquals([cells.id, genes.id]));
      expect(viewModel.isSelecting, isFalse);
      expect(
        viewModel.notebooks.map((n) => n.title),
        unorderedEquals(['Wars']),
      );
      // What was in the folder stays, in the folder it was in.
      expect(viewModel.library.folders.keys, [biology.id]);
      expect(viewModel.library.folderOf(wars.id), isNull);

      changed = _nextChange(viewModel);
      await viewModel.restoreAllFromBin(binned);
      await changed;
      await pumpEventQueue();
      expect(
        viewModel.notebooks.map((n) => n.title),
        unorderedEquals(['Cells', 'Genes', 'Wars']),
      );
    });

    test(
      'lets go when what is shown changes, or what is picked goes',
      () async {
        viewModel.toggleNotebook(cells.id);
        viewModel.openFolder(biology.id);
        expect(viewModel.isSelecting, isFalse);

        viewModel
          ..openFolder(null)
          ..toggleNotebook(cells.id)
          ..setSearch('c');
        expect(viewModel.isSelecting, isFalse);
        viewModel
          ..setSearch('')
          ..toggleNotebook(cells.id)
          ..toggleFolder(history.id);

        await viewModel.deleteNotebook(cells.id);
        await viewModel.deleteFolder(history.id);
        await pumpEventQueue();
        expect(viewModel.isSelecting, isFalse);
      },
    );
  });

  test('deleting a notebook deletes its images', () async {
    final notebooks = NotebookRepository(db);
    final kept = await notebooks.createNotebook('Kept');
    final deleted = await notebooks.createNotebook('Deleted');
    final temp = await Directory.systemTemp.createTemp('notebook_list_test');
    addTearDown(() => temp.delete(recursive: true));
    final file = File('${temp.path}/capture.png')
      ..writeAsBytesSync(fakeImage(40, 30));
    final images = ImageRepository(
      db,
      imageStore,
      decoder: FakePictureDecoder(),
    );
    final keptImage = await images.importImage(
      kept.id,
      file.path,
      name: 'capture.png',
    );
    await images.importImage(deleted.id, file.path, name: 'capture.png');

    await viewModel.deleteNotebook(deleted.id);

    expect(await imageStore.fileIds(), {keptImage.id});
  });
}

/// Completes the next time [notifier] notifies its listeners.
Future<void> _nextChange(ChangeNotifier notifier) {
  final completer = Completer<void>();
  void listener() {
    notifier.removeListener(listener);
    completer.complete();
  }

  notifier.addListener(listener);
  return completer.future;
}
