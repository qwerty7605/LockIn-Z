import 'dart:async';
import 'dart:math' as math;

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/notebook_repository.dart';
import 'package:lockin_z/data/repositories/page_repository.dart';
import 'package:lockin_z/data/repositories/pdf_scan_words_repository.dart';
import 'package:lockin_z/data/services/pdf_readings.dart';
import 'package:lockin_z/domain/models/notebook_page.dart';
import 'package:lockin_z/domain/models/notebook_text.dart';
import 'package:lockin_z/domain/models/schedule_reading.dart';
import 'package:material_ui/material_ui.dart' show Offset, Rect, Size;

import '../../helpers/photos.dart';
import '../../helpers/study.dart';

void main() {
  late AppDatabase db;

  setUp(() => db = AppDatabase(NativeDatabase.memory()));
  tearDown(() => db.close());

  /// Makes a notebook of [pdf], and returns its pages.
  Future<List<PdfPageRef>> import(FakeScannedPdf pdf) async => [
    for (final page in await PageRepository(
      db,
    ).getPages((await pdf.import()).id))
      page.pdf!,
  ];

  /// The words [repository] has for each of [pages] of [pdf].
  Future<List<String>> read(
    FakeScannedPdf pdf,
    List<PdfPageRef> pages, {
    PdfScanWordsRepository? repository,
  }) async {
    final texts = await pdf.reader.pageTexts('');
    final reader = (repository ?? pdf.newRepository()).start();
    try {
      return [
        for (final page in pages) await reader.wordsOn(page, texts[page.index]),
      ];
    } finally {
      await reader.close();
    }
  }

  test('a scanned page is read once, and the PDF opened once', () async {
    final pdf = FakeScannedPdf(db, [
      ['Osmosis', 'moves water.'],
      ['Diffusion'],
    ]);
    final pages = await import(pdf);

    // The second time is as after starting the app again.
    for (var start = 0; start < 2; start++) {
      expect(await read(pdf, pages), ['Osmosis\nmoves water.', 'Diffusion']);
    }

    expect(pdf.scanner.scanned, [
      FakeTextScanner.pagePath(0),
      FakeTextScanner.pagePath(1),
    ]);
    expect(pdf.reader.opened.single.closed, isTrue);
  });

  test('pages of any shape are drawn with about as many pixels', () async {
    const sizes = {
      'A4': Size(595, 842),
      'a photo as big as its pixels': Size(3000, 4000),
      'a tiny page': Size(10, 14),
      'a book lying open': Size(842, 595),
      "a phone's screen": Size(1080, 2400),
      'a wide picture': Size(9000, 1000),
    };
    final pdf = FakeScannedPdf(
      db,
      List.filled(sizes.length, const []),
      sizes: sizes.values.toList(),
    );
    await read(pdf, await import(pdf));

    for (final (index, MapEntry(key: name, value: size))
        in sizes.entries.indexed) {
      final drawing =
          pdf.reader.opened.single.pages[index].pixelDrawings.single;
      expect(drawing.area, Offset.zero & size);
      final drawn = size * drawing.scale;
      expect(
        drawn.width * drawn.height,
        closeTo(PdfScanWordsRepository.pixels, 1),
        reason: name,
      );
    }
  });

  test('a long page is read in pieces, each line once', () async {
    const size = Size(500, 2175);
    // Three pieces of 775 points, of which each shares 75 with the next.
    const tops = [0.0, 700.0, 1400.0];
    final scale = math.sqrt(PdfScanWordsRepository.pixels / (500 * 775));
    final pdf = FakeScannedPdf(db, [const []], sizes: const [size]);
    // A line every 25 points, 20 high; some are cut off by a piece's edge.
    for (final (part, top) in tops.indexed) {
      pdf.scanner.lines[FakeTextScanner.pagePath(0, part: part)] = [
        for (var y = 0.0; y < size.height; y += 25)
          if (y + 20 > top && y < top + 775)
            ScannedLine(
              y < top || y + 20 > top + 775 ? 'cut' : 'line at ${y.round()}',
              x: 0,
              y: (y + 10 - top) * scale,
              width: 9,
              height: 20 * scale,
            ),
      ];
    }

    final words = await read(pdf, await import(pdf));

    expect(words.single.split('\n'), [
      for (var y = 0; y < size.height; y += 25) 'line at $y',
    ]);
    final drawings = pdf.reader.opened.single.pages.single.pixelDrawings;
    for (final (index, drawing) in drawings.indexed) {
      expect(
        drawing.area,
        rectMoreOrLessEquals(Rect.fromLTWH(0, tops[index], 500, 775)),
      );
      expect(drawing.scale, closeTo(scale, 0.001));
    }
  });

  test('a ribbon of a page is read in no more than so many pieces', () async {
    for (final (size, count) in const [
      (Size(10, 14400), PdfScanWordsRepository.mostPieces),
      // Lines of words can't be cut across.
      (Size(14400, 1), 1),
    ]) {
      final pdf = FakeScannedPdf(db, [const []], sizes: [size]);
      await read(pdf, await import(pdf));

      final drawings = pdf.reader.opened.single.pages.single.pixelDrawings;
      expect(drawings, hasLength(count));
      expect(drawings.last.area.bottomRight.dx, size.width);
      expect(drawings.last.area.bottomRight.dy, closeTo(size.height, 0.001));
      for (final drawing in drawings) {
        expect(
          drawing.area.longestSide * drawing.scale,
          lessThanOrEqualTo(PdfScanWordsRepository.longestSide + 0.001),
        );
      }
    }
  });

  test('a page with words of its own is left as it is', () async {
    final pdf = FakeScannedPdf(db, [
      ['Read by the phone' * 100],
    ]);
    final words = 'photosynthesis ' * 20;
    pdf.reader
      ..texts = [words]
      ..pictureShares = [1];

    expect(await read(pdf, await import(pdf)), [words]);
    expect(pdf.reader.opened, isEmpty);
  });

  test("an app's name on every page doesn't stand for the page", () async {
    const mark = 'Scanned with CamScanner';
    final pdf = FakeScannedPdf(db, [
      ['Osmosis is the movement of water', 'through a membrane.', mark],
      // A page with nothing else on it.
      [mark],
    ]);
    pdf.reader
      ..texts = [mark, mark]
      ..pictureShares = [1, 1];

    expect(await read(pdf, await import(pdf)), [
      'Osmosis is the movement of water\nthrough a membrane.\n$mark',
      mark,
    ]);
  });

  test("a page with few words isn't read if it's no scan", () async {
    final pdf = FakeScannedPdf(db, [
      ['Chapter 3', 'What the school is called, in its logo'],
    ]);
    pdf.reader
      ..texts = ['Chapter 3']
      ..pictureShares = [0.2];
    final pages = await import(pdf);

    for (var start = 0; start < 2; start++) {
      expect(await read(pdf, pages), ['Chapter 3']);
    }

    expect(pdf.scanner.scanned, isEmpty);
    // It's looked at once.
    expect(pdf.reader.opened, hasLength(1));
  });

  test("a blank page isn't read again", () async {
    final pdf = FakeScannedPdf(db, [const []]);
    final pages = await import(pdf);

    for (var start = 0; start < 2; start++) {
      expect(await read(pdf, pages), ['']);
    }

    expect(pdf.scanner.scanned, hasLength(1));
  });

  test('pages lying on their side are turned before they are read', () async {
    final pdf = FakeScannedPdf(db, List.filled(4, const []));
    List<ScannedLine> lines(List<String> words, double angle) => [
      for (final line in words)
        ScannedLine(line, x: 0, y: 0, width: 9, height: 1, angle: angle),
    ];
    String path(int page, int turns) =>
        FakeTextScanner.pagePath(page, turns: turns);
    pdf.scanner.lines.addAll({
      // The first two lie on their right side, with a page number that
      // doesn't.
      path(0, 0): [
        ...lines(['last', 'first'], 88),
        ...lines(['7'], 0),
      ],
      path(0, 3): lines(['first', 'last'], -2),
      path(1, 3): lines(['second'], 1),
      // The third stands upright, and the last is upside down.
      path(2, 3): lines(['third'], -90),
      path(2, 0): lines(['third'], 0),
      path(3, 0): lines(['end', 'start'], 180),
      path(3, 2): lines(['start', 'end'], 0),
    });

    expect(await read(pdf, await import(pdf)), [
      'first\nlast',
      'second',
      'third',
      'start\nend',
    ]);
    expect(pdf.scanner.scanned, [
      path(0, 0),
      path(0, 3),
      path(1, 3),
      path(2, 3),
      path(2, 0),
      path(3, 0),
      path(3, 2),
    ]);
  });

  test('two who need the same page wait for one reading', () async {
    final pdf = FakeScannedPdf(db, [
      ['Osmosis'],
    ]);
    final pages = await import(pdf);
    final reading = Completer<void>();
    pdf.scanner.wait = reading.future;
    final repository = pdf.newRepository();

    final both = Future.wait([
      read(pdf, pages, repository: repository),
      read(pdf, pages, repository: repository),
    ]);
    await pumpEventQueue();
    reading.complete();

    expect(await both, [
      ['Osmosis'],
      ['Osmosis'],
    ]);
    expect(pdf.scanner.scanned, hasLength(1));
    expect(pdf.reader.opened.every((opened) => opened.closed), isTrue);
  });

  test('it asks before it reads a page, and can be told not to', () async {
    final pdf = FakeScannedPdf(db, [
      ['Osmosis'],
    ]);
    final page = (await import(pdf)).single;
    final reader = pdf.newRepository().start();
    addTearDown(reader.close);

    await expectLater(
      reader.wordsOn(page, '', onReading: () => false),
      throwsA(isA<ReadingStoppedException>()),
    );
    expect(pdf.scanner.scanned, isEmpty);

    var asked = 0;
    bool yes() => ++asked > 0;
    expect(await reader.wordsOn(page, '', onReading: yes), 'Osmosis');
    // Now that it's known, there's nothing to wait for.
    expect(await reader.wordsOn(page, '', onReading: yes), 'Osmosis');
    expect(asked, 1);
  });

  group("a page that can't be read keeps its own text", () {
    Future<void> check(
      void Function(FakeScannedPdf pdf) breakIt,
      void Function(FakeScannedPdf pdf) mendIt,
    ) async {
      final pdf = FakeScannedPdf(db, [
        ['Osmosis is the movement of water'],
        ['Diffusion'],
      ]);
      pdf.reader
        ..texts = ['Page 1']
        ..pictureShares = [1];
      final pages = await import(pdf);
      breakIt(pdf);
      final repository = pdf.newRepository();
      expect((await read(pdf, pages, repository: repository)).first, 'Page 1');
      final tries = pdf.reader.opened.length;

      mendIt(pdf);

      // Not tried each time, only when the app starts again.
      expect(await read(pdf, [pages.first], repository: repository), [
        'Page 1',
      ]);
      expect(pdf.reader.opened, hasLength(tries));
      expect(await read(pdf, pages), [
        'Osmosis is the movement of water',
        'Diffusion',
      ]);
    }

    test('when reading it fails', () async {
      await check(
        (pdf) => pdf.scanner.error = const FormatException('No reader'),
        (pdf) => pdf.scanner.error = null,
      );
    });

    test('when drawing it fails', () async {
      await check(
        (pdf) => pdf.reader.undrawable = {0},
        (pdf) => pdf.reader.undrawable = {},
      );
    });
  });

  group('where the words on a scan are', () {
    /// How many pixels a page of [size] is drawn with for each point.
    double scaleOf(Size size) =>
        math.sqrt(PdfScanWordsRepository.pixels / (size.width * size.height));

    /// A line the phone reads in [box], in points of the page as it's drawn,
    /// whose words it says where they are, or not.
    ScannedLine line(
      String text,
      Rect box, {
      required double scale,
      List<Rect> words = const [],
      double angle = 0,
    }) => ScannedLine(
      text,
      x: box.center.dx * scale,
      y: box.center.dy * scale,
      width: box.width * scale,
      height: box.height * scale,
      angle: angle,
      wordBoxes: [
        for (final word in words)
          Rect.fromLTRB(
            word.left * scale,
            word.top * scale,
            word.right * scale,
            word.bottom * scale,
          ),
      ],
    );

    /// Where [part] of what was read on [page] is.
    Future<Rect?> placeOf(
      PdfScanWordsRepository repository,
      PdfPageRef page,
      String part,
    ) async {
      final words = (await repository.placedOn(page))!;
      final start = words.text.indexOf(part);
      return words.placeOf(start, start + part.length);
    }

    Matcher near(Rect box) => rectMoreOrLessEquals(box, epsilon: 1);

    test('is kept with them, in points', () async {
      const size = Size(612, 792);
      final scale = scaleOf(size);
      final pdf = FakeScannedPdf(db, [const []]);
      pdf.scanner.lines[FakeTextScanner.pagePath(0)] = [
        line(
          'Plant cells',
          const Rect.fromLTRB(50, 100, 170, 120),
          scale: scale,
          words: const [
            Rect.fromLTRB(50, 100, 100, 120),
            Rect.fromLTRB(120, 100, 170, 120),
          ],
        ),
        // Whose words it doesn't place.
        line(
          'have walls',
          const Rect.fromLTRB(50, 130, 150, 150),
          scale: scale,
        ),
      ];
      final pages = await import(pdf);
      expect(await pdf.newRepository().placedOn(pages.single), isNull);
      await read(pdf, pages);

      for (var start = 0; start < 2; start++) {
        final repository = pdf.newRepository();
        expect(
          await placeOf(repository, pages.single, 'cells'),
          near(const Rect.fromLTRB(120, 100, 170, 120)),
        );
        expect(
          await placeOf(repository, pages.single, 'walls'),
          near(const Rect.fromLTRB(100, 130, 150, 150)),
        );
      }
      expect(pdf.scanner.scanned, hasLength(1));
    });

    test('is right on pages lying any way', () async {
      const size = Size(612, 792);
      final scale = scaleOf(size);
      // "cells" on the paper, and where that is once it's turned clockwise.
      const place = Rect.fromLTRB(100, 200, 120, 260);
      const turned = {
        1: Rect.fromLTRB(532, 100, 592, 120),
        2: Rect.fromLTRB(492, 532, 512, 592),
        3: Rect.fromLTRB(200, 492, 260, 512),
      };
      for (final MapEntry(key: turns, value: box) in turned.entries) {
        final pdf = FakeScannedPdf(db, [const []]);
        pdf.scanner.lines.addAll({
          FakeTextScanner.pagePath(0): [
            line('slices', place, scale: scale, angle: -90.0 * turns),
          ],
          FakeTextScanner.pagePath(0, turns: turns): [
            line('cells', box, scale: scale),
          ],
        });
        final pages = await import(pdf);
        expect(await read(pdf, pages), ['cells']);

        expect(
          await placeOf(pdf.newRepository(), pages.single, 'cells'),
          near(place),
          reason: 'turned $turns times',
        );
      }
    });

    test('is right on a long page read in pieces', () async {
      const size = Size(500, 2175);
      final scale = scaleOf(const Size(500, 775));
      final pdf = FakeScannedPdf(db, [const []], sizes: const [size]);
      for (final (part, words) in ['first', 'second', 'third'].indexed) {
        pdf.scanner.lines[FakeTextScanner.pagePath(0, part: part)] = [
          line(words, const Rect.fromLTRB(50, 300, 150, 320), scale: scale),
        ];
      }
      final pages = await import(pdf);
      await read(pdf, pages);

      expect(
        await placeOf(pdf.newRepository(), pages.single, 'third'),
        near(const Rect.fromLTRB(50, 1700, 150, 1720)),
      );
    });

    group('is read once more on pages read before it was kept', () {
      late FakeScannedPdf pdf;
      late PdfPageRef page;

      setUp(() async {
        pdf = FakeScannedPdf(db, [
          ['Osmosis moves water.'],
        ]);
        final pages = await import(pdf);
        await read(pdf, pages);
        page = pages.single;
        await db.customStatement('UPDATE pdf_scan_words SET places = NULL');
      });

      test('and kept then', () async {
        for (var start = 0; start < 3; start++) {
          expect(await placeOf(pdf.newRepository(), page, 'moves'), isNotNull);
        }
        expect(pdf.scanner.scanned, hasLength(2));
        expect(pdf.reader.opened.every((pdf) => pdf.closed), isTrue);
      });

      test('unless it fails, which leaves the words', () async {
        pdf.reader.undrawable = {0};
        final repository = pdf.newRepository();
        for (var time = 0; time < 2; time++) {
          expect(await placeOf(repository, page, 'moves'), isNull);
        }
        expect(await read(pdf, [page]), ['Osmosis moves water.']);
        // It isn't tried again and again.
        expect(pdf.reader.opened, hasLength(2));

        pdf.reader.undrawable = {};
        expect(await placeOf(pdf.newRepository(), page, 'moves'), isNotNull);
      });

      test('but not while its PDF is left out', () async {
        final readings = _FakeReadings();
        pdf.store.readings = readings;
        final repository = pdf.newRepository();
        expect(await placeOf(repository, page, 'moves'), isNull);

        readings.leavesOut = false;
        expect(await placeOf(repository, page, 'moves'), isNotNull);
      });
    });

    test('is nowhere on a page without words, or that is no scan', () async {
      final pdf = FakeScannedPdf(db, [const [], const []]);
      pdf.reader.texts = ['', 'photosynthesis ' * 20];
      final pages = await import(pdf);
      await pdf.newRepository().unread(pages, goOn: () => true);
      await read(pdf, pages);

      for (final page in pages) {
        expect(await pdf.newRepository().placedOn(page), isNull);
      }
      expect(pdf.scanner.scanned, hasLength(1));
    });
  });

  test("a page the PDF doesn't have has no words", () async {
    final pdf = FakeScannedPdf(db, [
      ['Osmosis'],
    ]);
    final page = (await import(pdf)).single;
    final reader = pdf.newRepository().start();
    addTearDown(reader.close);

    // As a damaged backup may say.
    final missing = PdfPageRef(fileId: page.fileId, index: 5);
    expect(await reader.wordsOn(missing, ''), '');
    expect(await reader.wordsOn(page, ''), 'Osmosis');
  });

  test("a PDF that's left out isn't read until it's allowed again", () async {
    final pdf = FakeScannedPdf(db, [
      ['Osmosis'],
    ]);
    final pages = await import(pdf);
    final readings = _FakeReadings();
    pdf.store.readings = readings;
    final repository = pdf.newRepository();

    expect(await read(pdf, pages, repository: repository), ['']);
    readings.leavesOut = false;
    expect(await read(pdf, pages, repository: repository), ['Osmosis']);
  });

  test('the words go with their PDF', () async {
    final pdf = FakeScannedPdf(db, [
      ['Osmosis'],
    ]);
    await read(pdf, await import(pdf));
    expect(await db.select(db.pdfScanWords).get(), hasLength(1));

    final notebooks = NotebookRepository(db);
    final notebook = await db.select(db.notebooks).getSingle();
    await notebooks.deleteNotebook(notebook.id);

    expect(await db.select(db.pdfScanWords).get(), isEmpty);
  });
}

/// Leaves out every PDF, or none.
class _FakeReadings extends PdfReadings {
  _FakeReadings() : super(null);

  bool leavesOut = true;

  @override
  Future<bool> isLeftOut(String fileId) async => leavesOut;
}
