import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/handwriting_repository.dart';
import 'package:lockin_z/data/repositories/image_repository.dart';
import 'package:lockin_z/data/repositories/notebook_repository.dart';
import 'package:lockin_z/data/repositories/notebook_text_repository.dart';
import 'package:lockin_z/data/repositories/page_repository.dart';
import 'package:lockin_z/data/repositories/pdf_repository.dart';
import 'package:lockin_z/data/repositories/picture_words_repository.dart';
import 'package:lockin_z/data/repositories/search_repository.dart';
import 'package:lockin_z/data/repositories/settings_repository.dart';
import 'package:lockin_z/data/services/pdf_readings.dart';
import 'package:lockin_z/domain/models/notebook_page.dart';
import 'package:lockin_z/domain/models/page_change.dart';
import 'package:lockin_z/domain/models/page_image.dart';
import 'package:lockin_z/domain/models/page_text.dart';
import 'package:lockin_z/domain/models/schedule_reading.dart';
import 'package:lockin_z/domain/models/stroke.dart';
import 'package:lockin_z/domain/models/text_preferences.dart';
import 'package:material_ui/material_ui.dart' show Rect, Size;

import '../../helpers/handwriting.dart';
import '../../helpers/images.dart';
import '../../helpers/pdf.dart';
import '../../helpers/photos.dart';

void main() {
  late AppDatabase db;
  late NotebookRepository notebooks;
  late PageRepository pages;
  late FakePdfReader pdfReader;
  late MemoryPdfStore pdfStore;
  late PdfRepository pdfs;
  late FakeHandwritingReader handwriting;
  late SearchRepository search;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    notebooks = NotebookRepository(db);
    pages = PageRepository(db);
    pdfReader = FakePdfReader(const [Size(612, 792), Size(612, 792)]);
    pdfStore = MemoryPdfStore();
    pdfs = PdfRepository(db, pdfStore, reader: pdfReader);
    handwriting = FakeHandwritingReader();
    search = SearchRepository(
      db,
      notebookRepository: notebooks,
      pageRepository: pages,
      notebookTextRepository: NotebookTextRepository(
        pageRepository: pages,
        pdfRepository: pdfs,
        handwritingRepository: HandwritingRepository(reader: handwriting),
        settingsRepository: SettingsRepository(db),
      ),
    );
  });
  tearDown(() => db.close());

  var textCount = 0;
  PageText typed(String pageId, String content) => PageText(
    id: 'text${textCount++}',
    pageId: pageId,
    content: content,
    fontSize: 12,
    color: 0xFF000000,
    x: 40,
    y: 40,
    width: 200,
    height: 20,
    addedAt: DateTime.utc(2026, 12, 20),
  );

  Stroke writing(String pageId, {StrokeTool tool = StrokeTool.pen}) => Stroke(
    id: 'ink$pageId',
    pageId: pageId,
    tool: tool,
    color: 0xFF000000,
    width: 2,
    points: const [
      StrokePoint(x: 40, y: 100, pressure: 0.5),
      StrokePoint(x: 140, y: 110, pressure: 0.5, time: 50),
    ],
    startedAt: DateTime.utc(2026, 12, 20),
  );

  test('finds typed text, handwriting and PDF text, page by page', () async {
    final biology = await notebooks.createNotebook('Biology');
    final first = (await pages.getPages(biology.id)).single;
    await pages.applyChange(
      PageChange(
        addedTexts: [typed(first.id, 'The mitochondria makes energy.')],
      ),
    );
    await pages.insertPage(
      NotebookPage(id: 'second', notebookId: biology.id, position: 1),
    );
    await pages.applyChange(PageChange(addedStrokes: [writing('second')]));
    handwriting.answers.add('more Mitochondria notes');
    pdfReader.texts = ['Lecture: mitochondria and cells', ''];
    await pdfs.importPdf('/lecture.pdf', fileName: 'Lecture.pdf');

    final progress = <(int, int)>[];
    await search.readChangedPages(
      onProgress: (done, total) => progress.add((done, total)),
    );
    final matches = await search.search('MITOCHONDRIA');

    expect(progress.last, (4, 4));
    // The PDF notebook was made last, so it's the most recently edited.
    expect(
      [for (final m in matches) (m.notebookTitle, m.pageIndex)],
      [('Lecture', 0), ('Biology', 0), ('Biology', 1)],
    );
    expect(matches[1].before, 'The ');
    expect(matches[1].match, 'mitochondria');
    expect(matches[1].after, ' makes energy.');
    expect(await search.search('nothing like this'), isEmpty);
    expect(await search.search('100%'), isEmpty);
  });

  test('finds words near emoji, and letters that grow in lower case', () async {
    final notebook = await notebooks.createNotebook('Biology');
    final page = (await pages.getPages(notebook.id)).single;
    // What's shown around a match ends in the middle of an emoji.
    for (final (text, before, after) in [
      ('${'🙂' * 30}x cell', '…', ''),
      ('cell x${'🙂' * 30}', '', '…'),
      ('İİİİ cell', 'İİİİ ', ''),
    ]) {
      final box = typed(page.id, text);
      await pages.applyChange(PageChange(addedTexts: [box]));
      await search.readChangedPages();

      final match = (await search.search('CELL')).single;

      expect(match.match, 'cell');
      expect(match.before, startsWith(before));
      expect(match.after, endsWith(after));
      for (final part in [match.before, match.after]) {
        // Half an emoji can't be shown.
        expect(utf8.decode(utf8.encode(part)), part);
      }
      await pages.applyChange(PageChange(removedTexts: [box]));
    }
  });

  test('finds the words in pictures, on pages read before too', () async {
    final notebook = await notebooks.createNotebook('Biology');
    final page = (await pages.getPages(notebook.id)).single;
    final images = ImageRepository(
      db,
      MemoryImageStore(),
      decoder: FakePictureDecoder(),
    );
    final scanner = FakeTextScanner();
    final file = await images.importBytes(
      notebook.id,
      fakeImage(200, 100),
      name: 'Handout.png',
    );
    scanner.lines['/images/${file.id}.png'] = [
      ScannedLine.box('Photosynthesis needs light', 10, 10, 190, 30),
    ];
    await pages.applyChange(
      PageChange(
        addedTexts: [typed(page.id, 'My notes')],
        addedImages: [
          PageImage(
            id: 'handout',
            pageId: page.id,
            fileId: file.id,
            x: 0,
            y: 0,
            width: 200,
            height: 100,
            addedAt: DateTime.utc(2026, 12, 23),
          ),
        ],
      ),
    );
    // As versions of the app that didn't read pictures left it.
    await search.readChangedPages();
    expect(await search.search('photosynthesis'), isEmpty);

    final pictureWords = PictureWordsRepository(
      db,
      imageRepository: images,
      scanner: scanner,
    );
    final updated = SearchRepository(
      db,
      notebookRepository: notebooks,
      pageRepository: pages,
      notebookTextRepository: NotebookTextRepository(
        pageRepository: pages,
        pdfRepository: pdfs,
        handwritingRepository: HandwritingRepository(reader: handwriting),
        settingsRepository: SettingsRepository(db),
        pictureWordsRepository: pictureWords,
      ),
      pictureWordsRepository: pictureWords,
    );
    await updated.readChangedPages();

    final match = (await updated.search('photosynthesis')).single;
    expect(match.notebookTitle, 'Biology');
    expect(match.after, ' needs light My notes');
    expect(await updated.findInNotebook(notebook.id, 'needs'), hasLength(1));
    expect(await updated.search('my notes'), hasLength(1));

    var reads = 0;
    await updated.readChangedPages(onProgress: (_, total) => reads = total);
    expect(reads, 0);
    expect(scanner.scanned, hasLength(1));
  });

  test('reads a page again only once it changes', () async {
    final notebook = await notebooks.createNotebook('Chemistry');
    final page = (await pages.getPages(notebook.id)).single;
    await pages.applyChange(PageChange(addedTexts: [typed(page.id, 'Acids')]));
    await search.readChangedPages();
    expect(await search.search('acids'), hasLength(1));

    var reads = 0;
    await search.readChangedPages(onProgress: (_, total) => reads = total);
    expect(reads, 0);

    await pages.applyChange(PageChange(addedTexts: [typed(page.id, 'Bases')]));
    await search.readChangedPages(onProgress: (_, total) => reads = total);
    expect(reads, 1);
    expect(await search.search('bases'), hasLength(1));
  });

  test('goes on without a PDF that is left out, and reads it once it is '
      'back', () async {
    pdfReader.texts = ['Mitosis', ''];
    final notebook = await pdfs.importPdf('/a.pdf', fileName: 'a.pdf');
    final other = await notebooks.createNotebook('Other');
    final otherPage = (await pages.getPages(other.id)).single.id;
    await pages.applyChange(
      PageChange(addedTexts: [typed(otherPage, 'Mitosis too')]),
    );
    final fileId = (await pages.getPages(notebook.id)).first.pdf!.fileId;
    final folder = await Directory.systemTemp.createTemp('left_out');
    addTearDown(() => folder.delete(recursive: true));
    File('${folder.path}/$fileId.pdf').createSync();
    File('${folder.path}/reading').writeAsStringSync(fileId);
    pdfStore.readings = PdfReadings(() async => folder);

    await search.readChangedPages();
    expect(
      [for (final match in await search.search('mitosis')) match.notebookTitle],
      ['Other'],
    );

    await pdfs.showAgain(fileId);
    await search.readChangedPages();
    expect(
      {for (final match in await search.search('mitosis')) match.notebookTitle},
      {'a', 'Other'},
    );
  });

  test("doesn't wait to hear about handwriting when there's nothing to "
      'read', () async {
    final notebook = await notebooks.createNotebook('Chemistry');
    final page = (await pages.getPages(notebook.id)).single;
    await pages.applyChange(PageChange(addedTexts: [typed(page.id, 'Acids')]));
    await search.readChangedPages();
    expect(handwriting.asked, 1);

    // As ML Kit does while it reads a scanned page.
    handwriting.wait = Completer<void>().future;
    expect(await search.readChangedPages(), isFalse);
    expect(await search.readChangedPages(notebookId: notebook.id), isFalse);
    expect(await search.search('acids'), hasLength(1));
    expect(handwriting.asked, 1);
  });

  test('leaves out notebooks in Recently deleted', () async {
    final notebook = await notebooks.createNotebook('Old');
    final page = (await pages.getPages(notebook.id)).single;
    await pages.applyChange(PageChange(addedTexts: [typed(page.id, 'Atoms')]));
    await search.readChangedPages();
    await notebooks.moveToBin(notebook.id);

    expect(await search.search('atoms'), isEmpty);
  });

  test('says when handwriting needs its language, and reads it once it '
      'is on the phone', () async {
    final notebook = await notebooks.createNotebook('Notes');
    final page = (await pages.getPages(notebook.id)).single;
    await pages.applyChange(PageChange(addedStrokes: [writing(page.id)]));
    await SettingsRepository(db)
        .setTextPreferences(const TextPreferences(language: 'fil-Latn'));

    expect(await search.readChangedPages(), isTrue);
    expect(await search.search('kumusta'), isEmpty);

    handwriting.ready.add('fil-Latn');
    handwriting.answers.add('Kumusta');
    expect(await search.readChangedPages(), isFalse);
    expect(await search.search('kumusta'), hasLength(1));
  });

  test('finds every place in a notebook, in the order its words are '
      'read', () async {
    pdfReader.texts = ['A cell. Cells divide.', 'No match'];
    final notebook = await pdfs.importPdf('/a.pdf', fileName: 'a.pdf');
    final [first, second] = await pages.getPages(notebook.id);
    handwriting.answers.add('my CELL notes');
    await pages.applyChange(
      PageChange(
        addedTexts: [
          // Below the handwriting, though it was added first.
          typed(first.id, 'cell wall and cell membrane').copyWith(y: 300),
          typed(second.id, 'plant cell'),
        ],
        addedStrokes: [writing(first.id)],
      ),
    );
    await search.readChangedPages(notebookId: notebook.id);

    final found = await search.findInNotebook(notebook.id, 'cell');

    expect(
      [for (final m in found) (m.pageIndex, m.nth, m.match, m.after)],
      [
        (0, 0, 'cell', '. Cells divide. my CELL notes cell wall …'),
        (0, 1, 'Cell', 's divide. my CELL notes cell wall and ce…'),
        (0, 2, 'CELL', ' notes cell wall and cell membrane'),
        (0, 3, 'cell', ' wall and cell membrane'),
        (0, 4, 'cell', ' membrane'),
        (1, 0, 'cell', ''),
      ],
    );
    // Each page comes once among all notebooks.
    expect(
      [for (final m in await search.search('cell')) (m.pageIndex, m.nth)],
      [(0, 0), (1, 0)],
    );
  });

  test('finds no more on a page than anyone steps through', () async {
    final notebook = await notebooks.createNotebook('Biology');
    final page = (await pages.getPages(notebook.id)).single;
    await pages.applyChange(
      PageChange(addedTexts: [typed(page.id, 'e' * 5000)]),
    );
    await search.readChangedPages();

    final found = await search.findInNotebook(notebook.id, 'E');

    expect(found, hasLength(SearchRepository.mostOnPage));
    expect(found.last.nth, SearchRepository.mostOnPage - 1);
  });

  group('where handwriting is', () {
    late String pageId;

    setUp(() async {
      final notebook = await notebooks.createNotebook('Biology');
      pageId = (await pages.getPages(notebook.id)).single.id;
      await pages.applyChange(PageChange(addedStrokes: [writing(pageId)]));
      handwriting.answers.add('cells');
      await search.readChangedPages();
    });

    test('is kept with the words', () async {
      final line = (await search.handwritingOn(pageId)).single;

      expect(line.text, 'cells');
      expect(line.boxes.single, const Rect.fromLTRB(40, 100, 140, 110));
      expect(handwriting.lines, hasLength(1));
    });

    test("isn't known while its language isn't on the phone", () async {
      handwriting.ready.clear();
      await pages.applyChange(PageChange(addedStrokes: [writing(pageId)]));
      expect(await search.readChangedPages(), isTrue);
      expect(await search.handwritingOn(pageId), isEmpty);

      // Once it is, without any change to the page.
      handwriting
        ..ready.add('en')
        ..answers.addAll(['cells', 'cells']);
      expect(await search.readChangedPages(), isFalse);
      expect(await search.handwritingOn(pageId), isNotEmpty);
    });

    test('is none on a page nobody read yet', () async {
      expect(await search.handwritingOn('another page'), isEmpty);
    });
  });

  test('blank handwriting takes no words with it', () async {
    final notebook = await notebooks.createNotebook('Biology');
    final page = (await pages.getPages(notebook.id)).single;
    await pages.applyChange(
      PageChange(
        addedStrokes: [writing(page.id)],
        addedTexts: [typed(page.id, 'Cells')],
      ),
    );
    handwriting.answers.add(' ');
    await search.readChangedPages();
    expect(await search.search('cells'), hasLength(1));
  });
}
