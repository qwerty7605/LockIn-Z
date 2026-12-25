import 'dart:io';
import 'dart:typed_data';

import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/notebook_repository.dart';
import 'package:lockin_z/data/repositories/phone_folder_repository.dart';
import 'package:lockin_z/data/services/image_store.dart';
import 'package:lockin_z/data/services/pdf_store.dart';
import 'package:lockin_z/data/services/phone_folder.dart';
import 'package:lockin_z/data/services/recording_store.dart';
import 'package:lockin_z/domain/models/page_image.dart';

void main() {
  late Directory temp;
  late AppDatabase db;
  late NotebookRepository notebooks;
  late PdfStore pdfStore;
  late RecordingStore recordingStore;
  late ImageStore imageStore;
  late bool allowed;
  late int freeBytes;
  late PhoneFolderRepository repository;

  Future<Directory> Function() inApp(String name) =>
      () async => Directory('${temp.path}/app/$name');

  PhoneFolderRepository open() => PhoneFolderRepository(
    db,
    pdfStore,
    recordingStore,
    imageStore,
    folder: PhoneFolder(
      documents: () async => allowed ? '${temp.path}/Documents' : null,
      freeBytes: () async => freeBytes,
    ),
  );

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('phone_folder_test');
    db = AppDatabase(NativeDatabase.memory());
    notebooks = NotebookRepository(db);
    pdfStore = PdfStore(directory: inApp('pdfs'));
    recordingStore = RecordingStore(directory: inApp('recordings'));
    imageStore = ImageStore(directory: inApp('images'));
    allowed = true;
    freeBytes = PhoneFolder.spareBytes * 2;
    repository = open();
  });

  tearDown(() async {
    await db.close();
    await temp.delete(recursive: true);
  });

  final now = DateTime(2026, 12, 17, 14);
  Directory root() => Directory('${temp.path}/Documents/LockIn Z');

  Future<String> addNotebook(String title) async =>
      (await notebooks.createNotebook(title)).id;

  Future<void> addPdf(String notebookId, String id, {String? name}) async {
    await db
        .into(db.pdfFiles)
        .insert(
          PdfFileRow(
            id: id,
            notebookId: notebookId,
            name: name ?? '$id.pdf',
            pageCount: 1,
            createdAt: now,
            updatedAt: now,
          ),
        );
    final picked = File('${temp.path}/picked')..writeAsStringSync('PDF $id');
    await pdfStore.copyIn(id, picked.path);
  }

  Future<void> addRecording(
    String notebookId,
    String id, {
    bool isFinished = true,
  }) async {
    await db
        .into(db.recordings)
        .insert(
          RecordingRow(
            id: id,
            notebookId: notebookId,
            startedAt: now,
            durationMs: isFinished ? 1000 : null,
            createdAt: now,
            updatedAt: now,
          ),
        );
    final path = await recordingStore.newCapturePath(id);
    if (isFinished) {
      File(await recordingStore.pathOf(id)).writeAsStringSync('audio $id');
    } else {
      File(path).writeAsStringSync('half');
    }
  }

  Future<void> addImage(
    String notebookId,
    String id, {
    bool isShown = true,
  }) async {
    await imageStore.write(
      id,
      ImageFormat.png,
      Uint8List.fromList(id.codeUnits),
    );
    await db
        .into(db.imageFiles)
        .insert(
          ImageFileRow(
            id: id,
            notebookId: notebookId,
            name: 'Image.png',
            format: ImageFormat.png,
            createdAt: now,
            updatedAt: now,
          ),
        );
    if (!isShown) return;
    final page = await (db.select(
      db.pages,
    )..where((row) => row.notebookId.equals(notebookId))).getSingle();
    await db
        .into(db.pageImages)
        .insert(
          PageImagesCompanion.insert(
            id: 'on page: $id',
            pageId: page.id,
            imageFileId: id,
            x: 0,
            y: 0,
            width: 10,
            height: 10,
            addedAt: now,
            createdAt: now,
            updatedAt: now,
          ),
        );
  }

  /// The files in the folder, by their path in it.
  Map<String, String> copies() => {
    if (root().existsSync())
      for (final file in root().listSync(recursive: true).whereType<File>())
        if (!file.path.endsWith('.nomedia'))
          file.path.substring(root().path.length + 1): file.readAsStringSync(),
  };

  test('copies PDFs, recordings and images, by notebook', () async {
    final biology = await addNotebook('Biology');
    await addPdf(biology, 'a', name: 'Week 1.pdf');
    await addRecording(biology, 'b');
    await addImage(biology, 'c');
    await addPdf(await addNotebook('Essays 1/2'), 'd', name: 'Draft?');
    await addNotebook('Only ink');

    await repository.update();

    expect(copies(), {
      'Biology/Week 1.pdf': 'PDF a',
      'Biology/Recordings/2026-12-17 14-00-00.m4a': 'audio b',
      'Biology/Images/Image.png': 'c',
      'Essays 1-2/Draft-.pdf': 'PDF d',
    });
  });

  test('leaves out unfinished recordings and deleted images', () async {
    final biology = await addNotebook('Biology');
    await addRecording(biology, 'a', isFinished: false);
    await addImage(biology, 'b', isShown: false);

    await repository.update();

    expect(copies(), isEmpty);
  });

  test('keeps apart what has the same name', () async {
    await addPdf(await addNotebook('Biology'), 'a', name: 'Week 1.pdf');
    final other = await addNotebook('BIOLOGY');
    await addPdf(other, 'b', name: 'Week 1.pdf');
    await addPdf(other, 'c', name: 'week 1.pdf');

    await repository.update();

    expect(copies(), {
      'Biology/Week 1.pdf': 'PDF a',
      'BIOLOGY (2)/Week 1.pdf': 'PDF b',
      'BIOLOGY (2)/week 1 (2).pdf': 'PDF c',
    });
  });

  test('deletes the copies of what the app deletes', () async {
    final biology = await addNotebook('Biology');
    await addPdf(biology, 'a');
    await addRecording(biology, 'b');
    await addPdf(await addNotebook('Physics'), 'c');
    await repository.update();

    await db.delete(db.recordings).go();
    await repository.update();
    expect(copies().keys, {'Biology/a.pdf', 'Physics/c.pdf'});
    expect(Directory('${root().path}/Biology/Recordings').existsSync(), false);

    await notebooks.deleteNotebook(biology);
    await addPdf(await addNotebook('Biology'), 'd');
    await repository.update();
    expect(copies().keys, {'Biology/d.pdf', 'Physics/c.pdf'});
  });

  test('moves the copies of renamed notebooks', () async {
    final biology = await addNotebook('Biology');
    await addPdf(biology, 'a');
    await addRecording(biology, 'b');
    await repository.update();

    await notebooks.renameNotebook(biology, 'Cells');
    await addPdf(biology, 'c');
    await repository.update();

    expect(copies(), {
      'Cells/a.pdf': 'PDF a',
      'Cells/Recordings/2026-12-17 14-00-00.m4a': 'audio b',
      'Cells/c.pdf': 'PDF c',
    });
    expect(Directory('${root().path}/Biology').existsSync(), isFalse);
  });

  test('keeps the folder when only upper and lower case change', () async {
    final biology = await addNotebook('biology');
    await addPdf(biology, 'a');
    await repository.update();

    await notebooks.renameNotebook(biology, 'Biology');
    await addPdf(biology, 'b');
    await repository.update();

    expect(copies().keys, {'biology/a.pdf', 'biology/b.pdf'});
  });

  test("doesn't bring back copies the user deleted", () async {
    final biology = await addNotebook('Biology');
    await addPdf(biology, 'a');
    await addPdf(biology, 'b');
    await repository.update();

    File('${root().path}/Biology/a.pdf').deleteSync();
    await notebooks.renameNotebook(biology, 'Cells');
    await open().update();
    expect(copies().keys, {'Cells/b.pdf'});

    // Unless they deleted all of it.
    root().deleteSync(recursive: true);
    await repository.update();
    expect(copies().keys, {'Cells/a.pdf', 'Cells/b.pdf'});
  });

  test('copies them again when asked', () async {
    final biology = await addNotebook('Biology');
    await addPdf(biology, 'a');
    await addPdf(biology, 'b');
    await addPdf(await addNotebook('Physics'), 'c');
    await repository.update();
    File('${root().path}/Biology/a.pdf').deleteSync();
    File('${root().path}/Physics/c.pdf').deleteSync();

    await repository.copyAgain();
    expect(copies().keys, {'Biology/a.pdf', 'Biology/b.pdf', 'Physics/c.pdf'});

    // That once, and not from then on.
    File('${root().path}/Biology/b.pdf').deleteSync();
    await repository.update();
    expect(copies().keys, {'Biology/a.pdf', 'Physics/c.pdf'});
  });

  test('says where the copies are, and how many files have none', () async {
    final biology = await addNotebook('Biology');
    await addPdf(biology, 'a');
    await addRecording(biology, 'b');
    await addImage(biology, 'c');
    expect((await repository.copies())!.missing, 3);
    await repository.update();

    final all = (await repository.copies())!;
    expect(all.paths, {
      'a': 'Biology/a.pdf',
      'b': 'Biology/Recordings/2026-12-17 14-00-00.m4a',
      'c': 'Biology/Images/Image.png',
    });
    expect(all.missing, 0);

    File('${root().path}/Biology/a.pdf').deleteSync();
    final rest = (await repository.copies())!;
    expect(rest.paths.keys, {'b', 'c'});
    expect(rest.missing, 1);

    allowed = false;
    expect(await repository.copies(), isNull);
  });

  test('leaves the folder of the backups to them', () async {
    await addPdf(await addNotebook('backup'), 'a');

    await repository.update();

    expect(copies().keys, {'backup (2)/a.pdf'});
  });

  test('uses the copies from before the app was installed again', () async {
    final biology = await addNotebook('Biology');
    await addPdf(biology, 'a');
    await repository.update();

    await db.delete(db.settings).go();
    await addPdf(biology, 'b');
    await repository.update();

    expect(copies().keys, {'Biology/a.pdf', 'Biology/b.pdf'});
  });

  test('copies everything once the user allows it', () async {
    allowed = false;
    await addPdf(await addNotebook('Biology'), 'a');
    await repository.update();
    expect(root().existsSync(), isFalse);

    allowed = true;
    await repository.update();
    expect(copies().keys, {'Biology/a.pdf'});
  });

  test("goes on once there's room", () async {
    freeBytes = PhoneFolder.spareBytes;
    await addPdf(await addNotebook('Biology'), 'a');
    await repository.update();
    expect(copies(), isEmpty);

    freeBytes = PhoneFolder.spareBytes * 2;
    await repository.update();
    expect(copies().keys, {'Biology/a.pdf'});
  });

  test("a file that can't be copied doesn't hold back the others", () async {
    final biology = await addNotebook('Biology');
    await addPdf(biology, 'a');
    await addPdf(biology, 'b');
    await Process.run('chmod', ['a-r', await pdfStore.pathOf('a')]);

    await expectLater(repository.update(), throwsA(isA<FileSystemException>()));
    expect(copies().keys, {'Biology/b.pdf'});

    await Process.run('chmod', ['a+r', await pdfStore.pathOf('a')]);
    await repository.update();
    expect(copies().keys, {'Biology/a.pdf', 'Biology/b.pdf'});
  }, skip: Platform.isWindows);

  test('gets what changes while it updates', () async {
    final biology = await addNotebook('Biology');
    await addPdf(biology, 'a');
    final first = repository.update();
    await addPdf(biology, 'b');

    await Future.wait([first, repository.update()]);

    expect(copies().keys, {'Biology/a.pdf', 'Biology/b.pdf'});
  });
}
