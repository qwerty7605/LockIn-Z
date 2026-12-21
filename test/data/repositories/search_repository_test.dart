import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/handwriting_repository.dart';
import 'package:lockin_z/data/repositories/notebook_repository.dart';
import 'package:lockin_z/data/repositories/notebook_text_repository.dart';
import 'package:lockin_z/data/repositories/page_repository.dart';
import 'package:lockin_z/data/repositories/pdf_repository.dart';
import 'package:lockin_z/data/repositories/search_repository.dart';
import 'package:lockin_z/data/repositories/settings_repository.dart';
import 'package:lockin_z/domain/models/notebook_page.dart';
import 'package:lockin_z/domain/models/page_change.dart';
import 'package:lockin_z/domain/models/page_text.dart';
import 'package:lockin_z/domain/models/stroke.dart';
import 'package:lockin_z/domain/models/text_preferences.dart';
import 'package:material_ui/material_ui.dart' show Size;

import '../../helpers/handwriting.dart';
import '../../helpers/pdf.dart';

void main() {
  late AppDatabase db;
  late NotebookRepository notebooks;
  late PageRepository pages;
  late FakePdfReader pdfReader;
  late PdfRepository pdfs;
  late FakeHandwritingReader handwriting;
  late SearchRepository search;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    notebooks = NotebookRepository(db);
    pages = PageRepository(db);
    pdfReader = FakePdfReader(const [Size(612, 792), Size(612, 792)]);
    pdfs = PdfRepository(db, MemoryPdfStore(), reader: pdfReader);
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

  Stroke writing(String pageId) => Stroke(
    id: 'ink$pageId',
    pageId: pageId,
    tool: StrokeTool.pen,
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
}
