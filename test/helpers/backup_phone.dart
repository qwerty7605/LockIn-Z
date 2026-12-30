import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/database/notebook_data.dart';
import 'package:lockin_z/data/repositories/notebook_file_repository.dart';
import 'package:lockin_z/data/repositories/notebook_repository.dart';
import 'package:lockin_z/data/repositories/page_repository.dart';
import 'package:lockin_z/data/repositories/phone_backup_repository.dart';
import 'package:lockin_z/data/repositories/phone_folder_repository.dart';
import 'package:lockin_z/data/repositories/settings_repository.dart';
import 'package:lockin_z/data/services/backup_place.dart';
import 'package:lockin_z/data/services/font_store.dart';
import 'package:lockin_z/data/services/image_store.dart';
import 'package:lockin_z/data/services/notebook_archive.dart';
import 'package:lockin_z/data/services/pdf_store.dart';
import 'package:lockin_z/data/services/phone_folder.dart';
import 'package:lockin_z/data/services/recording_store.dart';
import 'package:lockin_z/data/services/staging_folder.dart';
import 'package:lockin_z/domain/models/notebook.dart';
import 'package:lockin_z/domain/models/page_change.dart';
import 'package:lockin_z/domain/models/page_image.dart';
import 'package:lockin_z/domain/models/stroke.dart';
import 'package:path/path.dart' as p;

import 'hostile_notebook.dart';
import 'images.dart';
import 'pdf.dart';

/// The app on a phone, with real files: its own in [inApp], and those anyone
/// can see in [documents]. Installing the app again is another one of these
/// with the same [documents].
class BackupPhone {
  BackupPhone(this.inApp, this.documents, {DateTime? now})
    : now = now ?? DateTime(2026, 12, 25, 9, 30);

  /// Where the app keeps its own files.
  final Directory inApp;

  /// The phone's Documents folder.
  final Directory documents;

  /// What the phone's clock shows.
  DateTime now;

  /// Whether the user lets the app keep files in [documents].
  bool isAllowed = true;
  int freeBytes = 1 << 40;

  Future<Directory> Function() _dir(String name) =>
      () async => Directory(p.join(inApp.path, name));

  final db = AppDatabase(NativeDatabase.memory());
  late final pdfs = PdfStore(directory: _dir('pdfs'));
  late final recordings = RecordingStore(directory: _dir('recordings'));
  late final images = ImageStore(directory: _dir('images'));
  late final stickers = ImageStore(directory: _dir('stickers'));
  late final fonts = FontStore(directory: _dir('fonts'));
  late final notebooks = NotebookRepository(db);
  late final pages = PageRepository(db);
  late final settings = SettingsRepository(db);

  late final phoneFolder = PhoneFolder(
    documents: () async => isAllowed ? documents.path : null,
    freeBytes: () async => freeBytes,
  );
  late final copies = PhoneFolderRepository(
    db,
    pdfs,
    recordings,
    images,
    folder: phoneFolder,
  );
  late final backupFolder = BackupFolder(phoneFolder);
  late final files = NotebookFileRepository(
    db,
    pdfs,
    recordings,
    imageStore: images,
    stickerStore: stickers,
    fontStore: fonts,
    archive: NotebookArchive(
      exportDirectory: _dir('exports'),
      stagingDirectory: _dir('staging'),
      importDirectory: _dir('import'),
    ),
    backupStaging: StagingFolder(directory: _dir('backup-staging')),
    clock: () => now.toUtc(),
  );
  late final backups = PhoneBackupRepository(
    db,
    files: files,
    copies: copies,
    folder: backupFolder,
    staging: StagingFolder(directory: _dir('phone-backup')),
    clock: () => now,
  );

  /// The `LockIn Z` folder.
  Directory get folder => Directory(p.join(documents.path, PhoneFolder.name));

  /// The names of the backups in it.
  List<String> get backupNames {
    final backups = Directory(p.join(folder.path, BackupPlace.folder));
    if (!backups.existsSync()) return [];
    return [for (final file in backups.listSync()) p.basename(file.path)]
      ..sort();
  }

  /// Where the backup called [name] is.
  String pathOf(String name) => p.join(folder.path, BackupPlace.folder, name);

  /// Backs up as the app does by itself, or as the user asks if [always].
  Future<bool> backUp({bool always = false}) async =>
      backups.backUp(settings: await settings.userSettings(), always: always);

  /// Adds the notebook of [goodNotebook]: a page with ink, a picture and
  /// text, a page of a PDF, a recording, a summary, a flashcard and a quiz.
  Future<void> addEverything() async {
    final data = NotebookData.fromJson(jsonBytes(goodNotebook()), hostileId(1));
    await data.insert(db, withAudio: {hostileId(4)});
    await _write(await pdfs.pathOf(hostileId(2)), minimalPdf());
    await _write(
      await images.pathOf(hostileId(3), ImageFormat.png),
      fakeImage(40, 30),
    );
    await _write(await recordings.pathOf(hostileId(4)), [1, 2, 3, 4]);
  }

  static Future<void> _write(String path, List<int> bytes) async {
    await File(path).parent.create(recursive: true);
    await File(path).writeAsBytes(bytes);
  }

  Future<Notebook> addNotebook(String title) => notebooks.createNotebook(title);

  var _strokes = 0;

  /// Draws a line on the first page of notebook [id].
  Future<void> draw(String id) async {
    final page = (await pages.getPages(id)).first;
    await pages.applyChange(
      PageChange(
        addedStrokes: [
          Stroke(
            id: hostileId(100000 + _strokes++),
            pageId: page.id,
            tool: StrokeTool.pen,
            color: 0xFF000000,
            width: 2,
            points: const [
              StrokePoint(x: 1, y: 2, pressure: 0.5),
              StrokePoint(x: 3, y: 4, pressure: 0.5, time: 8),
            ],
            startedAt: now.toUtc(),
          ),
        ],
      ),
    );
  }

  /// How many lines are on the first page of notebook [id].
  Future<int> linesIn(String id) async =>
      (await pages.getStrokes((await pages.getPages(id)).first.id)).length;

  Future<List<String>> titles() async => [
    for (final row in await db.select(db.notebooks).get()) row.title,
  ];

  /// Notebook [id] with all that's in it, as notebook files hold it.
  Future<Map<String, Object?>> contentOf(String id) async {
    final row = await (db.select(
      db.notebooks,
    )..where((row) => row.id.equals(id))).getSingle();
    final data = await NotebookData.read(
      db,
      row,
      withAudio: await recordings.finishedIds(),
    );
    return CheckedJson.decode(data.toJson()).map;
  }

  /// Puts notebook [id] in Recently deleted.
  Future<void> delete(String id) => db
      .into(db.binnedNotebooks)
      .insert(
        BinnedNotebooksCompanion.insert(
          notebookId: id,
          deletedAt: Value(now).value,
        ),
      );
}
