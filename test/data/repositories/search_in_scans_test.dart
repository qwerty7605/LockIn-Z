import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/notebook_repository.dart';
import 'package:lockin_z/data/repositories/page_repository.dart';
import 'package:lockin_z/data/services/pdf_readings.dart';
import 'package:lockin_z/domain/models/notebook.dart';
import 'package:lockin_z/domain/models/notebook_page.dart';
import 'package:lockin_z/domain/models/page_change.dart';
import 'package:lockin_z/domain/models/page_text.dart';

import '../../helpers/photos.dart';
import '../../helpers/study.dart';

void main() {
  late AppDatabase db;
  late PageRepository pages;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    pages = PageRepository(db);
  });
  tearDown(() => db.close());

  /// Enough text of its own that a page is no scan.
  final printed = 'A printed page about osmosis. ' * 12;

  /// What reading reports, going on until [until] pages are done.
  (List<(int, int)>, bool Function(int, int)) progress({int until = 1000}) {
    final seen = <(int, int)>[];
    return (
      seen,
      (done, total) {
        seen.add((done, total));
        return done < until;
      },
    );
  }

  Future<List<(String, int)>> found(
    FakeScannedPdf pdf,
    String words, {
    String? inNotebook,
  }) async {
    final search = searchRepository(db, pdf);
    return [
      for (final match
          in inNotebook == null
              ? await search.search(words)
              : await search.findInNotebook(inNotebook, words))
        ('${match.before}|${match.match}|${match.after}', match.pageIndex),
    ];
  }

  test('finds what scanned pages say once they are read, in page '
      'order', () async {
    final pdf = FakeScannedPdf(db, [
      ['Osmosis', 'moves water.'],
      [],
      ['Diffusion,', 'then osmosis.'],
    ]);
    pdf.reader.texts = ['', printed, ''];
    final notebook = await pdf.import();
    final search = searchRepository(db, pdf);
    await search.readChangedPages();
    expect([for (final (_, page) in await found(pdf, 'osmosis')) page], [1]);

    final (seen, onProgress) = progress();
    expect(await search.readScannedPages(onProgress: onProgress), isTrue);

    expect(seen, [(0, 0), (0, 2), (1, 2), (2, 2)]);
    for (final inNotebook in [null, notebook.id]) {
      final matches = await found(pdf, 'OSMOSIS', inNotebook: inNotebook);
      // A page is there once among all notebooks, and with every place that
      // has it in one of them.
      final inPrint = inNotebook == null ? 1 : 12;
      expect(
        [for (final (_, page) in matches) page],
        [0, ...List.filled(inPrint, 1), 2],
      );
      expect(matches.first.$1, '|Osmosis| moves water.');
      expect(matches.last.$1, 'Diffusion, then |osmosis|.');
    }
    expect(pdf.reader.opened.every((pdf) => pdf.closed), isTrue);
  });

  test('each page is read once, also after starting the app again', () async {
    final pdf = FakeScannedPdf(db, [
      ['Osmosis'],
      [],
    ]);
    pdf.reader.texts = ['', printed];
    await pdf.import();
    final (_, first) = progress();
    await searchRepository(db, pdf).readScannedPages(onProgress: first);

    final (seen, onProgress) = progress();
    expect(
      await searchRepository(db, pdf).readScannedPages(onProgress: onProgress),
      isTrue,
    );

    // It doesn't even open the PDF.
    expect(seen, isEmpty);
    expect(pdf.scanner.scanned, [FakeTextScanner.pagePath(0)]);
  });

  test('stops when told to, and goes on from there', () async {
    final pdf = FakeScannedPdf(db, [
      ['Osmosis'],
      ['Diffusion'],
      ['Mitosis'],
    ]);
    await pdf.import();
    final search = searchRepository(db, pdf);

    final (_, stopping) = progress(until: 1);
    expect(await search.readScannedPages(onProgress: stopping), isFalse);
    expect(await found(pdf, 'osmosis'), hasLength(1));
    expect(await found(pdf, 'diffusion'), isEmpty);
    expect(pdf.reader.opened.every((pdf) => pdf.closed), isTrue);

    final (seen, onProgress) = progress();
    expect(await search.readScannedPages(onProgress: onProgress), isTrue);
    expect(seen, [(0, 0), (0, 2), (1, 2), (2, 2)]);
    expect(pdf.scanner.scanned, [
      for (var page = 0; page < 3; page++) FakeTextScanner.pagePath(page),
    ]);
  });

  test('stopping while it looks for scans keeps what it found out', () async {
    final pdf = FakeScannedPdf(db, [<String>[]]);
    pdf.reader.texts = [printed];
    await pdf.import();
    await pdf.import();
    final search = searchRepository(db, pdf);

    var asked = 0;
    expect(
      await search.readScannedPages(onProgress: (_, _) => ++asked < 2),
      isFalse,
    );
    expect(asked, 2);

    // Only the second PDF is still to be looked at.
    final (seen, onProgress) = progress();
    expect(await search.readScannedPages(onProgress: onProgress), isTrue);
    expect(seen, [(0, 0)]);
    expect(pdf.scanner.scanned, isEmpty);
  });

  test('what the user wrote on a scan comes before what it says', () async {
    final pdf = FakeScannedPdf(db, [
      ['Osmosis moves water.'],
    ]);
    final notebook = await pdf.import();
    await pages.applyChange(
      PageChange(
        addedTexts: [
          PageText(
            id: 'mine',
            pageId: (await pages.getPages(notebook.id)).single.id,
            content: 'My note on osmosis',
            fontSize: 12,
            color: 0xFF000000,
            x: 40,
            y: 40,
            width: 200,
            height: 20,
            addedAt: DateTime.utc(2026, 12, 27),
          ),
        ],
      ),
    );
    final search = searchRepository(db, pdf);
    await search.readChangedPages();
    await search.readScannedPages(onProgress: (_, _) => true);

    expect(await found(pdf, 'osmosis'), [('My note on |osmosis|', 0)]);
    expect(await found(pdf, 'moves'), [('Osmosis |moves| water.', 0)]);
  });

  test('% and _ on a scan are found as they are', () async {
    final pdf = FakeScannedPdf(db, [
      ['100% sure'],
      ['snake_case'],
      ['Plain words'],
    ]);
    await pdf.import();
    await searchRepository(
      db,
      pdf,
    ).readScannedPages(onProgress: (_, _) => true);

    expect(await found(pdf, '%'), [('100|%| sure', 0)]);
    expect(await found(pdf, '_'), [('snake|_|case', 1)]);
  });

  test('a page of a PDF that is there twice is read once, and found on '
      'both', () async {
    final pdf = FakeScannedPdf(db, [
      ['Osmosis'],
    ]);
    final notebook = await pdf.import();
    final page = (await pages.getPages(notebook.id)).single;
    await pages.insertPage(
      NotebookPage(
        id: 'copy',
        notebookId: notebook.id,
        position: 1,
        pdf: page.pdf,
      ),
    );
    await searchRepository(
      db,
      pdf,
    ).readScannedPages(onProgress: (_, _) => true);

    expect(await found(pdf, 'osmosis'), [('|Osmosis|', 0), ('|Osmosis|', 1)]);
    expect(pdf.scanner.scanned, hasLength(1));
  });

  test('reads one notebook if asked, and none in Recently deleted', () async {
    final pdf = FakeScannedPdf(db, [
      ['Osmosis'],
    ]);
    final notebooks = <Notebook>[
      for (var i = 0; i < 3; i++) await pdf.import(),
    ];
    final search = searchRepository(db, pdf);
    await search.readScannedPages(
      onProgress: (_, _) => true,
      notebookId: notebooks.first.id,
    );
    expect(pdf.scanner.scanned, hasLength(1));

    await NotebookRepository(db).moveToBin(notebooks.last.id);
    await search.readScannedPages(onProgress: (_, _) => true);
    expect(pdf.scanner.scanned, hasLength(2));
    expect(await search.search('osmosis'), hasLength(2));
  });

  test('a page that fails is left out until the app starts again', () async {
    final pdf = FakeScannedPdf(db, [
      ['Osmosis'],
      ['Diffusion'],
    ]);
    await pdf.import();
    pdf.scanner.error = Exception('Broken');
    final search = searchRepository(db, pdf);
    await search.readScannedPages(
      onProgress: (done, _) {
        // Only the first page fails.
        if (done == 1) pdf.scanner.error = null;
        return true;
      },
    );
    expect(await found(pdf, 'osmosis'), isEmpty);
    expect(await found(pdf, 'diffusion'), hasLength(1));

    final (seen, onProgress) = progress();
    await search.readScannedPages(onProgress: onProgress);
    expect(seen, isEmpty);

    // As after starting again.
    await searchRepository(
      db,
      pdf,
    ).readScannedPages(onProgress: (_, _) => true);
    expect(await found(pdf, 'osmosis'), hasLength(1));
  });

  test('goes on past a PDF that is left out, and leaves it closed', () async {
    final pdf = FakeScannedPdf(db, [
      ['Osmosis'],
    ]);
    final notebooks = [await pdf.import(), await pdf.import()];
    final fileId = (await pages.getPages(notebooks.last.id)).single.pdf!.fileId;
    // As if the app had closed while reading it.
    final folder = await Directory.systemTemp.createTemp('left_out');
    addTearDown(() => folder.delete(recursive: true));
    File('${folder.path}/$fileId.pdf').createSync();
    File('${folder.path}/reading').writeAsStringSync(fileId);
    pdf.store.readings = PdfReadings(() async => folder);
    final (seen, onProgress) = progress();

    final search = searchRepository(db, pdf);
    expect(await search.readScannedPages(onProgress: onProgress), isTrue);

    expect(seen, [(0, 0), (0, 0), (0, 1), (1, 1)]);
    expect(pdf.reader.opened, hasLength(1));
    expect(
      [for (final match in await search.search('osmosis')) match.notebookId],
      [notebooks.first.id],
    );
  });
}
