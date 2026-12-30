import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/database/notebook_data.dart';
import 'package:lockin_z/data/repositories/drive_backup_repository.dart';
import 'package:lockin_z/data/repositories/notebook_repository.dart';
import 'package:lockin_z/data/repositories/sticker_repository.dart';
import 'package:lockin_z/data/services/drive_files.dart';
import 'package:lockin_z/data/services/font_store.dart';
import 'package:lockin_z/data/services/image_store.dart';
import 'package:lockin_z/data/services/staging_folder.dart';
import 'package:lockin_z/domain/models/drive_backup.dart';
import 'package:lockin_z/domain/models/notebook_file.dart';
import 'package:lockin_z/domain/models/notebook_page.dart';
import 'package:lockin_z/domain/models/page_image.dart';
import 'package:lockin_z/domain/models/sticker.dart';
import 'package:lockin_z/domain/models/stroke.dart';
import 'package:path/path.dart' as p;

import '../../helpers/drive.dart';
import '../../helpers/fonts.dart';
import '../../helpers/images.dart';
import '../../helpers/pdf.dart';
import '../../helpers/recording.dart';

/// IDs as the app makes them: UUIDs.
String _id(int n) => '01936f1e-0000-7000-8000-${'$n'.padLeft(12, '0')}';

const _settings = {
  'tools': {'tool': 'pencil'},
};

Matcher _throwsProblem(DriveBackupProblem problem) => throwsA(
  isA<DriveBackupException>().having((e) => e.problem, 'problem', problem),
);

/// Another phone, with its own notebooks, on the same Google account.
class _Phone {
  _Phone(FakeDrive drive, {DateTime Function()? clock})
    : account = FakeGoogleAccount(drive: drive) {
    backups = DriveBackupRepository(
      db,
      pdfStore,
      recordingStore,
      account: account,
      imageStore: imageStore,
      stickerStore: stickerStore,
      fontStore: MemoryFontStore(),
      staging: staging,
      // What's downloaded is only noted.
      isPicture: (_, _) => true,
      clock: clock,
    );
  }

  final db = AppDatabase(NativeDatabase.memory());
  final pdfStore = MemoryPdfStore();
  final recordingStore = MemoryRecordingStore();
  final imageStore = MemoryImageStore();
  final stickerStore = MemoryImageStore();
  final staging = MemoryStagingFolder();
  final FakeGoogleAccount account;
  late final DriveBackupRepository backups;

  Future<List<String>> titles() async => [
    for (final row in await db.select(db.notebooks).get()) row.title,
  ];
}

/// A staging folder that keeps files, in [path].
class _TempStaging implements StagingFolder {
  _TempStaging(this.path);

  final String path;

  @override
  Future<String> create() async {
    await Directory(path).create(recursive: true);
    return path;
  }

  @override
  Future<void> delete() async {
    if (Directory(path).existsSync()) {
      await Directory(path).delete(recursive: true);
    }
  }
}

void main() {
  late AppDatabase db;
  late MemoryPdfStore pdfStore;
  late MemoryRecordingStore recordingStore;
  late MemoryImageStore imageStore;
  late MemoryImageStore stickerStore;
  late FakeDrive drive;
  late FakeGoogleAccount account;
  late DateTime now;
  late DriveBackupRepository backups;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    pdfStore = MemoryPdfStore();
    recordingStore = MemoryRecordingStore();
    imageStore = MemoryImageStore();
    stickerStore = MemoryImageStore();
    drive = FakeDrive();
    account = FakeGoogleAccount(drive: drive);
    now = DateTime.utc(2026, 12, 16, 9, 30);
    backups = DriveBackupRepository(
      db,
      pdfStore,
      recordingStore,
      account: account,
      imageStore: imageStore,
      stickerStore: stickerStore,
      fontStore: MemoryFontStore(),
      staging: MemoryStagingFolder(),
      clock: () => now,
    );
  });

  tearDown(() => db.close());

  /// Notebook 1, "Biology": page 3 shows PDF 2, "Lecture 3.pdf", and
  /// recording 4 started on 1 December at 08:05:30.
  Future<void> addBiology() async {
    final created = DateTime.utc(2026, 12, 1, 8);
    await db.batch((batch) {
      batch
        ..insert(
          db.notebooks,
          NotebookRow(
            id: _id(1),
            title: 'Biology',
            createdAt: created,
            updatedAt: created,
          ),
        )
        ..insert(
          db.pdfFiles,
          PdfFileRow(
            id: _id(2),
            notebookId: _id(1),
            name: 'Lecture 3.pdf',
            pageCount: 1,
            createdAt: created,
            updatedAt: created,
          ),
        )
        ..insert(
          db.pages,
          PageRow(
            id: _id(3),
            notebookId: _id(1),
            position: 0,
            paper: PaperStyle.blank,
            width: 612,
            height: 792,
            pdfFileId: _id(2),
            pdfPageIndex: 0,
            createdAt: created,
            updatedAt: created,
          ),
        )
        ..insert(
          db.recordings,
          RecordingRow(
            id: _id(4),
            notebookId: _id(1),
            startedAt: DateTime(2026, 12, 1, 8, 5, 30),
            durationMs: 60000,
            createdAt: created,
            updatedAt: created,
          ),
        );
    });
    pdfStore.files[_id(2)] = '/Download/Lecture 3.pdf';
    recordingStore.files.add('/recordings/${_id(4)}.m4a');
  }

  /// Puts image 8, of file 7, "Capture.png", on page 3 of Biology, in
  /// [store].
  Future<void> addImage(AppDatabase db, MemoryImageStore store) async {
    final added = DateTime.utc(2026, 12, 2);
    await db.batch((batch) {
      batch
        ..insert(
          db.imageFiles,
          ImageFileRow(
            id: _id(7),
            notebookId: _id(1),
            name: 'Capture.png',
            format: ImageFormat.png,
            createdAt: added,
            updatedAt: added,
          ),
        )
        ..insert(
          db.pageImages,
          PageImageRow(
            id: _id(8),
            pageId: _id(3),
            imageFileId: _id(7),
            x: 10,
            y: 20,
            width: 100,
            height: 50,
            cropLeft: 0,
            cropTop: 0,
            cropRight: 1,
            cropBottom: 1,
            rotation: 0,
            addedAt: added,
            createdAt: added,
            updatedAt: added,
          ),
        );
    });
    store.files[ImageStore.fileName(_id(7), ImageFormat.png)] = Uint8List(0);
  }

  /// Saves a sticker in [db], with a picture called [picture] if it's
  /// given, kept in [store].
  Future<Sticker> addSticker(
    AppDatabase db,
    MemoryImageStore store, {
    String? picture,
  }) => StickerRepository(db, store).addSticker(
    width: 100,
    height: 50,
    ink: const [
      StickerInk(
        tool: StrokeTool.pen,
        color: 0xFF000000,
        width: 2,
        points: [StrokePoint(x: 1, y: 2, pressure: 0.5)],
      ),
    ],
    images: [
      if (picture != null)
        (
          bytes: Uint8List.fromList([1, 2, 3]),
          name: picture,
          format: ImageFormat.png,
          x: 0,
          y: 0,
          width: 100,
          height: 50,
          crop: ImageCrop.whole,
          rotation: 0,
        ),
    ],
  );

  /// The IDs of the stickers in the backup.
  List<Object?> backedUpStickers() => [
    for (final sticker in drive.appJson('stickers.json')['stickers']! as List)
      (sticker as Map)['id'],
  ];

  /// Edits notebook [id] at [now], renaming it if [title] is given.
  Future<void> edit(String id, {String? title}) =>
      (db.update(db.notebooks)..where((row) => row.id.equals(id))).write(
        NotebooksCompanion(
          title: title == null ? const Value.absent() : Value(title),
          updatedAt: Value(now),
        ),
      );

  List<Object?> notebookIds(Map<String, Object?> manifest) => [
    for (final notebook in manifest['notebooks']! as List)
      (notebook as Map)['id'],
  ];

  test('backs up nothing until an account is connected', () async {
    await addBiology();

    expect(await backups.account(), isNull);
    expect(await backups.hasChanges(settings: _settings), isFalse);
    await expectLater(
      backups.backUp(settings: _settings),
      _throwsProblem(DriveBackupProblem.notConnected),
    );
    await expectLater(
      backups.contents(),
      _throwsProblem(DriveBackupProblem.notConnected),
    );
    expect(drive.files, isEmpty);
  });

  test('puts files where the user sees them, and the rest hidden', () async {
    await addBiology();
    await backups.connect();
    expect(await backups.hasChanges(settings: _settings), isTrue);

    await backups.backUp(settings: _settings);

    final folder = drive.idOf('LockIn Z');
    expect(drive.files[folder]!.parent, isNull);
    final biology = drive.idOf('Biology', parent: folder);
    final pdf = drive.files[drive.idOf('Lecture 3.pdf')]!;
    expect((pdf.parent, pdf.source), (biology, '/pdfs/${_id(2)}.pdf'));
    final recordings = drive.idOf('Recordings', parent: biology);
    final recording = drive.files[drive.idOf('2026-12-01 08-05-30.m4a')]!;
    expect(recording.parent, recordings);

    final manifest = drive.appJson('backup.json');
    expect(manifest['type'], 'lockinz-drive');
    expect(manifest['folderId'], folder);
    final entry = (manifest['notebooks']! as List).single as Map;
    expect((entry['id'], entry['folderId']), (_id(1), biology));
    final data = NotebookData.fromJson(
      drive.files[entry['dataFileId']]!.bytes!,
      _id(1),
    );
    expect(data.pages.single.row.pdfFileId, _id(2));
    expect(data.recordings.single.id, _id(4));
    expect(drive.appJson('settings.json'), _settings);
    expect(await backups.lastBackup(), now);
    expect(await backups.hasChanges(settings: _settings), isFalse);
    expect(drive.closed, 1);
  });

  test("puts a notebook's recordings in one folder", () async {
    await addBiology();
    await db
        .into(db.recordings)
        .insert(
          RecordingRow(
            id: _id(5),
            notebookId: _id(1),
            startedAt: DateTime(2026, 12, 1, 9),
            durationMs: 30000,
            createdAt: DateTime.utc(2026, 12, 1, 9),
            updatedAt: DateTime.utc(2026, 12, 1, 9),
          ),
        );
    recordingStore.files.add('/recordings/${_id(5)}.m4a');
    await backups.connect();

    await backups.backUp(settings: _settings);

    final recordings = drive.idOf('Recordings');
    expect(
      drive.files[drive.idOf('2026-12-01 08-05-30.m4a')]!.parent,
      recordings,
    );
    expect(
      drive.files[drive.idOf('2026-12-01 09-00-00.m4a')]!.parent,
      recordings,
    );
  });

  test('puts images in a folder of their own, once', () async {
    await addBiology();
    await addImage(db, imageStore);
    // Kept only so undo can bring it back: not backed up.
    await db
        .into(db.imageFiles)
        .insert(
          ImageFileRow(
            id: _id(9),
            notebookId: _id(1),
            name: 'Old.jpg',
            format: ImageFormat.jpeg,
            createdAt: now,
            updatedAt: now,
          ),
        );
    imageStore.files[ImageStore.fileName(_id(9), ImageFormat.jpeg)] = Uint8List(
      0,
    );
    await backups.connect();

    await backups.backUp(settings: _settings);

    final images = drive.idOf('Images', parent: drive.idOf('Biology'));
    final image = drive.files[drive.idOf('Capture.png')]!;
    expect((image.parent, image.source), (images, '/images/${_id(7)}.png'));
    expect(drive.uploads, isNot(contains('Old.jpg')));
    Map<Object?, Object?> entry() =>
        (drive.appJson('backup.json')['notebooks']! as List).single as Map;
    expect(entry()['imagesFolderId'], images);
    expect(entry()['images'], [
      {'id': _id(7), 'fileId': drive.idOf('Capture.png')},
    ]);
    final data = NotebookData.fromJson(
      drive.files[entry()['dataFileId']]!.bytes!,
      _id(1),
    );
    expect([for (final file in data.imageFiles) file.id], [_id(7)]);
    expect(data.pages.single.images.single.id, _id(8));

    drive.uploads.clear();
    await backups.backUp(settings: _settings);
    expect(drive.uploads, isEmpty);

    // Deleted in Drive: uploaded again.
    await drive.trash(drive.idOf('Capture.png'));
    await backups.backUp(settings: _settings);
    expect(drive.uploads, ['Capture.png']);
    expect(drive.files[drive.idOf('Capture.png')]!.parent, images);

    // Deleted from its page: out of the backup.
    now = now.add(const Duration(hours: 1));
    await db.delete(db.pageImages).go();
    await edit(_id(1));
    drive.uploads.clear();
    await backups.backUp(settings: _settings);
    expect(drive.uploads, isEmpty);
    expect(
      drive.files.values.where(
        (file) => file.name == 'Capture.png' && !file.trashed,
      ),
      isEmpty,
    );
    expect(entry()['images'], isEmpty);
  });

  test(
    "backs up stickers, keeping other phones' and not those deleted",
    () async {
      final star = await addSticker(db, stickerStore, picture: 'Star.png');
      final line = await addSticker(db, stickerStore);
      await backups.connect();
      expect(await backups.hasChanges(settings: _settings), isTrue);

      await backups.backUp(settings: _settings);

      expect(backedUpStickers(), [star.id, line.id]);
      final folder = drive.idOf('Stickers', parent: drive.idOf('LockIn Z'));
      final picture = drive.files[drive.idOf('Star.png')]!;
      final fileId = star.images.single.fileId;
      expect((picture.parent, picture.source), (folder, '/images/$fileId.png'));
      final manifest = drive.appJson('backup.json');
      expect(manifest['stickersFileId'], drive.idOf('stickers.json'));
      expect(manifest['stickersFolderId'], folder);
      expect(manifest['stickerImages'], [
        {'id': fileId, 'fileId': drive.idOf('Star.png')},
      ]);
      expect(await backups.hasChanges(settings: _settings), isFalse);

      // Nothing new: nothing sent.
      final stickersFile = drive.files[drive.idOf('stickers.json')]!;
      final before = stickersFile.bytes;
      drive.uploads.clear();
      await backups.backUp(settings: _settings);
      expect(drive.uploads, isEmpty);
      expect(stickersFile.bytes, same(before));

      // Another phone's stay.
      final phone = _Phone(drive, clock: () => now);
      addTearDown(phone.db.close);
      await phone.backups.connect();
      final other = await addSticker(phone.db, phone.stickerStore);
      await phone.backups.backUp(settings: _settings);
      expect(backedUpStickers(), [star.id, line.id, other.id]);

      // Deleted here: out of the backup, with its picture.
      await StickerRepository(db, stickerStore).deleteSticker(star.id);
      expect(await backups.hasChanges(settings: _settings), isTrue);
      await backups.backUp(settings: _settings);
      expect(backedUpStickers(), [line.id, other.id]);
      expect(picture.trashed, isTrue);
      expect(drive.appJson('backup.json')['stickerImages'], isEmpty);
    },
  );

  test('backs up over a backup made before images were added', () async {
    await addBiology();
    await backups.connect();
    await backups.backUp(settings: _settings);
    final manifest = drive.appJson('backup.json');
    await drive.writeAppFile(
      'backup.json',
      utf8.encode(
        jsonEncode({
          ...manifest,
          'version': 1,
          'minReaderVersion': 1,
          'notebooks': [
            for (final notebook in manifest['notebooks']! as List)
              {...notebook as Map<String, Object?>}
                ..remove('imagesFolderId')
                ..remove('images'),
          ],
        }),
      ),
      id: drive.idOf('backup.json'),
    );
    expect((await backups.contents()).notebooks.single.title, 'Biology');
    await addImage(db, imageStore);
    now = now.add(const Duration(hours: 1));
    await edit(_id(1));

    await backups.backUp(settings: _settings);

    expect(
      drive.appJson('backup.json')['version'],
      DriveBackupRepository.version,
    );
    expect(
      drive.files[drive.idOf('Capture.png')]!.parent,
      drive.idOf('Images'),
    );
  });

  test('uploads only what changed', () async {
    await addBiology();
    await backups.connect();
    await backups.backUp(settings: _settings);
    final folder = drive.idOf('Biology');
    final dataFile = drive.idOf('notebook-${_id(1)}.json');
    final before = drive.files[dataFile]!.bytes;
    drive.uploads.clear();

    await backups.backUp(settings: _settings);
    expect(drive.uploads, isEmpty);
    expect(drive.files[dataFile]!.bytes, same(before));

    now = now.add(const Duration(hours: 1));
    await edit(_id(1), title: 'Cells');
    expect(await backups.hasChanges(settings: _settings), isTrue);
    await backups.backUp(settings: _settings);

    expect(drive.uploads, isEmpty);
    expect(drive.idOf('notebook-${_id(1)}.json'), dataFile);
    expect(drive.files[dataFile]!.bytes, isNot(same(before)));
    expect(drive.files[folder]!.name, 'Cells');
    expect(await backups.hasChanges(settings: _settings), isFalse);
    expect(
      await backups.hasChanges(settings: {'tools': <String, Object?>{}}),
      isTrue,
    );
  });

  test("keeps no second copy of the settings' photos", () async {
    await addBiology();
    await backups.connect();
    final settings = {
      ..._settings,
      'cover_pictures': {'a': 'x' * 100000},
    };
    await backups.backUp(settings: settings);
    expect(drive.appJson('settings.json'), settings);
    expect(await backups.hasChanges(settings: settings), isFalse);
    final size = [
      for (final row in await db.select(db.settings).get()) row.value.length,
    ].fold(0, (sum, length) => sum + length);
    expect(size, lessThan(5000));
    settings['cover_pictures'] = {'a': '${'x' * 99999}y'};
    expect(await backups.hasChanges(settings: settings), isTrue);
  });

  test(
    'keeps a readable PDF of each notebook, made again when it changes',
    () async {
      final made = <String>[];
      var fail = false;
      final withNotes = DriveBackupRepository(
        db,
        pdfStore,
        recordingStore,
        account: account,
        imageStore: imageStore,
        stickerStore: stickerStore,
        fontStore: MemoryFontStore(),
        notesPdf: (id, title) async {
          if (fail) throw const FileSystemException('No room');
          made.add(title);
          return '/exports/$title.pdf';
        },
        staging: MemoryStagingFolder(),
        clock: () => now,
      );
      await addBiology();
      await withNotes.connect();
      await withNotes.backUp(settings: _settings);
      final first = drive.idOf('Biology notes.pdf');
      expect(drive.files[first]!.parent, drive.idOf('Biology'));
      expect(drive.files[first]!.source, '/exports/Biology.pdf');

      await withNotes.backUp(settings: _settings);
      expect(made, ['Biology']);

      now = now.add(const Duration(hours: 1));
      await edit(_id(1), title: 'Cells');
      await withNotes.backUp(settings: _settings);
      expect(made, ['Biology', 'Cells']);
      expect(drive.files[first]!.trashed, isTrue);
      expect(drive.idOf('Cells notes.pdf'), isNot(first));

      // One that can't be made leaves the rest of the backup, and the old one.
      fail = true;
      now = now.add(const Duration(hours: 1));
      await edit(_id(1), title: 'Genetics');
      final errors = <FlutterErrorDetails>[];
      final report = FlutterError.onError;
      FlutterError.onError = errors.add;
      addTearDown(() => FlutterError.onError = report);
      await withNotes.backUp(settings: _settings);
      expect(errors, hasLength(1));
      expect(drive.files[drive.idOf('Cells notes.pdf')]!.trashed, isFalse);
      expect(drive.files[drive.idOf('Genetics')]!.isFolder, isTrue);
    },
  );

  test('uploads again what was deleted in Drive', () async {
    await addBiology();
    await backups.connect();
    await backups.backUp(settings: _settings);
    final biology = drive.idOf('Biology');
    await drive.trash(drive.idOf('Lecture 3.pdf'));
    drive.uploads.clear();

    await backups.backUp(settings: _settings);

    expect(drive.uploads, ['Lecture 3.pdf']);
    expect(drive.files[drive.idOf('Lecture 3.pdf')]!.parent, biology);
  });

  test('takes out notebooks deleted here, but not other phones\'', () async {
    // Another phone's backup, of notebook 9.
    final folder = await drive.createFolder('LockIn Z');
    final physics = await drive.createFolder('Physics', parent: folder);
    final physicsData = await drive.writeAppFile(
      'notebook-${_id(9)}.json',
      utf8.encode('{}'),
    );
    await drive.writeAppFile(
      'backup.json',
      utf8.encode(
        jsonEncode({
          'type': 'lockinz-drive',
          'version': 1,
          'minReaderVersion': 1,
          'updatedAt': '2026-12-10T10:00:00.000Z',
          'folderId': folder,
          'settingsFileId': null,
          'notebooks': [
            {
              'id': _id(9),
              'title': 'Physics',
              'updatedAt': '2026-12-10T10:00:00.000Z',
              'dataFileId': physicsData,
              'folderId': physics,
              'recordingsFolderId': null,
              'pdfs': <Object>[],
              'recordings': <Object>[],
            },
          ],
        }),
      ),
    );
    await addBiology();
    await backups.connect();
    await backups.backUp(settings: _settings);
    expect(notebookIds(drive.appJson('backup.json')), [_id(9), _id(1)]);
    final biology = drive.idOf('Biology', parent: folder);

    await (db.delete(db.notebooks)..where((row) => row.id.equals(_id(1)))).go();
    expect(await backups.hasChanges(settings: _settings), isTrue);
    await backups.backUp(settings: _settings);

    expect(notebookIds(drive.appJson('backup.json')), [_id(9)]);
    expect(drive.files[biology]!.trashed, isTrue);
    expect(await drive.findAppFile('notebook-${_id(1)}.json'), isNull);
    expect(drive.files[physicsData], isNotNull);
    expect(drive.files[physics]!.trashed, isFalse);
  });

  test('leaves a notebook changed on another phone since', () async {
    await addBiology();
    await backups.connect();
    await backups.backUp(settings: _settings);
    // The other phone's copy is newer.
    final manifestFile = drive.files[drive.idOf('backup.json')]!;
    final manifest = manifestFile.json! as Map<String, Object?>;
    final entry = (manifest['notebooks']! as List).single as Map;
    entry['updatedAt'] = '2026-12-20T00:00:00.000Z';
    manifestFile.bytes = utf8.encode(jsonEncode(manifest));
    final dataFile = drive.files[drive.idOf('notebook-${_id(1)}.json')]!;
    final before = dataFile.bytes;
    now = now.add(const Duration(hours: 1));
    await edit(_id(1));

    await backups.backUp(settings: _settings);

    expect(dataFile.bytes, same(before));
    final kept = (drive.appJson('backup.json')['notebooks']! as List).single;
    expect((kept as Map)['updatedAt'], '2026-12-20T00:00:00.000Z');
    expect(await backups.hasChanges(settings: _settings), isFalse);
  });

  test('refuses a backup made by a newer app', () async {
    await drive.writeAppFile(
      'backup.json',
      utf8.encode(
        jsonEncode({
          'type': 'lockinz-drive',
          'version': 99,
          'minReaderVersion': 99,
        }),
      ),
    );
    await backups.connect();

    await expectLater(
      backups.backUp(settings: _settings),
      _throwsProblem(DriveBackupProblem.tooNew),
    );
  });

  test('tries once more when its permission ran out', () async {
    await backups.connect();
    drive.error = const DriveAccessExpired();

    await backups.backUp(settings: _settings);

    expect(account.opened, 2);
    expect(await backups.lastBackup(), now);
  });

  test(
    'starts afresh for another account, and stops on disconnecting',
    () async {
      await addBiology();
      await backups.connect();
      await backups.setMode(DriveBackupMode.automatic);
      await backups.backUp(settings: _settings);

      account.picks = const DriveAccount(email: 'other@example.com');
      expect((await backups.connect())?.email, 'other@example.com');
      expect(await backups.lastBackup(), isNull);
      expect(await backups.hasChanges(settings: _settings), isTrue);

      await backups.disconnect();
      expect(await backups.account(), isNull);
      expect(await backups.mode(), DriveBackupMode.off);
      expect(await backups.hasChanges(settings: _settings), isFalse);
    },
  );

  test('still shows the account when Google can\'t be reached', () async {
    await backups.connect();
    account.signedIn = null;

    final shown = await backups.account();
    expect((shown?.email, shown?.name), ('student@example.com', null));
    await expectLater(
      backups.backUp(settings: _settings),
      _throwsProblem(DriveBackupProblem.notConnected),
    );
  });

  test('remembers when to back up', () async {
    expect(await backups.mode(), DriveBackupMode.off);

    await backups.setMode(DriveBackupMode.ask);

    final reopened = DriveBackupRepository(
      db,
      pdfStore,
      recordingStore,
      account: account,
    );
    expect(await reopened.mode(), DriveBackupMode.ask);
  });

  group('restoring', () {
    late _Phone phone;

    setUp(() async {
      await addBiology();
      await backups.connect();
      await backups.backUp(settings: _settings);
      phone = _Phone(drive, clock: () => now);
      await phone.backups.connect();
    });

    tearDown(() => phone.db.close());

    test('lists what the backup holds', () async {
      final contents = await phone.backups.contents();

      expect(contents.hasSettings, isTrue);
      final biology = contents.notebooks.single;
      expect((biology.id, biology.title), (_id(1), 'Biology'));
      expect(biology.updatedAt, DateTime.utc(2026, 12, 1, 8));
      expect(biology.existing, isNull);
      // The first phone has it.
      final here = (await backups.contents()).notebooks.single.existing;
      expect(here?.title, 'Biology');
    });

    test('brings notebooks and settings onto a new phone', () async {
      final progress = <int>[];
      final restored = await phone.backups.restore(
        {_id(1)},
        existing: ExistingNotebooks.replace,
        withSettings: true,
        onProgress: progress.add,
      );

      expect(restored.notebooks.single.title, 'Biology');
      expect(restored.settings, _settings);
      expect(progress, [1]);
      final db2 = phone.db;
      expect((await db2.select(db2.pages).getSingle()).pdfFileId, _id(2));
      expect((await db2.select(db2.recordings).getSingle()).id, _id(4));
      expect(phone.pdfStore.files[_id(2)], '/downloads/${_id(2)}.pdf');
      expect(phone.recordingStore.files, {'/recordings/${_id(4)}.m4a'});
      expect(drive.downloads, {
        '/downloads/${_id(2)}.pdf': drive.idOf('Lecture 3.pdf'),
        '/downloads/${_id(4)}.m4a': drive.idOf('2026-12-01 08-05-30.m4a'),
      });
      expect(phone.staging.deleted, 1);

      // It's all in the backup already.
      expect(await phone.backups.hasChanges(settings: _settings), isFalse);
      final dataFile = drive.files[drive.idOf('notebook-${_id(1)}.json')]!;
      final data = dataFile.bytes;
      drive.uploads.clear();
      await phone.backups.backUp(settings: _settings);
      expect(drive.uploads, isEmpty);
      expect(dataFile.bytes, same(data));
    });

    test('brings images back', () async {
      await addImage(db, imageStore);
      now = now.add(const Duration(hours: 1));
      await edit(_id(1));
      await backups.backUp(settings: _settings);

      await phone.backups.restore({
        _id(1),
      }, existing: ExistingNotebooks.replace);

      final db2 = phone.db;
      final image = await db2.select(db2.pageImages).getSingle();
      expect(
        (image.id, image.pageId, image.imageFileId),
        (_id(8), _id(3), _id(7)),
      );
      expect(phone.imageStore.moved, {
        '${_id(7)}.png': '/downloads/${_id(7)}.png',
      });
      expect(
        drive.downloads['/downloads/${_id(7)}.png'],
        drive.idOf('Capture.png'),
      );

      final kept = await phone.backups.restore({
        _id(1),
      }, existing: ExistingNotebooks.keepBoth);

      // The copy's image has an ID of its own.
      final copied =
          await (db2.select(db2.imageFiles)..where(
                (row) => row.notebookId.equals(kept.notebooks.single.id),
              ))
              .getSingle();
      expect(copied.id, isNot(_id(7)));
      expect(phone.imageStore.moved['${copied.id}.png'], isNotNull);
      final copiedImage = await (db2.select(
        db2.pageImages,
      )..where((row) => row.imageFileId.equals(copied.id))).getSingle();
      expect(copiedImage.id, isNot(_id(8)));
    });

    test("keeps no picture that isn't one", () async {
      await addImage(db, imageStore);
      await addSticker(db, stickerStore, picture: 'Star.png');
      now = now.add(const Duration(hours: 1));
      await edit(_id(1));
      await backups.backUp(settings: _settings);
      final careful = DriveBackupRepository(
        phone.db,
        phone.pdfStore,
        phone.recordingStore,
        account: phone.account,
        imageStore: phone.imageStore,
        stickerStore: phone.stickerStore,
        fontStore: MemoryFontStore(),
        staging: phone.staging,
        isPicture: (_, _) => false,
      );

      final restored = await careful.restore({
        _id(1),
      }, existing: ExistingNotebooks.replace);

      expect(restored.notebooks, hasLength(1));
      expect(phone.imageStore.moved, isEmpty);
      expect(phone.stickerStore.moved, isEmpty);
    });

    test("adds the backup's stickers that aren't here", () async {
      final star = await addSticker(db, stickerStore, picture: 'Star.png');
      final line = await addSticker(db, stickerStore);
      await backups.backUp(settings: _settings);
      final fileId = star.images.single.fileId;

      final restored = await phone.backups.restore({
        _id(1),
      }, existing: ExistingNotebooks.replace);
      final again = await phone.backups.restore({
        _id(1),
      }, existing: ExistingNotebooks.replace);

      expect((restored.stickers, again.stickers), (2, 0));
      final stickers = StickerRepository(phone.db, phone.stickerStore);
      expect(
        [for (final sticker in await stickers.stickers()) sticker.id],
        [line.id, star.id],
      );
      expect(phone.stickerStore.moved, {
        '$fileId.png': '/downloads/sticker-$fileId.png',
      });
      expect(
        drive.downloads['/downloads/sticker-$fileId.png'],
        drive.idOf('Star.png'),
      );
      expect(await phone.backups.hasChanges(settings: _settings), isFalse);

      // Deleted on the new phone: out of the backup too.
      await stickers.deleteSticker(line.id);
      await phone.backups.backUp(settings: _settings);
      expect(backedUpStickers(), [star.id]);
    });

    test("brings the user's own fonts, and keeps them in Drive", () async {
      final temp = await Directory.systemTemp.createTemp('drive_fonts');
      addTearDown(() => temp.delete(recursive: true));
      FontStore storeIn(String name) =>
          FontStore(directory: () async => Directory(p.join(temp.path, name)));
      final fonts = storeIn('here');
      await fonts.write('file:My Hand', appFont());
      await fonts.write('google:Caveat', appFont());
      final here = DriveBackupRepository(
        db,
        pdfStore,
        recordingStore,
        account: account,
        imageStore: imageStore,
        stickerStore: stickerStore,
        fontStore: fonts,
        staging: MemoryStagingFolder(),
        clock: () => now,
      );
      await here.backUp(settings: _settings);
      await here.backUp(settings: _settings);
      expect(drive.uploads.where((name) => name.endsWith('.ttf')), [
        'My Hand.ttf',
      ]);
      final folder = drive.idOf('Fonts', parent: drive.idOf('LockIn Z'));
      expect(drive.files[drive.idOf('My Hand.ttf')]!.parent, folder);

      // Deleted here, it stays in the backup.
      await fonts.delete('file:My Hand');
      await here.backUp(settings: _settings);
      expect(
        (drive.appJson('backup.json')['fonts']! as List).single,
        containsPair('key', 'file:My Hand'),
      );
      // Where Drive's copy was uploaded from, standing in for Drive.
      await fonts.write('file:My Hand', appFont());

      final newPhone = storeIn('new');
      final there = DriveBackupRepository(
        phone.db,
        phone.pdfStore,
        phone.recordingStore,
        account: phone.account,
        imageStore: phone.imageStore,
        stickerStore: phone.stickerStore,
        fontStore: newPhone,
        staging: _TempStaging(p.join(temp.path, 'staging')),
      );
      await there.restore({}, existing: ExistingNotebooks.replace);
      expect(await newPhone.keys(), ['file:My Hand']);
      expect(await newPhone.read('file:My Hand'), appFont());
    });

    test('replaces notebooks here, or keeps both', () async {
      await phone.backups.restore({
        _id(1),
      }, existing: ExistingNotebooks.replace);
      // Changed on the first phone since.
      now = now.add(const Duration(hours: 1));
      await edit(_id(1), title: 'Cells');
      await backups.backUp(settings: _settings);
      drive.downloads.clear();

      final contents = await phone.backups.contents();
      expect(contents.notebooks.single.existing?.title, 'Biology');
      await phone.backups.restore({
        _id(1),
      }, existing: ExistingNotebooks.replace);
      expect(await phone.titles(), ['Cells']);
      // Its files were here already.
      expect(drive.downloads, isEmpty);
      expect(await phone.backups.hasChanges(settings: _settings), isFalse);

      final kept = await phone.backups.restore({
        _id(1),
      }, existing: ExistingNotebooks.keepBoth);

      final copy = kept.notebooks.single;
      expect(copy.title, 'Cells (2)');
      expect(copy.id, isNot(_id(1)));
      expect(await phone.titles(), unorderedEquals(['Cells', 'Cells (2)']));
      // The copy's files have IDs of their own.
      expect(drive.downloads, hasLength(2));
      expect(phone.pdfStore.files, hasLength(2));
      expect(await phone.backups.hasChanges(settings: _settings), isTrue);
    });

    test('brings back a notebook in Recently deleted here', () async {
      await phone.backups.restore({
        _id(1),
      }, existing: ExistingNotebooks.replace);
      await NotebookRepository(phone.db).moveToBin(_id(1));

      final [listed] = (await phone.backups.contents()).notebooks;
      expect((listed.existing?.title, listed.isDeletedHere), ('Biology', true));
      final back = await phone.backups.restore({
        _id(1),
      }, existing: ExistingNotebooks.keepBoth);

      final notebook = back.notebooks.single;
      expect((notebook.id, notebook.title), (_id(1), 'Biology'));
      expect(await phone.db.select(phone.db.binnedNotebooks).get(), isEmpty);
    });

    test('restores what it can of notebooks whose files are gone', () async {
      drive.files.remove(drive.idOf('2026-12-01 08-05-30.m4a'));
      drive.files.remove(drive.idOf('Lecture 3.pdf'));

      await phone.backups.restore({
        _id(1),
      }, existing: ExistingNotebooks.replace);

      final db2 = phone.db;
      // Its page still shows where the PDF was; the recording is of no use.
      expect(await db2.select(db2.pdfFiles).get(), hasLength(1));
      expect(phone.pdfStore.files, isEmpty);
      expect(await db2.select(db2.recordings).get(), isEmpty);
    });

    test('goes on where it stopped when its permission ran out', () async {
      final created = DateTime.utc(2026, 12, 2);
      await db
          .into(db.notebooks)
          .insert(
            NotebookRow(
              id: _id(9),
              title: 'Physics',
              createdAt: created,
              updatedAt: created,
            ),
          );
      await backups.backUp(settings: _settings);
      final both = {_id(1), _id(9)};
      await phone.backups.restore(both, existing: ExistingNotebooks.replace);
      final opened = phone.account.opened;
      drive.failOnce('notebook-${_id(9)}.json', const DriveAccessExpired());

      final kept = await phone.backups.restore(
        both,
        existing: ExistingNotebooks.keepBoth,
      );

      expect(
        [for (final notebook in kept.notebooks) notebook.title],
        ['Biology (2)', 'Physics (2)'],
      );
      expect(await phone.titles(), hasLength(4));
      expect(phone.account.opened, opened + 2);
    });

    test('says when the backup is damaged or too new', () async {
      drive.files[drive.idOf('notebook-${_id(1)}.json')]!.bytes = utf8.encode(
        '{"id": "${_id(1)}", "pages": 3}',
      );
      await expectLater(
        phone.backups.restore({_id(1)}, existing: ExistingNotebooks.replace),
        _throwsProblem(DriveBackupProblem.damaged),
      );
      expect(await phone.titles(), isEmpty);

      drive.files[drive.idOf('backup.json')]!.bytes = utf8.encode(
        jsonEncode({
          'type': 'lockinz-drive',
          'version': 99,
          'minReaderVersion': 99,
        }),
      );
      await expectLater(
        phone.backups.contents(),
        _throwsProblem(DriveBackupProblem.tooNew),
      );
    });
  });
}
