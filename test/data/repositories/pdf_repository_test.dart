import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/notebook_repository.dart';
import 'package:lockin_z/data/repositories/page_repository.dart';
import 'package:lockin_z/data/repositories/pdf_repository.dart';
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
