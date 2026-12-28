import 'dart:math' as math;

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/handwriting_repository.dart';
import 'package:lockin_z/data/repositories/image_repository.dart';
import 'package:lockin_z/data/repositories/notebook_repository.dart';
import 'package:lockin_z/data/repositories/notebook_text_repository.dart';
import 'package:lockin_z/data/repositories/page_repository.dart';
import 'package:lockin_z/data/repositories/picture_words_repository.dart';
import 'package:lockin_z/data/repositories/search_repository.dart';
import 'package:lockin_z/data/repositories/settings_repository.dart';
import 'package:lockin_z/domain/models/page_change.dart';
import 'package:lockin_z/domain/models/page_image.dart';
import 'package:lockin_z/domain/models/page_table.dart';
import 'package:lockin_z/domain/models/page_text.dart';
import 'package:lockin_z/domain/models/schedule_reading.dart';
import 'package:lockin_z/domain/models/stroke.dart';
import 'package:lockin_z/ui/editor/ink/text_layout.dart';
import 'package:lockin_z/ui/editor/view_models/page_ink.dart';
import 'package:lockin_z/ui/editor/view_models/word_places.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/handwriting.dart';
import '../../helpers/images.dart';
import '../../helpers/photos.dart';
import '../../helpers/study.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase db;
  late PageRepository pages;
  late ImageRepository images;
  late FakeTextScanner scanner;
  late FakeHandwritingReader handwriting;
  late FakeScannedPdf pdf;
  late SearchRepository search;
  late String notebookId;
  late int contentReads;
  late WordPlaces places;

  /// A notebook of a PDF whose one page says [pdfText], or is a scan that
  /// says [scan].
  Future<PageInk> open({
    String? pdfText = '',
    List<String> scan = const [],
  }) async {
    pdf = FakeScannedPdf(db, [scan]);
    pdf.reader.texts = [pdfText ?? 'far too much'];
    scanner = FakeTextScanner();
    handwriting = FakeHandwritingReader();
    images = ImageRepository(
      db,
      MemoryImageStore(),
      decoder: FakePictureDecoder(),
    );
    final pictures = PictureWordsRepository(
      db,
      imageRepository: images,
      scanner: scanner,
    );
    search = SearchRepository(
      db,
      notebookRepository: NotebookRepository(db),
      pageRepository: pages,
      notebookTextRepository: NotebookTextRepository(
        pageRepository: pages,
        pdfRepository: pdf.pdfs,
        handwritingRepository: HandwritingRepository(reader: handwriting),
        settingsRepository: SettingsRepository(db),
        pictureWordsRepository: pictures,
      ),
      pictureWordsRepository: pictures,
      pdfScanWordsRepository: pdf.newRepository(),
    );
    notebookId = (await pdf.import()).id;
    contentReads = 0;
    places = WordPlaces(
      search,
      contentOf: (page) {
        contentReads++;
        return pages.getContent(page.pageId);
      },
    );
    final page = (await pages.getPages(notebookId)).single;
    final [pdfPage] = (await pdf.pdfs.open(page.pdf!.fileId)).pages;
    if (pdfText == null) pdf.reader.opened.last.pages.single.text = null;
    return PageInk.unloaded(page, pdfPage: pdfPage);
  }

  /// Reads the page, and finds [query] on it, with what's around each in
  /// what search says.
  Future<List<(String, WordPlace?)>> find(PageInk page, String query) async {
    await search.readChangedPages();
    await search.readScannedPages(onProgress: (_, _) => true);
    final found = await search.findInNotebook(notebookId, query);
    final placed = await places.find(page, query);
    expect(placed, hasLength(found.length), reason: 'one for each match');
    return [
      for (final (index, match) in found.indexed)
        ('${match.before}|${match.match}|${match.after}', placed[index]),
    ];
  }

  PageText typed(
    PageInk page,
    String content, {
    double y = 200,
    double width = 400,
    double rotation = 0,
  }) => PageText(
    id: 'typed at $y',
    pageId: page.pageId,
    content: content,
    fontSize: 10,
    color: 0xFF000000,
    x: 100,
    y: y,
    width: width,
    height: 50,
    rotation: rotation,
    addedAt: DateTime.utc(2026, 12, 27),
  );

  /// A line of handwriting 100 wide and 20 high, 50 from the left.
  Stroke written(PageInk page, double y) => Stroke(
    id: 'written at $y',
    pageId: page.pageId,
    tool: StrokeTool.pen,
    color: 0xFF000000,
    width: 2,
    points: [
      StrokePoint(x: 50, y: y),
      StrokePoint(x: 150, y: y + 20),
    ],
    startedAt: DateTime.utc(2026, 12, 27),
  );

  /// A picture 200 by 100 of [line], which is all across its middle.
  Future<PageImage> picture(
    PageInk page,
    String line, {
    double y = 0,
    double width = 200,
    double height = 100,
    ImageCrop crop = ImageCrop.whole,
    double rotation = 0,
  }) async {
    final file = await images.importBytes(
      notebookId,
      fakeImage(200, 100),
      name: 'Photo $y.png',
    );
    scanner.lines['/images/${file.id}.png'] = [
      ScannedLine.box(line, 0, 40, 200, 60),
    ];
    return PageImage(
      id: 'picture at $y',
      pageId: page.pageId,
      fileId: file.id,
      x: 300,
      y: y,
      width: width,
      height: height,
      crop: crop,
      rotation: rotation,
      addedAt: DateTime.utc(2026, 12, 27),
    );
  }

  Matcher near(Rect box) => rectMoreOrLessEquals(box, epsilon: 0.5);

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    pages = PageRepository(db);
  });
  tearDown(() => db.close());

  test('words in a table are marked in their cells', () async {
    final page = await open();
    final table = fitted(
      typed(
        page,
        'Acid\tsour\nBase\tbitter, not sour',
      ).copyWith(table: PageTable(columns: const [1, 1], rowHeight: 40)),
    );
    await pages.applyChange(PageChange(addedTexts: [table]));

    final found = await find(page, 'sour');
    expect(found, hasLength(2));
    final [first, second] = [for (final (_, place) in found) place!.bounds];
    // Both in the second column, one row below the other.
    for (final bounds in [first, second]) {
      expect(bounds.left, greaterThan(300));
      expect(bounds.right, lessThan(500));
    }
    expect(first.bottom, lessThan(240));
    expect(second.top, greaterThan(240));

    // Over the line between two cells, it's marked in both.
    final [(_, across)] = await find(page, 'acid\tsour');
    expect(across!.boxes, hasLength(2));
  });

  test('each match is where its words are, in the order search has '
      'them', () async {
    final page = await open(pdfText: 'Cells divide.');
    handwriting.answers.addAll(['cells grow', 'more cells']);
    await pages.applyChange(
      PageChange(
        addedTexts: [typed(page, 'cells rest', y: 300)],
        addedStrokes: [written(page, 250), written(page, 400)],
        addedImages: [
          await picture(page, 'cells in a photo', y: 320),
          await picture(page, 'and cells in one', y: 100),
        ],
      ),
    );

    final found = await find(page, 'cells');

    expect([
      for (final (words, _) in found) words.replaceAll(RegExp('….*|^…'), ''),
    ], hasLength(6));
    expect(
      [for (final (_, place) in found) place!.bounds.top.round()],
      [
        100, // The PDF.
        140, // The picture at 100.
        250, // The handwriting.
        302, // The typed text, whose letters start a bit below its top.
        360, // The other picture.
        400, // More handwriting.
      ],
    );
    // The words before each are the ones there.
    expect(
      [for (final (words, _) in found) words.split('|')[2]],
      [
        startsWith(' divide.'),
        startsWith(' in one'),
        startsWith(' grow'),
        startsWith(' rest'),
        startsWith(' in a photo'),
        '',
      ],
    );
    // It was all read once.
    expect(contentReads, 1);
    expect(handwriting.lines, hasLength(2));
    expect(scanner.scanned, hasLength(2));
  });

  test('typed text is marked to the letter, on every line it is on', () async {
    final page = await open();
    // Every letter of the font tests use is a square.
    await pages.applyChange(
      PageChange(addedTexts: [typed(page, 'ab cdef gh', width: 75)]),
    );

    final [(_, one!)] = await find(page, 'DE');
    expect(one.boxes.single.left, closeTo(140, 0.5));
    expect(one.boxes.single.width, closeTo(20, 0.5));

    final [(_, two!)] = await find(page, 'def g');
    expect(two.boxes, hasLength(2));
    expect(two.boxes.first.left, closeTo(140, 0.5));
    expect(two.boxes.first.width, closeTo(30, 0.5));
    expect(two.boxes.last.left, closeTo(100, 0.5));
    expect(two.boxes.last.width, closeTo(10, 0.5));
    expect(two.boxes.last.top, greaterThan(two.boxes.first.top + 9));
  });

  test('what lies turned is marked turned', () async {
    final page = await open();
    const quarter = math.pi / 2;
    await pages.applyChange(
      PageChange(
        addedTexts: [typed(page, 'abcd', width: 100, rotation: quarter)],
        addedImages: [await picture(page, 'abcd', y: 400, rotation: quarter)],
      ),
    );

    final [(_, text!), (_, photo!)] = await find(page, 'ab');

    // The text's box is 100 by 50, with its middle at (150, 225): turned
    // clockwise, its left end comes to the top, and its top to the right.
    expect(text.angle, quarter);
    expect(text.bounds.top, closeTo(175, 0.5));
    expect(text.bounds.height, closeTo(20, 0.5));
    expect(text.bounds.right, closeTo(172.75, 0.5));
    // The photo's middle is at (400, 450). Its line is across its middle.
    expect(photo.bounds, near(const Rect.fromLTRB(390, 350, 410, 450)));
  });

  test('a picture is marked where it shows, at any size and crop', () async {
    final page = await open();
    await pages.applyChange(
      PageChange(
        addedImages: [
          // Its right half, three times as big: the letters "cd".
          await picture(
            page,
            'abcd',
            width: 300,
            height: 300,
            crop: const ImageCrop(0.5, 0, 1, 1),
          ),
        ],
      ),
    );

    final [(_, d!)] = await find(page, 'd');
    expect(d.bounds, near(const Rect.fromLTRB(450, 120, 600, 180)));
    // Half of it is cropped off.
    final [(_, bc!)] = await find(page, 'bc');
    expect(bc.bounds, near(const Rect.fromLTRB(300, 120, 450, 180)));
    final [(_, a)] = await find(page, 'a');
    expect(a, isNull);
  });

  test("a scan's words are marked, after what's written on it", () async {
    final page = await open(scan: ['Osmosis', 'moves water.']);
    await pages.applyChange(
      PageChange(addedTexts: [typed(page, 'my water', y: 700)]),
    );

    final [(_, mine!), (_, scanned!)] = await find(page, 'water');

    expect(mine.bounds.top, closeTo(702, 1));
    expect(scanned.bounds.top, lessThan(40));
    expect(scanned.bounds.left, greaterThan(20));
  });

  test("nothing is marked while the PDF's words are too many, or can't be "
      'read', () async {
    final page = await open(pdfText: null);
    await pages.applyChange(PageChange(addedTexts: [typed(page, 'cells')]));
    await search.readChangedPages();

    // Which of the matches it is can't be told.
    expect(await places.find(page, 'cells'), isEmpty);

    final gone = PageInk.unloaded((await pages.getPages(notebookId)).single);
    places.forget();
    expect(await places.find(gone, 'cells'), isEmpty);
  });

  test('blank words are nowhere', () async {
    final page = await open(pdfText: 'Cells divide.');
    for (final blank in ['', '  ', '\n']) {
      expect(await places.find(page, blank), isEmpty);
    }
    expect(contentReads, 0);
  });

  test('a page is read again once it may have changed', () async {
    final page = await open();
    await pages.applyChange(PageChange(addedTexts: [typed(page, 'cells')]));
    expect(await find(page, 'cells'), hasLength(1));
    await find(page, 'ell');
    expect(contentReads, 1);

    await pages.applyChange(
      PageChange(addedTexts: [typed(page, 'cells', y: 300)]),
    );
    places.forget();
    expect(await find(page, 'cells'), hasLength(2));
    expect(contentReads, 2);
  });
}
