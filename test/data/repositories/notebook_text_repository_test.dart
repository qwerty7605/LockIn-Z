import 'package:drift/native.dart';
import 'package:flutter/services.dart' show PlatformException;
import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/handwriting_repository.dart';
import 'package:lockin_z/data/repositories/notebook_repository.dart';
import 'package:lockin_z/data/repositories/notebook_text_repository.dart';
import 'package:lockin_z/data/repositories/page_repository.dart';
import 'package:lockin_z/data/repositories/pdf_repository.dart';
import 'package:lockin_z/data/repositories/pdf_scan_words_repository.dart';
import 'package:lockin_z/data/repositories/picture_words_repository.dart';
import 'package:lockin_z/data/repositories/settings_repository.dart';
import 'package:lockin_z/domain/models/notebook_page.dart';
import 'package:lockin_z/domain/models/notebook_text.dart';
import 'package:lockin_z/domain/models/page_change.dart';
import 'package:lockin_z/domain/models/page_text.dart';
import 'package:lockin_z/domain/models/stroke.dart';
import 'package:lockin_z/domain/models/text_preferences.dart';
import 'package:material_ui/material_ui.dart' show Size;

import '../../helpers/handwriting.dart';
import '../../helpers/pdf.dart';
import '../../helpers/study.dart';

void main() {
  late AppDatabase db;
  late PageRepository pages;
  late FakePdfReader pdfReader;
  late PdfRepository pdfs;
  late FakeHandwritingReader handwriting;
  late NotebookTextRepository notebookText;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    pages = PageRepository(db);
    pdfReader = FakePdfReader(const [Size(612, 792), Size(612, 792)]);
    pdfs = PdfRepository(db, MemoryPdfStore(), reader: pdfReader);
    handwriting = FakeHandwritingReader();
    notebookText = NotebookTextRepository(
      pageRepository: pages,
      pdfRepository: pdfs,
      handwritingRepository: HandwritingRepository(reader: handwriting),
      settingsRepository: SettingsRepository(db),
    );
  });
  tearDown(() => db.close());

  PageText typed(String pageId, String content, {required double y}) =>
      PageText(
        id: content,
        pageId: pageId,
        content: content,
        fontSize: 12,
        color: 0xFF000000,
        x: 40,
        y: y,
        width: 200,
        height: 20,
        addedAt: DateTime.utc(2026, 12, 19),
      );

  Stroke writing(String pageId, {required double y}) => Stroke(
    id: 'ink$y',
    pageId: pageId,
    tool: StrokeTool.pen,
    color: 0xFF000000,
    width: 2,
    points: [
      StrokePoint(x: 40, y: y, pressure: 0.5),
      StrokePoint(x: 140, y: y + 10, pressure: 0.5, time: 50),
    ],
    startedAt: DateTime.utc(2026, 12, 19),
  );

  test(
    'reads typed text and handwriting from the top down, page by page',
    () async {
      final notebook = await NotebookRepository(db).createNotebook('Biology');
      final first = (await pages.getPages(notebook.id)).single;
      await pages.applyChange(
        PageChange(
          addedTexts: [
            typed(first.id, 'Bottom', y: 500),
            typed(first.id, 'Top', y: 50),
          ],
          addedStrokes: [writing(first.id, y: 200)],
        ),
      );
      await pages.insertPage(
        NotebookPage(id: 'second', notebookId: notebook.id, position: 1),
      );
      final second = (await pages.getPages(notebook.id))[1];
      await pages.applyChange(
        PageChange(addedTexts: [typed(second.id, ' ', y: 10)]),
      );
      await pages.insertPage(
        NotebookPage(id: 'third', notebookId: notebook.id, position: 2),
      );
      final third = (await pages.getPages(notebook.id))[2];
      await pages.applyChange(
        PageChange(addedTexts: [typed(third.id, 'Last', y: 10)]),
      );
      handwriting.answers.add('Middle, by hand');

      final text = await notebookText.read(notebook.id);

      expect(text.text, 'Page 1\nTop\nMiddle, by hand\nBottom\n\nPage 3\nLast');
      expect(text.handwritingUnread, isFalse);
      expect(text.cutShort, isFalse);
      // The pages with words, and how much each has.
      expect(text.pages, [
        (number: 1, length: 'Top\nMiddle, by hand\nBottom'.length),
        (number: 3, length: 'Last'.length),
      ]);
    },
  );

  test("leaves out handwriting whose language isn't on the phone", () async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    final page = (await pages.getPages(notebook.id)).single;
    await pages.applyChange(
      PageChange(
        addedTexts: [typed(page.id, 'Typed', y: 50)],
        addedStrokes: [writing(page.id, y: 200)],
      ),
    );
    await SettingsRepository(db)
        .setTextPreferences(const TextPreferences(language: 'fil-Latn'));

    final text = await notebookText.read(notebook.id);

    expect(text.text, 'Page 1\nTyped');
    expect(text.handwritingUnread, isTrue);
    expect(handwriting.lines, isEmpty);
  });

  test('tells when handwriting needs its language first', () async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    Future<bool> isUnread() => notebookText.hasUnreadHandwriting(notebook.id);

    handwriting.ready.clear();
    expect(await isUnread(), isFalse);
    // The language isn't even looked for without any handwriting.
    expect(handwriting.asked, 0);

    await writeByHand(db, notebook.id);
    expect(await isUnread(), isTrue);

    // A phone that can't tell wouldn't download it either.
    handwriting.wait = Future.error(PlatformException(code: 'none'))..ignore();
    expect(await isUnread(), isFalse);
    handwriting.wait = null;

    handwriting.ready.add('en');
    expect(await isUnread(), isFalse);
  });

  test("puts a PDF page's text before what's written on it", () async {
    pdfReader.texts = ['Lecture 3: Cells', ''];
    final notebook = await pdfs.importPdf(
      '/lecture.pdf',
      fileName: 'Lecture 3.pdf',
    );
    final first = (await pages.getPages(notebook.id)).first;
    await pages.applyChange(
      PageChange(addedTexts: [typed(first.id, 'Exam!', y: 10)]),
    );

    final text = await notebookText.read(notebook.id);

    expect(text.text, 'Page 1\nLecture 3: Cells\nExam!');
  });

  group('the words in pictures', () {
    NotebookTextRepository reading(PictureWordsRepository pictureWords) =>
        NotebookTextRepository(
          pageRepository: pages,
          pdfRepository: pdfs,
          handwritingRepository: HandwritingRepository(reader: handwriting),
          settingsRepository: SettingsRepository(db),
          pictureWordsRepository: pictureWords,
        );

    test('are read where the picture is among the notes', () async {
      final notebook = await NotebookRepository(db).createNotebook('Biology');
      final page = (await pages.getPages(notebook.id)).single;
      final (photos, _) = await placePhoto(db, notebook.id, [
        'Cell parts',
        'The nucleus',
      ], y: 100);
      await pages.applyChange(
        PageChange(
          addedTexts: [
            typed(page.id, 'Lecture 3', y: 50),
            typed(page.id, 'Exam!', y: 140),
          ],
        ),
      );

      final text = await reading(photos).read(notebook.id);

      const words = 'Lecture 3\nCell parts\nThe nucleus\nExam!';
      expect(text.text, 'Page 1\n$words');
      expect(text.pages, [(number: 1, length: words.length)]);
      expect(text.hasPictures, isTrue);
    });

    test('are enough to study from', () async {
      final notebook = await NotebookRepository(db).createNotebook('Handout');
      final (photos, _) = await placePhoto(db, notebook.id, ['Osmosis']);
      expect((await reading(photos).read(notebook.id)).text, 'Page 1\nOsmosis');
    });

    test('may be none', () async {
      final notebook = await NotebookRepository(db).createNotebook('Cats');
      final (photos, _) = await placePhoto(db, notebook.id, const []);
      final text = await reading(photos).read(notebook.id);
      expect(text.isEmpty, isTrue);
      expect(text.hasPictures, isTrue);
    });
  });

  group('the words on scanned pages of a PDF', () {
    /// Every progress told while reading [notebookId] of [pdf], and its text.
    Future<(NotebookText, List<ScanProgress?>)> readScans(
      FakeScannedPdf pdf,
      String notebookId, {
      PdfScanWordsRepository? words,
    }) async {
      final progress = <ScanProgress?>[];
      final text =
          await NotebookTextRepository(
            pageRepository: pages,
            pdfRepository: pdf.pdfs,
            handwritingRepository: HandwritingRepository(reader: handwriting),
            settingsRepository: SettingsRepository(db),
            pdfScanWordsRepository: words ?? pdf.newRepository(),
          ).read(
            notebookId,
            onScan: (page) {
              progress.add(page);
              return true;
            },
          );
      return (text, progress);
    }

    test("take the place of the PDF's own", () async {
      final scan = FakeScannedPdf(db, [
        const [],
        ['Osmosis moves water', 'through a membrane.'],
        const [],
      ]);
      scan.reader.texts = ['Lecture 3: Cells ' * 20];
      final notebook = await scan.import();
      final second = (await pages.getPages(notebook.id))[1];
      await pages.applyChange(
        PageChange(addedTexts: [typed(second.id, 'Exam!', y: 10)]),
      );

      final (text, progress) = await readScans(scan, notebook.id);

      expect(
        text.text,
        'Page 1\n${'Lecture 3: Cells ' * 20}\n\n'
        'Page 2\nOsmosis moves water\nthrough a membrane.\nExam!',
      );
      expect(text.pages.map((page) => page.number), [1, 2]);
      expect(text.hasPictures, isTrue);
      // The first page isn't a scan.
      expect(progress, [(page: 2, pages: 3), (page: 3, pages: 3), null]);

      final (again, noProgress) = await readScans(scan, notebook.id);
      expect(again.text, text.text);
      expect(noProgress, [null]);
    });

    test("are only read as far as the AI gets them", () async {
      const length = NotebookTextRepository.maxLength;
      const most = PdfScanWordsRepository.maxLength;
      final scan = FakeScannedPdf(
        db,
        List.filled(length ~/ most + 5, ['a' * most]),
      );
      final notebook = await scan.import();

      final (text, _) = await readScans(scan, notebook.id);

      expect(text.cutShort, isTrue);
      expect(text.text.length, length);
      expect(scan.scanner.scanned, hasLength(length ~/ most));
      expect(scan.reader.opened.single.closed, isTrue);
    });

    test('are nothing when none can be read', () async {
      final scan = FakeScannedPdf(db, [const []]);
      final notebook = await scan.import();
      final (text, _) = await readScans(scan, notebook.id);
      expect(text.isEmpty, isTrue);
      expect(text.hasPictures, isTrue);
    });
  });

  test('cuts off what the AI could not read at once', () async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    final page = (await pages.getPages(notebook.id)).single;
    await pages.applyChange(
      PageChange(
        addedTexts: [
          typed(page.id, 'a' * (NotebookTextRepository.maxLength + 10), y: 1),
        ],
      ),
    );

    final text = await notebookText.read(notebook.id);

    expect(text.cutShort, isTrue);
    expect(text.text.length, NotebookTextRepository.maxLength);
  });

  test('counts only the words before the cut', () async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    final first = (await pages.getPages(notebook.id)).single;
    const length = NotebookTextRepository.maxLength;
    await pages.applyChange(
      PageChange(addedTexts: [typed(first.id, 'a' * (length - 30), y: 1)]),
    );
    for (final position in [1, 2]) {
      await pages.insertPage(
        NotebookPage(
          id: 'page $position',
          notebookId: notebook.id,
          position: position,
        ),
      );
      await pages.applyChange(
        PageChange(
          addedTexts: [typed('page $position', '$position' * 100, y: 1)],
        ),
      );
    }

    final text = await notebookText.read(notebook.id);

    expect(text.cutShort, isTrue);
    // "Page 1\n", the first page's words, "\n\nPage 2\n", then what fits
    // of the second; the third is left out.
    expect(text.pages, [
      (number: 1, length: length - 30),
      (number: 2, length: 30 - 'Page 1\n'.length - '\n\nPage 2\n'.length),
    ]);
  });

  group('with only some of the pages asked for', () {
    test('reads those, by their own numbers', () async {
      final notebook = await notebookWithPages(db, [
        'Cells',
        'Osmosis',
        'Diffusion',
        'Enzymes',
      ]);

      Future<NotebookText> read(int first, int last) =>
          notebookText.read(notebook.id, range: (first: first, last: last));

      final some = await read(2, 3);
      expect(some.text, 'Page 2\nOsmosis\n\nPage 3\nDiffusion');
      expect(some.pages.map((page) => page.number), [2, 3]);
      expect(some.cutShort, isFalse);
      expect((await read(4, 4)).text, 'Page 4\nEnzymes');
      expect(
        (await read(1, 4)).text,
        (await notebookText.read(notebook.id)).text,
      );
      expect((await read(5, 9)).isEmpty, isTrue);
    });

    test('scans no others, which can take minutes', () async {
      final scan = FakeScannedPdf(db, [
        ['Cells'],
        ['Osmosis'],
        ['Diffusion'],
        ['Enzymes'],
      ]);
      final notebook = await scan.import();
      final progress = <ScanProgress?>[];

      final text =
          await NotebookTextRepository(
            pageRepository: pages,
            pdfRepository: scan.pdfs,
            handwritingRepository: HandwritingRepository(reader: handwriting),
            settingsRepository: SettingsRepository(db),
            pdfScanWordsRepository: scan.newRepository(),
          ).read(
            notebook.id,
            range: (first: 3, last: 4),
            onScan: (page) {
              progress.add(page);
              return true;
            },
          );

      expect(text.text, 'Page 3\nDiffusion\n\nPage 4\nEnzymes');
      expect(scan.scanner.scanned, hasLength(2));
      // Counted among those asked for.
      expect(progress, [(page: 1, pages: 2), (page: 2, pages: 2), null]);
    });

    test('gets to pages the AI could not read after all before them', () async {
      final notebook = await notebookWithPages(db, [
        'a' * NotebookTextRepository.maxLength,
        'Osmosis',
      ]);

      final all = await notebookText.read(notebook.id);
      expect(all.cutShort, isTrue);
      expect(all.text, isNot(contains('Osmosis')));
      final last = await notebookText.read(
        notebook.id,
        range: (first: 2, last: 2),
      );
      expect(last.text, 'Page 2\nOsmosis');
      expect(last.cutShort, isFalse);
    });
  });

  test('knows how many pages there are, and if some are a PDF', () async {
    final notebook = await notebookWithPages(db, ['Cells', 'Osmosis']);
    expect(await notebookText.pagesOf(notebook.id), (count: 2, hasPdf: false));
    final pdf = await pdfs.importPdf('/book.pdf', fileName: 'Book.pdf');
    expect(await notebookText.pagesOf(pdf.id), (count: 2, hasPdf: true));
  });

  group('about how many tokens there are', () {
    Future<int> tokensOf(
      String notebookId, [
      PageRange pages = (first: 1, last: 99),
    ]) async => (await notebookText.sizeOf(notebookId)).tokens(pages);

    Future<int> aboutTyped(String text) async {
      final notebook = await NotebookRepository(db).createNotebook('Biology');
      final page = (await pages.getPages(notebook.id)).single;
      await pages.applyChange(
        PageChange(addedTexts: [typed(page.id, text, y: 10)]),
      );
      return tokensOf(notebook.id);
    }

    test('goes by the pages asked for', () async {
      final notebook = await notebookWithPages(db, [
        'a' * 400,
        'b' * 800,
        'c' * 1200,
      ]);
      expect(await tokensOf(notebook.id), 600);
      expect(await tokensOf(notebook.id, (first: 1, last: 1)), 100);
      expect(await tokensOf(notebook.id, (first: 2, last: 3)), 500);
    });

    test('tells where the AI would stop', () async {
      const longest = NotebookTextRepository.maxLength;
      final notebook = await notebookWithPages(db, [
        'a' * (longest ~/ 2),
        'b' * (longest ~/ 2),
        'c' * (longest ~/ 2),
        'd' * 100,
      ]);
      final size = await notebookText.sizeOf(notebook.id);
      expect(size.stopsAt((first: 1, last: 4)), 3);
      expect(size.stopsAt((first: 1, last: 2)), isNull);
      expect(size.stopsAt((first: 2, last: 4)), 4);
      expect(size.stopsAt((first: 3, last: 4)), isNull);
      expect(size.tokens((first: 1, last: 4)), longest ~/ 4);
    });

    test('goes by the letters, more in other alphabets', () async {
      expect(await aboutTyped('a' * 400), 100);
      expect(await aboutTyped('д' * 400), 200);
      expect(await aboutTyped('水' * 400), 300);
    });

    test('is never more than the AI gets', () async {
      const longest = NotebookTextRepository.maxLength;
      expect(await aboutTyped('a' * longest), longest ~/ 4);
      expect(await aboutTyped('a' * (longest * 2)), longest ~/ 4);
    });

    test('is nothing in an empty notebook, or one that is gone', () async {
      final notebook = await NotebookRepository(db).createNotebook('Biology');
      expect(await tokensOf(notebook.id), 0);
      expect(await tokensOf('gone'), 0);
    });

    test('is told without reading handwriting', () async {
      final notebook = await NotebookRepository(db).createNotebook('Biology');
      final page = (await pages.getPages(notebook.id)).single;
      await pages.applyChange(
        PageChange(
          addedStrokes: [
            for (var i = 0; i < 8; i++) writing(page.id, y: 9.0 * i),
          ],
        ),
      );

      expect(await tokensOf(notebook.id), 2);
      expect(handwriting.lines, isEmpty);
    });

    test('counts a scanned page as a page of print', () async {
      pdfReader.texts = ['Cells and tissues. ' * 40, ''];
      final notebook = await pdfs.importPdf(
        '/lecture.pdf',
        fileName: 'Lecture 3.pdf',
      );
      expect(await tokensOf(notebook.id), (19 * 40 + 1700) ~/ 4);
    });
  });
}
