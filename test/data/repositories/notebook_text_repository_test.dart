import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/handwriting_repository.dart';
import 'package:lockin_z/data/repositories/notebook_repository.dart';
import 'package:lockin_z/data/repositories/notebook_text_repository.dart';
import 'package:lockin_z/data/repositories/page_repository.dart';
import 'package:lockin_z/data/repositories/pdf_repository.dart';
import 'package:lockin_z/data/repositories/picture_words_repository.dart';
import 'package:lockin_z/data/repositories/settings_repository.dart';
import 'package:lockin_z/domain/models/notebook_page.dart';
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
}
