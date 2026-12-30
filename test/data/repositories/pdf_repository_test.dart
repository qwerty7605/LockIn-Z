import 'dart:io';
import 'dart:typed_data';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/notebook_repository.dart';
import 'package:lockin_z/data/repositories/page_repository.dart';
import 'package:lockin_z/data/repositories/pdf_repository.dart';
import 'package:lockin_z/data/services/pdf_reader.dart';
import 'package:lockin_z/data/services/pdf_store.dart';
import 'package:lockin_z/domain/models/notebook_page.dart';
import 'package:lockin_z/domain/models/page_export.dart';
import 'package:pdfrx/pdfrx.dart';

import '../../helpers/pdf.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory temp;
  late AppDatabase db;
  late PdfStore store;
  late PdfRepository pdfs;

  setUpAll(() async {
    // pdfrx would otherwise ask the platform for a cache folder.
    Pdfrx.cacheDirectoryPath = (await Directory.systemTemp.createTemp(
      'pdfrx_cache',
    )).path;
  });

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('pdf_repository_test');
    db = AppDatabase(NativeDatabase.memory());
    store = PdfStore(directory: () async => Directory('${temp.path}/pdfs'));
    pdfs = PdfRepository(db, store);
  });

  tearDown(() async {
    await db.close();
    await temp.delete(recursive: true);
  });

  File writePdf(String name, List<(double, double)> pageSizes) =>
      File('${temp.path}/$name')..writeAsBytesSync(minimalPdf(pageSizes));

  test('imports each page of a PDF as a page of the same size', () async {
    final original = writePdf('Lecture 3.pdf', [(720, 540), (595, 842)]);

    final notebook = await pdfs.importPdf(
      original.path,
      fileName: 'Lecture 3.pdf',
    );

    expect(notebook.title, 'Lecture 3');
    final pages = await PageRepository(db).getPages(notebook.id);
    expect(
      [for (final page in pages) (page.width, page.height)],
      [(720, 540), (595, 842)],
    );
    final fileId = pages.first.pdf!.fileId;
    expect(
      [for (final page in pages) page.pdf],
      [
        PdfPageRef(fileId: fileId, index: 0),
        PdfPageRef(fileId: fileId, index: 1),
      ],
    );
    expect(
      pages.map((page) => page.paper),
      everyElement(const PagePaper(style: PaperStyle.blank)),
    );
  });

  test('keeps its own copy of the PDF and leaves the original alone', () async {
    final original = writePdf('Notes.pdf', [(612, 792)]);

    final notebook = await pdfs.importPdf(original.path, fileName: 'Notes.pdf');

    final page = (await PageRepository(db).getPages(notebook.id)).single;
    final copy = File(await pdfs.pathOf(page.pdf!.fileId));
    expect(copy.readAsBytesSync(), original.readAsBytesSync());
    expect(original.existsSync(), isTrue);
  });

  test('refuses files that are not PDFs and keeps nothing of them', () async {
    final text = File('${temp.path}/notes.pdf')..writeAsStringSync('hello');

    await expectLater(
      pdfs.importPdf(text.path, fileName: 'notes.pdf'),
      throwsA(isA<PdfImportException>()),
    );

    expect(await NotebookRepository(db).watchNotebooks().first, isEmpty);
    expect(await store.fileIds(), isEmpty);
  });

  test('cleans up the PDFs of deleted notebooks only', () async {
    final kept = await pdfs.importPdf(
      writePdf('a.pdf', [(612, 792)]).path,
      fileName: 'a.pdf',
    );
    final deleted = await pdfs.importPdf(
      writePdf('b.pdf', [(612, 792)]).path,
      fileName: 'b.pdf',
    );
    final pageRepository = PageRepository(db);
    final keptFile = (await pageRepository.getPages(kept.id)).single.pdf!;
    final deletedFile = (await pageRepository.getPages(deleted.id)).single.pdf!;

    await NotebookRepository(db).deleteNotebook(deleted.id);
    await pdfs.deleteUnusedFiles();

    expect(await store.fileIds(), {keptFile.fileId});
    expect(File(await pdfs.pathOf(deletedFile.fileId)).existsSync(), isFalse);
  });

  test('finds the notebook with the same PDF', () async {
    final notebooks = NotebookRepository(db);
    final lecture = writePdf('Lecture.pdf', [(720, 540), (720, 540)]);
    final again = writePdf('Lecture (1).pdf', [(720, 540), (720, 540)]);
    final other = writePdf('Exam.pdf', [(540, 720), (720, 540)]);
    expect(await pdfs.notebookWith(lecture.path), isNull);

    final first = await pdfs.importPdf(lecture.path, fileName: 'Lecture.pdf');
    final (:notebook, :fileId) = (await pdfs.notebookWith(again.path))!;
    expect((notebook.id, notebook.title), (first.id, 'Lecture'));
    final page = (await PageRepository(db).getPages(first.id)).first;
    expect(fileId, page.pdf!.fileId);
    expect(await pdfs.notebookWith(other.path), isNull);

    // Of two, the one edited last.
    final second = await pdfs.importPdf(again.path, fileName: 'Again.pdf');
    Future<void> edited(String id, DateTime at) =>
        (db.update(db.notebooks)..where((row) => row.id.equals(id))).write(
          NotebooksCompanion(updatedAt: Value(at)),
        );
    await edited(first.id, DateTime.utc(2026, 5));
    await edited(second.id, DateTime.utc(2026, 4));
    expect((await pdfs.notebookWith(lecture.path))!.notebook.id, first.id);

    // Not one in Recently deleted, nor one whose pages from it are gone.
    await notebooks.moveToBin(first.id);
    expect((await pdfs.notebookWith(lecture.path))!.notebook.id, second.id);
    for (final page in await PageRepository(db).getPages(second.id)) {
      await PageRepository(db).deletePage(page.id);
    }
    expect(await pdfs.notebookWith(lecture.path), isNull);
  });

  test('opens kept PDFs to draw any part of a page', () async {
    final notebook = await pdfs.importPdf(
      writePdf('Slides.pdf', [(720, 540)]).path,
      fileName: 'Slides.pdf',
    );
    final fileId = (await PageRepository(db).getPages(notebook.id))
        .single
        .pdf!
        .fileId;

    final pdf = await pdfs.open(fileId);
    addTearDown(pdf.close);
    final page = pdf.pages.single;
    expect(page.size, const Size(720, 540));

    final whole = page.draw(Offset.zero & page.size, 0.5);
    final part = page.draw(const Rect.fromLTWH(10.2, 20.7, 100, 50), 2);

    final wholeImage = (await whole.image)!;
    expect((wholeImage.width, wholeImage.height), (360, 270));
    wholeImage.dispose();
    // Rounded out to whole pixels: 20.4 to 220.4 pixels across becomes 20
    // to 221.
    expect(part.area, const Rect.fromLTRB(10, 20.5, 110.5, 71));
    final partImage = (await part.image)!;
    expect((partImage.width, partImage.height), (201, 101));
    partImage.dispose();
  });

  group('a PDF the app closed at', () {
    late String fileId;
    late PageExport page;

    /// What the app has when it starts again.
    PdfRepository restart() => PdfRepository(
      db,
      PdfStore(
        directory: () async => Directory('${temp.path}/pdfs'),
        exportDirectory: () async => Directory('${temp.path}/exports'),
      ),
    );

    setUp(() async {
      final original = File('${temp.path}/a.pdf')
        ..writeAsBytesSync(minimalPdf(const [(612, 792)], const ['Cells']));
      final notebook = await pdfs.importPdf(original.path, fileName: 'a.pdf');
      fileId = (await PageRepository(db).getPages(notebook.id))
          .single
          .pdf!
          .fileId;
      page = PageExport(
        width: 612,
        height: 792,
        pdf: PdfPageRef(fileId: fileId, index: 0),
      );
      File('${temp.path}/pdfs/reading').writeAsStringSync(fileId);
    });

    test('is read by nothing', () async {
      final pdfs = restart();

      for (final read in [
        () => pdfs.open(fileId),
        () => pdfs.pageTexts(fileId),
        () => pdfs.exportPdf([page], title: 'a'),
        () => pdfs.exportPageImage(page, title: 'a', pageNumber: 1),
      ]) {
        await expectLater(read(), throwsA(isA<PdfLeftOutException>()));
      }
    });

    test('is read again once the user asks for it', () async {
      final pdfs = restart();

      await pdfs.showAgain(fileId);

      for (final pdfs in [pdfs, restart()]) {
        expect(await pdfs.pageTexts(fileId), ['Cells']);
        final pdf = await pdfs.open(fileId);
        final open = pdf.pages.single;
        final image = await open
            .draw(const Rect.fromLTWH(0, 0, 612, 792), 1)
            .image;
        image!.dispose();
        expect(await open.letterBoxes(), hasLength(5));
        expect(await open.links(), isEmpty);
        await pdf.close();
        final path = await pdfs.exportPageImage(
          page,
          title: 'a',
          pageNumber: 1,
        );
        expect(File(path).existsSync(), isTrue);
        expect(await pdfs.exportPdf([page], title: 'a'), endsWith('a.pdf'));
      }
    });

    test('leaves nothing behind once deleted', () async {
      final pdfs = restart();
      await expectLater(pdfs.open(fileId), throwsException);
      await db.delete(db.notebooks).go();

      await pdfs.deleteUnusedFiles();

      expect(Directory('${temp.path}/pdfs').listSync(), isEmpty);
    });
  });

  test('notes which PDF it reads, whatever it reads it for', () async {
    final noted = <String?>[];
    void look() {
      final file = File('${temp.path}/pdfs/reading');
      noted.add(file.existsSync() ? file.readAsStringSync() : null);
    }

    final pdfs = PdfRepository(
      db,
      PdfStore(
        directory: () async => Directory('${temp.path}/pdfs'),
        exportDirectory: () async => Directory('${temp.path}/exports'),
      ),
      reader: _LookingReader(look),
      writer: _LookingWriter(look),
    );
    final original = writePdf('a.pdf', [(612, 792)]);
    final notebook = await pdfs.importPdf(original.path, fileName: 'a.pdf');
    final fileId = (await PageRepository(db).getPages(notebook.id))
        .single
        .pdf!
        .fileId;
    await pdfs.pageTexts(fileId);
    final page = (await pdfs.open(fileId)).pages.single;
    await page.draw(Rect.zero, 1).image;
    await page.drawPng(1);
    await page.drawPixels(Rect.zero, 1);
    await page.pictureShare();
    await page.letterBoxes();
    await page.words();
    await page.links();
    await pdfs.exportPdf([
      PageExport(
        width: 612,
        height: 792,
        pdf: PdfPageRef(fileId: fileId, index: 0),
      ),
    ], title: 'a');

    // Import, texts, open, draw three ways, pictures, letters, words, links
    // and export.
    expect(noted, List.filled(11, fileId));
    look();
    expect(noted.last, isNull);
  });

  test('names notebooks after the file without its extension', () async {
    final pdfs = PdfRepository(db, MemoryPdfStore(), reader: FakePdfReader());

    final notebook = await pdfs.importPdf('/a', fileName: '  Week 1 .PDF');
    final unnamed = await pdfs.importPdf('/b', fileName: '.pdf');

    expect(notebook.title, 'Week 1');
    expect(unnamed.title, isNotEmpty);
  });

  test('exports pages with the PDFs they show', () async {
    final writer = FakePdfWriter();
    final pdfs = PdfRepository(
      db,
      MemoryPdfStore(),
      reader: FakePdfReader(),
      writer: writer,
    );
    final pages = [
      const PageExport(
        width: 10,
        height: 10,
        pdf: PdfPageRef(fileId: 'a', index: 2),
      ),
      const PageExport(width: 10, height: 10),
    ];

    final path = await pdfs.exportPdf(pages, title: 'Week 1: Cells/Tissues');

    expect(path, '/exports/Week 1- Cells-Tissues.pdf');
    final written = writer.writes.single;
    expect(written.pages, pages);
    expect(written.pdfPaths, {'a': '/pdfs/a.pdf'});
    expect(written.path, path);
  });

  test('exports a page as an image drawn from it as a PDF', () async {
    final writer = FakePdfWriter();
    final reader = FakePdfReader();
    final store = MemoryPdfStore();
    final pdfs = PdfRepository(db, store, reader: reader, writer: writer);
    const page = PageExport(
      width: 612,
      height: 792,
      pdf: PdfPageRef(fileId: 'a', index: 2),
    );

    final path = await pdfs.exportPageImage(
      page,
      title: 'Week 1: Cells',
      pageNumber: 3,
    );

    expect(path, '/exports/Week 1- Cells page 3.png');
    final written = writer.writes.single;
    expect(written.pages, [page]);
    expect(written.pdfPaths, {'a': '/pdfs/a.pdf'});
    expect(written.path, '/exports/Week 1- Cells page 3.pdf');
    final opened = reader.opened.single;
    expect((opened.path, opened.closed), (written.path, true));
    expect(opened.pages.single.pngScales, [PdfRepository.imageSize / 792]);
    expect(store.exports[path], FakeOpenPdfPage.png);
  });

  test('names exported files safely', () {
    expect(PdfRepository.exportFileName('  '), 'Untitled notebook.pdf');
    expect(PdfRepository.exportFileName('..hidden'), 'hidden.pdf');
    expect(PdfRepository.exportFileName('a\\b*c?'), 'a-b-c-.pdf');
    expect(PdfRepository.exportFileName('x' * 150), '${'x' * 100}.pdf');
  });
}

/// Does [look] whenever a PDF is read.
class _LookingReader extends FakePdfReader {
  _LookingReader(this.look);

  final void Function() look;

  @override
  Future<List<Size>> pageSizes(String path) {
    look();
    return super.pageSizes(path);
  }

  @override
  Future<List<String>> pageTexts(String path) {
    look();
    return super.pageTexts(path);
  }

  @override
  Future<OpenPdf> open(String path) async {
    look();
    return _LookingPdf(look);
  }
}

class _LookingPdf implements OpenPdf {
  _LookingPdf(void Function() look) : pages = [_LookingPage(look)];

  @override
  final List<OpenPdfPage> pages;

  @override
  Future<void> close() async {}
}

class _LookingPage implements OpenPdfPage {
  _LookingPage(this.look);

  final void Function() look;

  @override
  Size get size => const Size(612, 792);

  Future<T> _looked<T>(T value) async {
    // Drawings start before they're noted, but don't end before.
    await Future<void>.delayed(Duration.zero);
    look();
    return value;
  }

  @override
  PdfDrawing draw(Rect area, double scale) => PdfDrawing(
    area: area,
    scale: scale,
    image: _looked(null),
    onCancel: () {},
  );

  @override
  Future<Uint8List> drawPng(double scale) => _looked(Uint8List(0));

  @override
  Future<PagePixels?> drawPixels(
    Rect area,
    double scale, {
    int quarterTurns = 0,
  }) => _looked(null);

  @override
  Future<double> pictureShare() => _looked(0);

  @override
  Future<List<Rect>> letterBoxes() => _looked(const []);

  @override
  Future<PdfPageWords?> words() => _looked(null);

  @override
  Future<List<PdfPageLink>> links() => _looked(const []);
}

class _LookingWriter extends FakePdfWriter {
  _LookingWriter(this.look);

  final void Function() look;

  @override
  Future<void> write(
    List<PageExport> pages, {
    required Map<String, String> pdfPaths,
    required String path,
  }) {
    look();
    return super.write(pages, pdfPaths: pdfPaths, path: path);
  }
}
