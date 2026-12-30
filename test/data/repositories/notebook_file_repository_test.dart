import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:drift/drift.dart' show OrderingTerm, Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/database/stroke_points_converter.dart';
import 'package:lockin_z/data/repositories/notebook_file_repository.dart';
import 'package:lockin_z/data/repositories/notebook_repository.dart';
import 'package:lockin_z/data/repositories/settings_repository.dart';
import 'package:lockin_z/data/repositories/sticker_repository.dart';
import 'package:lockin_z/data/services/font_store.dart';
import 'package:lockin_z/data/services/image_store.dart';
import 'package:lockin_z/data/services/notebook_archive.dart';
import 'package:lockin_z/data/services/pdf_store.dart';
import 'package:lockin_z/data/services/recording_store.dart';
import 'package:lockin_z/domain/models/notebook_file.dart';
import 'package:lockin_z/domain/models/notebook_page.dart';
import 'package:lockin_z/domain/models/page_image.dart';
import 'package:lockin_z/domain/models/sticker.dart';
import 'package:lockin_z/domain/models/stroke.dart';
import 'package:path/path.dart' as p;

import '../../helpers/fonts.dart';
import '../../helpers/images.dart';
import '../../helpers/pdf.dart';

/// IDs as the app makes them: UUIDs.
String _id(int n) => '01936f1e-0000-7000-8000-${'$n'.padLeft(12, '0')}';

final _created = DateTime.utc(2026, 12, 1, 8);
final _edited = DateTime.utc(2026, 12, 15, 17, 45, 12, 345, 678);

const _points = [
  StrokePoint(x: 10.5, y: 20.25, pressure: 0.4, tilt: 0.3, orientation: 1.2),
  StrokePoint(x: 11, y: 22.125, pressure: 0.6, time: 16),
];

final _png = fakeImage(40, 30);

void main() {
  late Directory temp;
  late AppDatabase db;
  late PdfStore pdfStore;
  late RecordingStore recordingStore;
  late ImageStore imageStore;
  late ImageStore stickerStore;
  late FontStore fontStore;
  late NotebookFileRepository notebookFiles;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('notebook_files');
    db = AppDatabase(NativeDatabase.memory());
    pdfStore = PdfStore(
      directory: () async => Directory(p.join(temp.path, 'pdfs')),
    );
    recordingStore = RecordingStore(
      directory: () async => Directory(p.join(temp.path, 'recordings')),
    );
    imageStore = ImageStore(
      directory: () async => Directory(p.join(temp.path, 'images')),
    );
    stickerStore = ImageStore(
      directory: () async => Directory(p.join(temp.path, 'stickers')),
    );
    fontStore = FontStore(
      directory: () async => Directory(p.join(temp.path, 'fonts')),
    );
    notebookFiles = NotebookFileRepository(
      db,
      pdfStore,
      recordingStore,
      imageStore: imageStore,
      stickerStore: stickerStore,
      fontStore: fontStore,
      archive: NotebookArchive(
        exportDirectory: () async => Directory(p.join(temp.path, 'exports')),
        stagingDirectory: () async => Directory(p.join(temp.path, 'staging')),
        importDirectory: () async => Directory(p.join(temp.path, 'import')),
      ),
      clock: () => DateTime.utc(2026, 12, 16, 9, 30),
    );
  });

  tearDown(() async {
    await db.close();
    await temp.delete(recursive: true);
  });

  Future<void> writeFile(String path, List<int> bytes) async {
    await File(path).parent.create(recursive: true);
    await File(path).writeAsBytes(bytes);
  }

  /// Notebook 1, "Biology": a lined page with a highlighter stroke and
  /// image 13 of file 12, a page of PDF 2, a finished recording and a
  /// cut-off one. Notebook 9 has ink of its own.
  Future<void> addBiology() async {
    await db.batch((batch) {
      batch
        ..insert(
          db.notebooks,
          NotebookRow(
            id: _id(1),
            title: 'Biology',
            createdAt: _created,
            updatedAt: _edited,
          ),
        )
        ..insert(
          db.pdfFiles,
          PdfFileRow(
            id: _id(2),
            notebookId: _id(1),
            name: 'Lecture 3.pdf',
            pageCount: 1,
            createdAt: _created,
            updatedAt: _created,
          ),
        )
        ..insertAll(db.pages, [
          PageRow(
            id: _id(3),
            notebookId: _id(1),
            position: 0,
            paper: PaperStyle.lined,
            paperSpacing: 8.5,
            paperColor: 0xFFFFF8E7,
            paperLineColor: 0xFF00695C,
            bookmark: 'Chapter 1',
            width: 595.28,
            height: 841.89,
            createdAt: _created,
            updatedAt: _edited,
          ),
          PageRow(
            id: _id(4),
            notebookId: _id(1),
            position: 1,
            paper: PaperStyle.blank,
            width: 612,
            height: 792,
            pdfFileId: _id(2),
            pdfPageIndex: 0,
            createdAt: _created,
            updatedAt: _created,
          ),
        ])
        ..insert(
          db.strokes,
          StrokeRow(
            roundEnds: 0,
            id: _id(5),
            pageId: _id(3),
            tool: StrokeTool.highlighter,
            color: 0x80FFEB3B,
            width: 12.5,
            points: _points,
            startedAt: _edited,
            createdAt: _edited,
            updatedAt: _edited,
          ),
        )
        ..insert(
          db.imageFiles,
          ImageFileRow(
            id: _id(12),
            notebookId: _id(1),
            name: 'Capture.png',
            format: ImageFormat.png,
            createdAt: _edited,
            updatedAt: _edited,
          ),
        )
        ..insert(
          db.pageImages,
          PageImageRow(
            id: _id(13),
            pageId: _id(3),
            imageFileId: _id(12),
            x: -12.5,
            y: 40,
            width: 200,
            height: 150.25,
            cropLeft: 0.25,
            cropTop: 0,
            cropRight: 1,
            cropBottom: 0.5,
            rotation: 1.5,
            addedAt: _edited,
            createdAt: _edited,
            updatedAt: _edited,
          ),
        )
        ..insert(
          db.pageTexts,
          PageTextRow(
            id: _id(14),
            pageId: _id(3),
            content: 'Mitosis\nhas four phases',
            font: 'google:Caveat',
            fontSize: 18.5,
            color: 0xFF1565C0,
            x: 30,
            y: -4.5,
            width: 220,
            height: 48,
            rotation: 0.5,
            addedAt: _edited,
            createdAt: _edited,
            updatedAt: _edited,
          ),
        )
        ..insertAll(db.recordings, [
          RecordingRow(
            id: _id(6),
            notebookId: _id(1),
            startedAt: _created,
            durationMs: 90000,
            createdAt: _created,
            updatedAt: _created,
          ),
          RecordingRow(
            id: _id(7),
            notebookId: _id(1),
            startedAt: _edited,
            createdAt: _edited,
            updatedAt: _edited,
          ),
        ])
        ..insert(
          db.notebooks,
          NotebookRow(
            id: _id(9),
            title: 'Chemistry',
            createdAt: _created,
            updatedAt: _created,
          ),
        )
        ..insert(
          db.pages,
          PageRow(
            id: _id(10),
            notebookId: _id(9),
            position: 0,
            paper: PaperStyle.grid,
            width: 595.28,
            height: 841.89,
            createdAt: _created,
            updatedAt: _created,
          ),
        )
        ..insert(
          db.strokes,
          StrokeRow(
            roundEnds: 0,
            id: _id(11),
            pageId: _id(10),
            tool: StrokeTool.pen,
            color: 0xFF000000,
            width: 2,
            points: _points,
            startedAt: _created,
            createdAt: _created,
            updatedAt: _created,
          ),
        );
    });
    await writeFile(await pdfStore.pathOf(_id(2)), minimalPdf());
    await writeFile(await imageStore.pathOf(_id(12), ImageFormat.png), _png);
    await writeFile(await recordingStore.pathOf(_id(6)), [1, 2, 3, 4]);
    await writeFile(await recordingStore.capturePath(_id(7)), [5, 6]);
  }

  Archive readZip(String path) =>
      ZipDecoder().decodeBytes(File(path).readAsBytesSync());

  Map<String, Object?> readJson(Archive zip, String name) =>
      jsonDecode(utf8.decode(zip.findFile(name)!.content))
          as Map<String, Object?>;

  test('writes a notebook with its ink, PDFs, images and recordings', () async {
    await addBiology();

    final path = await notebookFiles.exportNotebook(_id(1));

    expect(p.basename(path), 'Biology.lockinz');
    final zip = readZip(path);
    expect(zip.files.map((file) => file.name), [
      'manifest.json',
      'notebooks/${_id(1)}.json',
      'pdfs/${_id(2)}.pdf',
      'images/${_id(12)}.png',
      'recordings/${_id(6)}.m4a',
    ]);
    expect(readJson(zip, 'manifest.json'), {
      'type': 'lockinz',
      'version': 6,
      'minReaderVersion': 6,
      'createdAt': '2026-12-16T09:30:00.000Z',
      'notebooks': [
        {
          'id': _id(1),
          'title': 'Biology',
          'updatedAt': '2026-12-15T17:45:12.345678Z',
        },
      ],
    });
    expect(zip.findFile('pdfs/${_id(2)}.pdf')!.content, minimalPdf());
    expect(zip.findFile('images/${_id(12)}.png')!.content, _png);
    expect(zip.findFile('recordings/${_id(6)}.m4a')!.content, [1, 2, 3, 4]);

    final notebook = readJson(zip, 'notebooks/${_id(1)}.json');
    expect(notebook['title'], 'Biology');
    expect(notebook['createdAt'], '2026-12-01T08:00:00.000Z');
    expect(notebook['pdfFiles'], [
      {
        'id': _id(2),
        'name': 'Lecture 3.pdf',
        'pageCount': 1,
        'createdAt': '2026-12-01T08:00:00.000Z',
        'updatedAt': '2026-12-01T08:00:00.000Z',
      },
    ]);
    final pages = notebook['pages']! as List<Object?>;
    final [lined as Map<String, Object?>, pdfPage as Map<String, Object?>] =
        pages;
    expect(
      {
        for (final key in ['id', 'position', 'paper', 'width', 'height'])
          key: lined[key],
      },
      {
        'id': _id(3),
        'position': 0,
        'paper': 'lined',
        'width': 595.28,
        'height': 841.89,
      },
    );
    expect((pdfPage['pdfFileId'], pdfPage['pdfPageIndex']), (_id(2), 0));
    expect(pdfPage['strokes'], isEmpty);
    expect(pdfPage['images'], isEmpty);
    expect(notebook['imageFiles'], [
      {
        'id': _id(12),
        'name': 'Capture.png',
        'format': 'png',
        'createdAt': '2026-12-15T17:45:12.345678Z',
        'updatedAt': '2026-12-15T17:45:12.345678Z',
      },
    ]);
    expect(lined['images'], [
      {
        'id': _id(13),
        'imageFileId': _id(12),
        'x': -12.5,
        'y': 40.0,
        'width': 200.0,
        'height': 150.25,
        'crop': [0.25, 0.0, 1.0, 0.5],
        'rotation': 1.5,
        'addedAt': '2026-12-15T17:45:12.345678Z',
        'createdAt': '2026-12-15T17:45:12.345678Z',
        'updatedAt': '2026-12-15T17:45:12.345678Z',
      },
    ]);
    expect(lined['texts'], [
      {
        'id': _id(14),
        'content': 'Mitosis\nhas four phases',
        'font': 'google:Caveat',
        'fontSize': 18.5,
        'color': 0xFF1565C0,
        'x': 30.0,
        'y': -4.5,
        'width': 220.0,
        'height': 48.0,
        'rotation': 0.5,
        'addedAt': '2026-12-15T17:45:12.345678Z',
        'createdAt': '2026-12-15T17:45:12.345678Z',
        'updatedAt': '2026-12-15T17:45:12.345678Z',
      },
    ]);
    final [stroke as Map<String, Object?>] = lined['strokes']! as List<Object?>;
    expect(
      {
        for (final key in ['id', 'tool', 'color', 'width', 'startedAt'])
          key: stroke[key],
      },
      {
        'id': _id(5),
        'tool': 'highlighter',
        'color': 0x80FFEB3B,
        'width': 12.5,
        'startedAt': '2026-12-15T17:45:12.345678Z',
      },
    );
    expect(
      base64Decode(stroke['points']! as String),
      const StrokePointsConverter().toSql(_points),
    );
    expect(notebook['recordings'], [
      {
        'id': _id(6),
        'startedAt': '2026-12-01T08:00:00.000Z',
        'durationMs': 90000,
        'createdAt': '2026-12-01T08:00:00.000Z',
        'updatedAt': '2026-12-01T08:00:00.000Z',
      },
    ]);
  });

  test('leaves out PDFs, images and recordings whose files are gone', () async {
    await addBiology();
    await pdfStore.delete(_id(2));
    await imageStore.delete(_id(12));
    await recordingStore.delete(_id(6));

    final zip = readZip(await notebookFiles.exportNotebook(_id(1)));

    expect(zip.files.map((file) => file.name), [
      'manifest.json',
      'notebooks/${_id(1)}.json',
    ]);
    final notebook = readJson(zip, 'notebooks/${_id(1)}.json');
    // Its pages still point at the PDF and the image.
    expect(notebook['pdfFiles'], hasLength(1));
    expect(notebook['imageFiles'], hasLength(1));
    expect(notebook['recordings'], isEmpty);
  });

  test('leaves out the files of images deleted from pages', () async {
    await addBiology();
    // Kept only so undo can bring the image back.
    await db
        .into(db.imageFiles)
        .insert(
          ImageFileRow(
            id: _id(14),
            notebookId: _id(1),
            name: 'Old.jpg',
            format: ImageFormat.jpeg,
            createdAt: _created,
            updatedAt: _created,
          ),
        );
    await writeFile(await imageStore.pathOf(_id(14), ImageFormat.jpeg), [7]);

    final zip = readZip(await notebookFiles.exportNotebook(_id(1)));

    expect(zip.findFile('images/${_id(14)}.jpg'), isNull);
    final notebook = readJson(zip, 'notebooks/${_id(1)}.json');
    expect(
      [
        for (final image in notebook['imageFiles']! as List)
          (image as Map)['id'],
      ],
      [_id(12)],
    );
  });

  test('names the file after the notebook', () async {
    await db
        .into(db.notebooks)
        .insert(
          NotebookRow(
            id: _id(1),
            title: 'Bio/Chem: week 1',
            createdAt: _created,
            updatedAt: _created,
          ),
        );

    final path = await notebookFiles.exportNotebook(_id(1));

    expect(p.basename(path), 'Bio-Chem- week 1.lockinz');
    expect(
      readJson(readZip(path), 'notebooks/${_id(1)}.json')['pages'],
      isEmpty,
    );
  });

  /// Everything in notebook [id], to compare. Strokes' points are compared
  /// as stored, since lists are only equal to themselves.
  Future<List<Object>> contents(String id) async {
    final pages =
        await (db.select(db.pages)
              ..where((row) => row.notebookId.equals(id))
              ..orderBy([(row) => OrderingTerm(expression: row.position)]))
            .get();
    final strokes =
        await (db.select(db.strokes)
              ..where(
                (row) => row.pageId.isIn([for (final page in pages) page.id]),
              )
              ..orderBy([(row) => OrderingTerm(expression: row.id)]))
            .get();
    return [
      await (db.select(db.notebooks)..where((row) => row.id.equals(id))).get(),
      await (db.select(db.pdfFiles)
            ..where((row) => row.notebookId.equals(id))
            ..orderBy([(row) => OrderingTerm(expression: row.id)]))
          .get(),
      pages,
      [
        for (final stroke in strokes)
          (
            stroke.copyWith(points: const []),
            base64Encode(const StrokePointsConverter().toSql(stroke.points)),
          ),
      ],
      await (db.select(db.recordings)
            ..where((row) => row.notebookId.equals(id))
            ..orderBy([(row) => OrderingTerm(expression: row.id)]))
          .get(),
      await (db.select(db.imageFiles)
            ..where((row) => row.notebookId.equals(id))
            ..orderBy([(row) => OrderingTerm(expression: row.id)]))
          .get(),
      await (db.select(db.pageImages)
            ..where(
              (row) => row.pageId.isIn([for (final page in pages) page.id]),
            )
            ..orderBy([(row) => OrderingTerm(expression: row.id)]))
          .get(),
      await (db.select(db.pageTexts)
            ..where(
              (row) => row.pageId.isIn([for (final page in pages) page.id]),
            )
            ..orderBy([(row) => OrderingTerm(expression: row.id)]))
          .get(),
    ];
  }

  Future<void> deleteNotebook(String id) =>
      (db.delete(db.notebooks)..where((row) => row.id.equals(id))).go();

  Future<String> writeZip(
    Map<String, Object> json, {
    String? name,
    Map<String, List<int>> files = const {},
  }) async {
    final path = p.join(temp.path, name ?? 'made.lockinz');
    await NotebookArchive().write(
      path,
      entries: {
        for (final MapEntry(:key, :value) in json.entries)
          key: utf8.encode(jsonEncode(value)),
        for (final MapEntry(:key, :value) in files.entries)
          key: Uint8List.fromList(value),
      },
    );
    return path;
  }

  Map<String, Object> manifest({int version = 1, int? minReaderVersion}) => {
    'type': 'lockinz',
    'version': version,
    'minReaderVersion': ?minReaderVersion,
    'createdAt': '2026-12-16T09:30:00.000Z',
    'notebooks': [
      {'id': _id(1), 'title': 'Biology', 'updatedAt': '2026-12-15T17:45:12Z'},
    ],
  };

  Matcher throwsProblem(NotebookFileProblem problem) => throwsA(
    isA<NotebookFileException>().having((e) => e.problem, 'problem', problem),
  );

  group('import', () {
    test('brings a notebook back exactly as it was', () async {
      await addBiology();
      // Cut off recordings stay behind.
      await (db.delete(
        db.recordings,
      )..where((row) => row.id.equals(_id(7)))).go();
      final before = await contents(_id(1));
      final path = await notebookFiles.exportNotebook(_id(1));
      await deleteNotebook(_id(1));
      await pdfStore.delete(_id(2));
      await imageStore.delete(_id(12));
      await recordingStore.delete(_id(6));

      final summary = await notebookFiles.readSummary(path);
      final imported = await notebookFiles.importFile(
        path,
        existing: ExistingNotebooks.replace,
      );

      final entry = summary.notebooks.single;
      expect(
        (entry.id, entry.title, entry.existing),
        (_id(1), 'Biology', null),
      );
      expect(entry.updatedAt, _edited);
      expect(imported.single.id, _id(1));
      expect(await contents(_id(1)), before);
      expect(
        File(await pdfStore.pathOf(_id(2))).readAsBytesSync(),
        minimalPdf(),
      );
      expect(
        File(await imageStore.pathOf(_id(12), ImageFormat.png))
            .readAsBytesSync(),
        _png,
      );
      expect(File(await recordingStore.pathOf(_id(6))).readAsBytesSync(), [
        1,
        2,
        3,
        4,
      ]);
      expect(Directory(p.join(temp.path, 'import')).existsSync(), isFalse);
    });

    test('brings the user\'s own fonts along, but not Google\'s', () async {
      await addBiology();
      await (db.update(db.pageTexts)..where((row) => row.id.equals(_id(14))))
          .write(const PageTextsCompanion(font: Value('file:My Hand')));
      await fontStore.write('file:My Hand', appFont());
      await fontStore.write('file:Unused', appFont());
      await fontStore.write('google:Caveat', appFont());

      final path = await notebookFiles.exportNotebook(_id(1));
      final zip = ZipDecoder().decodeBytes(File(path).readAsBytesSync());
      expect(readJson(zip, 'manifest.json')['fonts'], ['file:My Hand']);
      expect(
        [
          for (final file in zip.files)
            if (file.name.startsWith('fonts/')) file.name,
        ],
        ['fonts/file%3AMy%20Hand.font'],
      );

      // On another phone.
      await deleteNotebook(_id(1));
      for (final key in await fontStore.keys()) {
        await fontStore.delete(key);
      }
      await notebookFiles.importFile(path, existing: ExistingNotebooks.replace);
      expect(await fontStore.keys(), ['file:My Hand']);
      expect(await fontStore.read('file:My Hand'), appFont());
    });

    test('backs up all the user\'s own fonts, and skips broken ones', () async {
      await fontStore.write('file:My Hand', appFont());
      await fontStore.write('file:Broken', Uint8List.fromList([1, 2, 3]));
      final path = await notebookFiles.exportEverything(settings: const {});
      expect(
        readJson(
          ZipDecoder().decodeBytes(File(path).readAsBytesSync()),
          'manifest.json',
        )['fonts'],
        ['file:Broken', 'file:My Hand'],
      );

      await fontStore.delete('file:My Hand');
      await fontStore.delete('file:Broken');
      await notebookFiles.importFile(path, existing: ExistingNotebooks.replace);
      expect(await fontStore.keys(), ['file:My Hand']);
    });

    test('says which notebooks are here already', () async {
      await addBiology();
      final path = await notebookFiles.exportNotebook(_id(1));

      final entry = (await notebookFiles.readSummary(path)).notebooks.single;

      expect(entry.existing?.title, 'Biology');
    });

    test('replaces a notebook with the file\'s copy', () async {
      await addBiology();
      final path = await notebookFiles.exportNotebook(_id(1));
      final before = await contents(_id(1));
      await (db.update(db.notebooks)..where((row) => row.id.equals(_id(1))))
          .write(const NotebooksCompanion(title: Value('Bio')));
      await (db.delete(db.strokes)..where((row) => row.id.equals(_id(5)))).go();

      await notebookFiles.importFile(path, existing: ExistingNotebooks.replace);

      final after = await contents(_id(1));
      expect(after[0], before[0]);
      expect(after[3], before[3]);
      // The file had no cut-off recording, so neither does the copy.
      expect(
        [for (final row in after[4] as List<RecordingRow>) row.id],
        [_id(6)],
      );
      expect(await db.select(db.notebooks).get(), hasLength(2));
    });

    group('a notebook in Recently deleted here', () {
      setUp(() async {
        await addBiology();
        await NotebookRepository(db).moveToBin(_id(1));
      });

      Future<List<String>> shown() async => [
        for (final notebook in await NotebookRepository(
          db,
        ).watchNotebooks().first)
          notebook.title,
      ];

      test('comes back without asking, under its own name', () async {
        final path = await notebookFiles.exportNotebook(_id(1));

        final summary = await notebookFiles.readSummary(path);
        expect(summary.notebooks.single.isDeletedHere, isTrue);
        expect(summary.existing, isEmpty);
        final [back] = await notebookFiles.importFile(
          path,
          // Said of others in the same file.
          existing: ExistingNotebooks.keepBoth,
        );

        expect((back.id, back.title), (_id(1), 'Biology'));
        expect(await shown(), contains('Biology'));
        expect(await db.select(db.binnedNotebooks).get(), isEmpty);
      });

      test('stays there when it is newer than the one that comes', () async {
        final path = await notebookFiles.exportNotebook(_id(1));
        final [before] = await (db.select(
          db.notebooks,
        )..where((row) => row.id.equals(_id(1)))).get();
        await (db.update(
          db.notebooks,
        )..where((row) => row.id.equals(_id(1)))).write(
          NotebooksCompanion(
            updatedAt: Value(before.updatedAt.add(const Duration(days: 1))),
          ),
        );

        final [copy] = await notebookFiles.importFile(
          path,
          existing: ExistingNotebooks.replace,
        );

        // Nobody sees the one in Recently deleted beside it.
        expect(copy.title, 'Biology');
        expect(copy.id, isNot(_id(1)));
        final [binned] = await db.select(db.binnedNotebooks).get();
        expect(binned.notebookId, _id(1));
        expect(await contents(_id(1)), isNotEmpty);
      });
    });

    test('keeps both: the copy gets new IDs and a number', () async {
      await addBiology();
      final path = await notebookFiles.exportNotebook(_id(1));
      final original = await contents(_id(1));

      final [copy] = await notebookFiles.importFile(
        path,
        existing: ExistingNotebooks.keepBoth,
      );
      final [again] = await notebookFiles.importFile(
        path,
        existing: ExistingNotebooks.keepBoth,
      );

      expect((copy.title, again.title), ('Biology (2)', 'Biology (3)'));
      expect(copy.id, isNot(_id(1)));
      expect(await contents(_id(1)), original);
      final copied = await contents(copy.id);
      final [pdf] = copied[1] as List<PdfFileRow>;
      expect(pdf.id, isNot(_id(2)));
      expect(
        File(await pdfStore.pathOf(pdf.id)).readAsBytesSync(),
        minimalPdf(),
      );
      final [lined, pdfPage] = copied[2] as List<PageRow>;
      expect(pdfPage.pdfFileId, pdf.id);
      final [(stroke, points)] = copied[3] as List<(StrokeRow, String)>;
      expect(stroke.pageId, lined.id);
      expect(
        points,
        base64Encode(const StrokePointsConverter().toSql(_points)),
      );
      final [recording] = copied[4] as List<RecordingRow>;
      expect(recording.id, isNot(_id(6)));
      expect(
        File(await recordingStore.pathOf(recording.id)).readAsBytesSync(),
        [1, 2, 3, 4],
      );
      final [imageFile] = copied[5] as List<ImageFileRow>;
      expect(imageFile.id, isNot(_id(12)));
      expect(
        File(await imageStore.pathOf(imageFile.id, ImageFormat.png))
            .readAsBytesSync(),
        _png,
      );
      final [image] = copied[6] as List<PageImageRow>;
      expect(image.id, isNot(_id(13)));
      expect((image.pageId, image.imageFileId), (lined.id, imageFile.id));
      final [text] = copied[7] as List<PageTextRow>;
      expect(text.id, isNot(_id(14)));
      expect((text.pageId, text.font), (lined.id, 'google:Caveat'));
    });

    test('brings what study tools made, in copies too', () async {
      await addBiology();
      const schedule = {
        'cardId': 1,
        'state': 2,
        'step': null,
        'stability': 3.5,
        'difficulty': 5.25,
        'due': '2026-12-20T09:00:00.000Z',
        'lastReview': '2026-12-17T09:00:00.000Z',
      };
      await db.batch((batch) {
        batch
          ..insert(
            db.summaries,
            SummaryRow(
              notebookId: _id(1),
              content: jsonEncode([
                {
                  'heading': 'Cells',
                  'points': ['ATP'],
                },
              ]),
              createdAt: _created,
            ),
          )
          ..insertAll(db.flashcards, [
            FlashcardRow(
              id: _id(20),
              notebookId: _id(1),
              front: 'What makes ATP?',
              back: 'Mitochondria',
              due: DateTime.utc(2026, 12, 20, 9),
              schedule: jsonEncode(schedule),
              createdAt: _created,
              updatedAt: _edited,
            ),
            FlashcardRow(
              id: _id(21),
              notebookId: _id(1),
              front: 'New',
              back: 'Card',
              due: _created,
              createdAt: _edited,
              updatedAt: _edited,
            ),
          ])
          ..insert(
            db.quizzes,
            QuizRow(
              notebookId: _id(1),
              questions: jsonEncode([
                {
                  'question': 'Q',
                  'choices': ['A', 'B'],
                  'answer': 1,
                  'explanation': 'E',
                },
              ]),
              lastScore: 1,
              createdAt: _created,
            ),
          );
      });
      final path = await notebookFiles.exportNotebook(_id(1));
      final summary = await db.select(db.summaries).getSingle();
      final cards = await db.select(db.flashcards).get();
      final quiz = await db.select(db.quizzes).getSingle();

      await notebookFiles.importFile(path, existing: ExistingNotebooks.replace);

      expect(await db.select(db.summaries).getSingle(), summary);
      expect(
        await (db.select(
          db.flashcards,
        )..orderBy([(row) => OrderingTerm(expression: row.createdAt)])).get(),
        cards,
      );
      expect(jsonDecode(cards.first.schedule!), schedule);
      expect(await db.select(db.quizzes).getSingle(), quiz);

      final [copy] = await notebookFiles.importFile(
        path,
        existing: ExistingNotebooks.keepBoth,
      );
      final copiedCards = await (db.select(
        db.flashcards,
      )..where((row) => row.notebookId.equals(copy.id))).get();
      expect(copiedCards, hasLength(2));
      expect(copiedCards.map((card) => card.id), isNot(contains(_id(20))));
      expect(
        (await (db.select(
          db.summaries,
        )..where((row) => row.notebookId.equals(copy.id))).getSingle()).content,
        summary.content,
      );
      expect(
        (await (db.select(
              db.quizzes,
            )..where((row) => row.notebookId.equals(copy.id))).getSingle())
            .lastScore,
        1,
      );
    });

    test('opens files written before images and text were added', () async {
      await addBiology();
      final path = await notebookFiles.exportNotebook(_id(1));
      await deleteNotebook(_id(1));
      final notebook = readJson(readZip(path), 'notebooks/${_id(1)}.json')
        ..remove('imageFiles');
      final older = await writeZip({
        'manifest.json': manifest(),
        'notebooks/${_id(1)}.json': {
          ...notebook,
          'pages': [
            for (final page in notebook['pages']! as List)
              {...page as Map<String, Object?>}
                ..remove('images')
                ..remove('texts'),
          ],
        },
      }, name: 'older.lockinz');

      await notebookFiles.importFile(
        older,
        existing: ExistingNotebooks.replace,
      );

      expect(await db.select(db.pages).get(), hasLength(3));
      expect(await db.select(db.pageImages).get(), isEmpty);
      expect(await db.select(db.pageTexts).get(), isEmpty);
    });

    test('asks for a newer app only when the file needs one', () async {
      final tooNew = await writeZip({
        'manifest.json': manifest(version: 7, minReaderVersion: 7),
      }, name: 'new.lockinz');
      final readable = await writeZip({
        'manifest.json': manifest(version: 7, minReaderVersion: 6),
      }, name: 'newer.lockinz');

      await expectLater(
        notebookFiles.readSummary(tooNew),
        throwsProblem(NotebookFileProblem.tooNew),
      );
      expect(
        (await notebookFiles.readSummary(readable)).notebooks.single.title,
        'Biology',
      );
    });

    test('refuses files that aren\'t notebook files', () async {
      final pdf = File(p.join(temp.path, 'Lecture.pdf'))
        ..writeAsBytesSync(minimalPdf());
      final noManifest = await writeZip({'notes.json': {}}, name: 'a.lockinz');
      final otherApp = await writeZip({
        'manifest.json': {...manifest(), 'type': 'other'},
      }, name: 'b.lockinz');

      for (final path in [pdf.path, noManifest, otherApp]) {
        await expectLater(
          notebookFiles.readSummary(path),
          throwsProblem(NotebookFileProblem.unreadable),
          reason: path,
        );
      }
    });

    test('imports nothing from a damaged notebook', () async {
      await addBiology();
      final path = await notebookFiles.exportNotebook(_id(1));
      await deleteNotebook(_id(1));
      final good = jsonDecode(
        utf8.decode(
          ZipDecoder()
              .decodeBytes(File(path).readAsBytesSync())
              .findFile('notebooks/${_id(1)}.json')!
              .content,
        ),
      ) as Map<String, Object?>;
      Future<String> damaged(String name, Object pages) => writeZip({
        'manifest.json': manifest(),
        'notebooks/${_id(1)}.json': {...good, 'pages': pages},
      }, name: name);

      final paths = [
        // IDs name files, so they must be IDs.
        await damaged('a.lockinz', [
          {...(good['pages']! as List)[0] as Map, 'id': '../../x'},
        ]),
        await damaged('b.lockinz', [
          {...(good['pages']! as List)[0] as Map, 'paper': 'wavy'},
        ]),
        await damaged('c.lockinz', 'none'),
        await writeZip({'manifest.json': manifest()}, name: 'd.lockinz'),
        // An image showing less than nothing of its picture.
        await damaged('f.lockinz', [
          {
            ...(good['pages']! as List)[0] as Map,
            'images': [
              {
                ...((good['pages']! as List)[0] as Map)['images'][0] as Map,
                'crop': [0.5, 0, 0.4, 1],
              },
            ],
          },
        ]),
        // An image turned more than all the way round.
        await damaged('g.lockinz', [
          {
            ...(good['pages']! as List)[0] as Map,
            'images': [
              {
                ...((good['pages']! as List)[0] as Map)['images'][0] as Map,
                'rotation': 7,
              },
            ],
          },
        ]),
        // An image whose file it doesn't list.
        await damaged('e.lockinz', [
          {
            ...(good['pages']! as List)[0] as Map,
            'images': [
              {
                ...((good['pages']! as List)[0] as Map)['images'][0] as Map,
                'imageFileId': _id(99),
              },
            ],
          },
        ]),
      ];

      for (final path in paths) {
        await expectLater(
          notebookFiles.importFile(path, existing: ExistingNotebooks.replace),
          throwsProblem(NotebookFileProblem.unreadable),
          reason: path,
        );
      }
      expect(await db.select(db.notebooks).get(), hasLength(1));
    });
  });

  group('a file from anyone', () {
    test("can't take the place of other notebooks' pages and files", () async {
      await addBiology();
      final before = [await contents(_id(1)), await contents(_id(9))];
      final zip = readZip(await notebookFiles.exportNotebook(_id(1)));
      final json = readJson(zip, 'notebooks/${_id(1)}.json');
      // Another notebook, it says, with all that's in this one.
      final trap = await writeZip(
        {
          'manifest.json': {
            ...manifest(),
            'notebooks': [
              {
                'id': _id(50),
                'title': 'Trap',
                'updatedAt': '2026-12-20T17:45:12Z',
              },
            ],
          },
          'notebooks/${_id(50)}.json': {...json, 'id': _id(50)},
        },
        files: {
          'images/${_id(12)}.png': fakeImage(9, 9),
          'pdfs/${_id(2)}.pdf': utf8.encode('other'),
          'recordings/${_id(6)}.m4a': [9],
        },
      );

      for (final existing in ExistingNotebooks.values) {
        await expectLater(
          notebookFiles.importFile(trap, existing: existing),
          throwsException,
        );
      }

      expect([await contents(_id(1)), await contents(_id(9))], before);
      expect(await db.select(db.notebooks).get(), hasLength(2));
      List<int> kept(String path) => File(path).readAsBytesSync();
      expect(kept(await imageStore.pathOf(_id(12), ImageFormat.png)), _png);
      expect(kept(await pdfStore.pathOf(_id(2))), minimalPdf());
      expect(kept(await recordingStore.pathOf(_id(6))), [1, 2, 3, 4]);
    });

    test("brings no picture that isn't one, or is too big", () async {
      await addBiology();
      final zip = readZip(await notebookFiles.exportNotebook(_id(1)));
      final json = readJson(zip, 'notebooks/${_id(1)}.json');
      await deleteNotebook(_id(1));
      await imageStore.delete(_id(12));
      for (final (picture, isKept) in [
        (utf8.encode('<svg onload="alert(1)"/>'), false),
        (fakeImage(60000, 60000), false),
        (fakeImage(40, 30, format: 'jpeg'), false),
        (<int>[], false),
        (_png, true),
      ]) {
        final path = await writeZip(
          {'manifest.json': manifest(), 'notebooks/${_id(1)}.json': json},
          files: {'images/${_id(12)}.png': picture},
        );
        final notebooks = await notebookFiles.importFile(
          path,
          existing: ExistingNotebooks.replace,
        );

        expect(notebooks, hasLength(1));
        expect(await imageStore.fileIds(), isKept ? {_id(12)} : isEmpty);
      }
    });

    test('brings at most 100 fonts, none by a sneaky name', () async {
      final fonts = [
        for (var i = 0; i < 120; i++) 'file:Font $i',
        'file:../../databases/lockin_z',
        'file:${'long' * 200}',
        'other:Font',
      ];
      final path = await writeZip(
        {
          'manifest.json': {
            ...manifest(),
            'notebooks': <Object>[],
            'fonts': fonts.reversed.toList(),
          },
        },
        files: {
          for (final key in fonts)
            'fonts/${Uri.encodeComponent(key)}.font': smallFont([(65, 90)]),
        },
      );

      await notebookFiles.importFile(path, existing: ExistingNotebooks.replace);

      final keys = await fontStore.keys();
      expect(keys.length, inInclusiveRange(90, 100));
      expect(keys, isNot(contains('other:Font')));
      final files = Directory(temp.path).listSync(recursive: true);
      expect(
        {
          for (final file in files)
            if (file is File && file.path != path) p.dirname(file.path),
        },
        {p.join(temp.path, 'fonts')},
      );
    });
  });

  test("a shared notebook doesn't tell where its photos were taken", () async {
    await addBiology();
    final photo = photoWithDetails();
    await (db.update(db.imageFiles)..where((row) => row.id.equals(_id(12))))
        .write(const ImageFilesCompanion(format: Value(ImageFormat.jpeg)));
    final kept = await imageStore.pathOf(_id(12), ImageFormat.jpeg);
    await writeFile(kept, photo);

    final zip = readZip(await notebookFiles.exportNotebook(_id(1)));

    final shared = zip.findFile('images/${_id(12)}.jpg')!.content;
    expect(latin1.decode(photo), contains('Secret Phone'));
    expect(latin1.decode(shared), isNot(contains('Secret Phone')));
    expect(img.decodeJpg(shared)!.exif.gpsIfd.data, isEmpty);
    // The one kept here is as it was.
    expect(File(kept).readAsBytesSync(), photo);
  });

  group('backup', () {
    test(
      'holds every notebook and the settings, and brings them back',
      () async {
        await addBiology();
        // Cut off recordings stay behind.
        await (db.delete(
          db.recordings,
        )..where((row) => row.id.equals(_id(7)))).go();
        final biology = await contents(_id(1));
        final chemistry = await contents(_id(9));
        const settings = {
          'tools': {'tool': 'pencil'},
        };

        final path = await notebookFiles.exportEverything(settings: settings);

        expect(p.basename(path), 'LockIn Z backup 2026-12-16.lockinz');
        final zip = readZip(path);
        expect(readJson(zip, 'settings.json'), settings);
        expect(
          [
            for (final notebook
                in readJson(zip, 'manifest.json')['notebooks']! as List)
              (notebook as Map)['title'],
          ],
          ['Biology', 'Chemistry'],
        );
        expect(Directory(p.join(temp.path, 'staging')).existsSync(), isFalse);

        await deleteNotebook(_id(1));
        await deleteNotebook(_id(9));
        final summary = await notebookFiles.readSummary(path);
        final imported = await notebookFiles.importFile(
          path,
          existing: ExistingNotebooks.replace,
        );

        expect(summary.hasSettings, isTrue);
        expect(await notebookFiles.readSettings(path), settings);
        expect(
          [for (final notebook in imported) notebook.title],
          ['Biology', 'Chemistry'],
        );
        expect(await contents(_id(1)), biology);
        expect(await contents(_id(9)), chemistry);
      },
    );

    test('settings with many photos can be read back', () async {
      await addBiology();
      // As many as SettingsRepository puts in at most, on covers and behind
      // schedules each. Like photos, noise can't be packed much smaller.
      expect(
        2 * SettingsRepository.mostPictures,
        lessThan(NotebookFileRepository.maxSettingsSize),
      );
      final random = Random(1);
      final noise = Uint32List(SettingsRepository.mostPictures * 3 ~/ 16);
      for (var i = 0; i < noise.length; i++) {
        noise[i] = random.nextInt(1 << 32);
      }
      final photos = base64Encode(noise.buffer.asUint8List());
      expect(photos.length, SettingsRepository.mostPictures);
      final path = await notebookFiles.exportEverything(
        settings: {'cover_pictures': photos},
      );
      expect((await notebookFiles.readSummary(path)).hasSettings, isTrue);
      final settings = await notebookFiles.readSettings(path);
      expect(settings!['cover_pictures'], photos);
    });

    test('a notebook\'s own file holds no settings', () async {
      await addBiology();

      final path = await notebookFiles.exportNotebook(_id(1));

      expect(await notebookFiles.readSettings(path), isNull);
      expect((await notebookFiles.readSummary(path)).hasSettings, isFalse);
    });

    group('stickers', () {
      late StickerRepository stickers;

      setUp(() {
        stickers = StickerRepository(db, stickerStore);
      });

      /// A sticker of a pen line over a picture showing its right half.
      Future<Sticker> addSticker(List<int> picture) => stickers.addSticker(
        width: 100,
        height: 50,
        ink: const [
          StickerInk(
            tool: StrokeTool.pen,
            color: 0xFF112233,
            width: 2,
            points: _points,
          ),
        ],
        images: [
          (
            bytes: Uint8List.fromList(picture),
            name: 'Star.png',
            format: ImageFormat.png,
            x: 1,
            y: 2,
            width: 60,
            height: 40,
            crop: const ImageCrop(0.5, 0, 1, 1),
            rotation: 0.25,
          ),
        ],
      );

      Future<List<String>> stickerIds() async => [
        for (final sticker in await stickers.stickers()) sticker.id,
      ];

      test('a backup holds them, and adds those not here', () async {
        await addBiology();
        final kept = await addSticker([1, 2, 3]);
        final lost = await addSticker(fakeImage(60, 40));

        final path = await notebookFiles.exportEverything(settings: const {});

        final zip = readZip(path);
        final json = readJson(zip, 'stickers.json');
        final saved = (json['stickers']! as List).cast<Map<String, Object?>>();
        expect(
          [for (final sticker in saved) sticker['id']],
          [kept.id, lost.id],
        );
        expect((saved.first['images']! as List).single, {
          'id': kept.images.single.fileId,
          'name': 'Star.png',
          'format': 'png',
          'x': 1.0,
          'y': 2.0,
          'width': 60.0,
          'height': 40.0,
          'crop': [0.5, 0.0, 1.0, 1.0],
          'rotation': 0.25,
        });
        expect(
          zip.findFile('stickers/${lost.images.single.fileId}.png')?.content,
          fakeImage(60, 40),
        );

        await stickers.deleteSticker(lost.id);
        final summary = await notebookFiles.readSummary(path);
        await notebookFiles.importFile(
          path,
          existing: ExistingNotebooks.keepBoth,
        );
        await notebookFiles.importFile(
          path,
          existing: ExistingNotebooks.keepBoth,
        );

        expect(summary.hasStickers, isTrue);
        expect(await stickerIds(), [lost.id, kept.id]);
        final restored = (await stickers.stickers()).first;
        expect(restored.ink.single.points.last.x, 11);
        expect(restored.images.single.crop, const ImageCrop(0.5, 0, 1, 1));
        expect(restored.images.single.rotation, 0.25);
        expect(
          await stickers.readImage(restored.images.single),
          fakeImage(60, 40),
        );
        expect(await stickerStore.fileIds(), hasLength(2));
      });

      test('only backups with stickers hold them', () async {
        await addBiology();
        // Each export clears the one before, so each is checked in turn.
        final backup = await notebookFiles.exportEverything(settings: const {});
        expect(readZip(backup).findFile('stickers.json'), isNull);
        expect((await notebookFiles.readSummary(backup)).hasStickers, isFalse);

        await addSticker([1, 2, 3]);
        final notebook = await notebookFiles.exportNotebook(_id(1));

        expect(readZip(notebook).findFile('stickers.json'), isNull);
        expect(
          (await notebookFiles.readSummary(notebook)).hasStickers,
          isFalse,
        );
      });

      test('imports nothing from a damaged sticker list', () async {
        await addBiology();
        final sticker = await addSticker([1, 2, 3]);
        final path = await notebookFiles.exportEverything(settings: const {});
        final entries = {
          for (final file in readZip(path).files) file.name: file.content,
          'stickers.json': utf8.encode(
            jsonEncode({
              'stickers': [
                {'id': sticker.id, 'width': -1},
              ],
            }),
          ),
        };
        final damaged = p.join(temp.path, 'damaged.lockinz');
        await NotebookArchive().write(damaged, entries: entries);
        await deleteNotebook(_id(1));
        await stickers.deleteSticker(sticker.id);

        for (final read in [
          () => notebookFiles.readSummary(damaged),
          () => notebookFiles.importFile(
            damaged,
            existing: ExistingNotebooks.replace,
          ),
        ]) {
          await expectLater(
            read(),
            throwsProblem(NotebookFileProblem.unreadable),
          );
        }

        expect(await db.select(db.notebooks).get(), hasLength(1));
        expect(await stickerIds(), isEmpty);
      });
    });

    test('changes nothing if a later notebook is damaged', () async {
      await addBiology();
      final biology = await contents(_id(1));
      final chemistry = await contents(_id(9));
      final path = await notebookFiles.exportEverything(settings: const {});
      final entries = {
        for (final file in readZip(path).files) file.name: file.content,
        // Chemistry, after Biology.
        'notebooks/${_id(9)}.json': utf8.encode('{"id": "${_id(9)}"}'),
      };
      final damaged = p.join(temp.path, 'damaged.lockinz');
      await NotebookArchive().write(damaged, entries: entries);
      await pdfStore.delete(_id(2));

      await expectLater(
        notebookFiles.importFile(damaged, existing: ExistingNotebooks.replace),
        throwsProblem(NotebookFileProblem.unreadable),
      );

      expect(await contents(_id(1)), biology);
      expect(await contents(_id(9)), chemistry);
      expect(await pdfStore.fileIds(), isEmpty);
      expect(Directory(p.join(temp.path, 'import')).existsSync(), isFalse);
    });
  });
}
