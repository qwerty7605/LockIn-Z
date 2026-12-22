import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/notebook_repository.dart';
import 'package:lockin_z/data/repositories/page_repository.dart';
import 'package:lockin_z/data/repositories/storage_repository.dart';
import 'package:lockin_z/domain/models/page_change.dart';
import 'package:lockin_z/domain/models/page_image.dart';
import 'package:lockin_z/domain/models/storage_use.dart';
import 'package:lockin_z/domain/models/stroke.dart';
import 'package:path/path.dart' as p;

import '../../helpers/app_files.dart';
import '../../helpers/phone_folder.dart';

void main() {
  late AppDatabase db;
  late FakeAppFiles files;
  late FakePhoneFolder phoneFolder;
  late StorageRepository storage;
  late NotebookRepository notebooks;

  final at = DateTime.utc(2026, 12, 23);

  /// Keeps an old version of notebook [id] of [size] bytes, with [files].
  Future<void> addVersion(
    String id,
    int size, {
    List<String> files = const [],
  }) => db
      .into(db.notebookVersions)
      .insert(
        NotebookVersionsCompanion.insert(
          id: 'version ${Random().nextInt(1 << 30)}',
          notebookId: id,
          title: 'Biology',
          pageCount: 1,
          notebookUpdatedAt: at,
          data: Uint8List(size),
          files: jsonEncode(files),
          createdAt: at,
        ),
      );

  /// Moves to a database in a file, and returns the file.
  Future<File> openInFile() async {
    final temp = await Directory.systemTemp.createTemp('database');
    addTearDown(() => temp.delete(recursive: true));
    final file = File(p.join(temp.path, 'lockin_z.sqlite'));
    await db.close();
    db = AppDatabase(NativeDatabase(file));
    storage = StorageRepository(db, files: files, phoneFolder: phoneFolder);
    notebooks = NotebookRepository(db);
    return file;
  }

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    files = FakeAppFiles();
    phoneFolder = FakePhoneFolder();
    storage = StorageRepository(db, files: files, phoneFolder: phoneFolder);
    notebooks = NotebookRepository(db);
  });

  tearDown(() => db.close());

  test('counts what each notebook has', () async {
    final biology = await notebooks.createNotebook('Biology');
    final physics = await notebooks.createNotebook('Physics');
    await db
        .into(db.pdfFiles)
        .insert(
          PdfFilesCompanion.insert(
            id: 'pdf',
            notebookId: physics.id,
            name: 'Lecture.pdf',
            pageCount: 1,
            createdAt: at,
            updatedAt: at,
          ),
        );
    await db
        .into(db.imageFiles)
        .insert(
          ImageFilesCompanion.insert(
            id: 'image',
            notebookId: physics.id,
            name: 'Cell.png',
            format: ImageFormat.png,
            createdAt: at,
            updatedAt: at,
          ),
        );
    await db
        .into(db.recordings)
        .insert(
          RecordingsCompanion.insert(
            id: 'recording',
            notebookId: biology.id,
            startedAt: at,
            createdAt: at,
            updatedAt: at,
          ),
        );
    await addVersion(biology.id, 5000, files: ['only in a version']);
    await db
        .into(db.versionPages)
        .insert(
          VersionPagesCompanion.insert(
            notebookId: biology.id,
            pageId: 'page',
            pageUpdatedAt: at,
            data: Uint8List(700),
          ),
        );
    files.files.addAll({
      p.join('files', 'pdfs', 'pdf.pdf'): 2000000,
      p.join('files', 'images', 'image.png'): 300000,
      p.join('files', 'recordings', 'recording.m4a'): 4000000,
      p.join('files', 'images', 'only in a version.png'): 80000,
      p.join('files', 'stickers', 'star.png'): 6000,
      p.join('app_flutter', 'lockin_z.sqlite'): 100000,
    });
    phoneFolder.bytes = 123;

    final use = await storage.measure();

    expect(use.notebooks.map((notebook) => notebook.title), [
      'Biology',
      'Physics',
    ]);
    final [first, second] = use.notebooks;
    expect(first.of(StorageKind.recordings), 4000000);
    expect(first.of(StorageKind.versions), 5700 + 80000);
    expect(first.of(StorageKind.pdfs), 0);
    expect(second.of(StorageKind.pdfs), 2000000);
    expect(second.of(StorageKind.pictures), 300000);
    expect(second.of(StorageKind.versions), 0);
    // Everything there is, once.
    expect(use.total, files.files.values.reduce((a, b) => a + b));
    expect(use.other, greaterThan(6000));
    expect(use.copies, 123);
  });

  test('writing takes about what it adds to the database', () async {
    final file = await openInFile();
    final notebook = await notebooks.createNotebook('Biology');
    final pages = PageRepository(db);
    final pageId = (await pages.getPages(notebook.id)).single.id;
    final before = await file.length();
    final random = Random(1);
    await pages.applyChange(
      PageChange(
        addedStrokes: [
          for (var i = 0; i < 3000; i++)
            Stroke(
              id: '01936f1e-0000-7000-8000-${'$i'.padLeft(12, '0')}',
              pageId: pageId,
              tool: StrokeTool.pen,
              color: 0xFF000000,
              width: 2,
              points: [
                for (var k = 0; k < 10 + random.nextInt(40); k++)
                  StrokePoint(x: k * 1.5, y: i % 800, time: k * 8),
              ],
              startedAt: at.add(Duration(milliseconds: i)),
            ),
        ],
      ),
    );
    final added = await file.length() - before;

    final use = await storage.measure();

    final writing = use.notebooks.single.of(StorageKind.writing);
    expect(writing, inInclusiveRange(added * 0.8, added * 1.2));
  });

  test('marks and counts what is in Recently deleted', () async {
    final biology = await notebooks.createNotebook('Biology');
    await notebooks.createNotebook('Physics');
    await notebooks.moveToBin(biology.id);

    final use = await storage.measure();

    expect(
      [
        for (final notebook in use.notebooks)
          if (notebook.isDeleted) notebook.title,
      ],
      ['Biology'],
    );
    expect(use.deleted, use.notebooks.first.total);
  });

  test('gives back the room of what was deleted', () async {
    final file = await openInFile();
    final notebook = await notebooks.createNotebook('Biology');
    await addVersion(notebook.id, 3000000);
    final full = await file.length();
    await db.delete(db.notebookVersions).go();
    // SQLite keeps the room for itself.
    expect(await file.length(), greaterThanOrEqualTo(full));

    await storage.measure();

    expect(await file.length(), lessThan(full - 2900000));
    expect(await db.select(db.notebooks).get(), hasLength(1));
  });

  test('room too small to give back counts as free', () async {
    final notebook = await notebooks.createNotebook('Biology');
    await addVersion(notebook.id, 200000);
    files.files['lockin_z.sqlite'] = 1000000;
    final before = await storage.measure();
    await db.delete(db.notebookVersions).go();

    final after = await storage.measure();

    expect(before.total, 1000000);
    expect(after.total, closeTo(800000, 10000));
  });

  test('deletes files made to share', () async {
    files.shared = 5000;
    expect((await storage.measure()).shared, 5000);

    await storage.deleteShared();

    final use = await storage.measure();
    expect(use.shared, 0);
    expect(use.total, 0);
  });
}
