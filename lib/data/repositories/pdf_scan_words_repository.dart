import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show Offset, Rect, Size;

import 'package:drift/drift.dart';

import '../../domain/models/notebook_page.dart';
import '../../domain/models/notebook_text.dart';
import '../../domain/models/outside_text.dart';
import '../../domain/models/schedule_reading.dart';
import '../database/app_database.dart';
import '../services/pdf_reader.dart';
import '../services/text_scanner.dart';
import 'pdf_repository.dart';

/// A scanned page that wasn't read yet, and the few words the PDF has there
/// as text.
typedef UnreadScan = ({PdfPageRef page, String ownText});

/// The words on pages of PDFs that are only pictures, such as scans, for
/// the study tools and search. They're read on the device, once for each
/// page, and kept until the PDF goes.
class PdfScanWordsRepository {
  PdfScanWordsRepository(
    this._db, {
    required this._pdfRepository,
    this._scanner = const MlKitTextScanner(),
  });

  final AppDatabase _db;
  final PdfRepository _pdfRepository;
  final TextScanner _scanner;

  /// A page with this many letters of its own isn't a scan. Many scans have
  /// a few: the name of the app or website they're from, on every page.
  static const enoughLetters = 200;

  /// How many pixels to draw a page with: 1,414 by 2,000 for A4. In tests,
  /// letters of 7 points and scans of 100 dots an inch were read as well as
  /// with twice as many.
  static const pixels = 1414 * 2000;

  /// A page longer than this many times its width, such as a whole website
  /// on one page, is read in pieces, as words in long pictures are missed.
  /// Phones' screens are shorter.
  static const longestShape = 2.5;

  /// The most pieces of a page, and pixels along one. Longer pages are drawn
  /// with fewer pixels.
  static const mostPieces = 20;
  static const longestSide = 8000;

  /// The most characters kept of a page: a website of 30 pages of print on
  /// one long page.
  static const maxLength = 100000;

  /// The pages being read. Whoever else needs one waits for it.
  final _underWay = <PdfPageRef, Future<String>>{};

  /// Pages that couldn't be read. They're tried again the next time the app
  /// starts.
  final _failed = <PdfPageRef>{};

  /// Starts reading scanned pages. Close it when done.
  PdfScanReader start() => PdfScanReader._(this);

  /// Which of [pages] nobody has read yet, each once and in the same order.
  /// Those with enough text of their own to be no scans are noted, so their
  /// PDFs aren't opened again to find out. Pages that couldn't be read are
  /// left out until the app starts again. Before each PDF it asks whether to
  /// [goOn], and returns null if not.
  Future<List<UnreadScan>?> unread(
    Iterable<PdfPageRef> pages, {
    required bool Function() goOn,
  }) async {
    final words = _db.pdfScanWords;
    final known = {
      for (final row in await (_db.selectOnly(
        words,
      )..addColumns([words.pdfFileId, words.pageIndex])).get())
        PdfPageRef(
          fileId: row.read(words.pdfFileId)!,
          index: row.read(words.pageIndex)!,
        ),
    };
    final left = {
      for (final page in pages)
        if (!known.contains(page) && !_failed.contains(page)) page,
    };
    final scans = <PdfPageRef, String>{};
    for (final fileId in {for (final page in left) page.fileId}) {
      if (!goOn()) return null;
      final texts = await _ownTexts(fileId);
      final noScans = <PdfScanWordsRow>[];
      for (final page in left) {
        // The PDF may not open now, or be shorter than it was.
        if (page.fileId != fileId || page.index >= texts.length) continue;
        final ownText = texts[page.index];
        if (_letters(ownText) < enoughLetters) {
          scans[page] = ownText;
        } else {
          noScans.add(
            PdfScanWordsRow(
              pdfFileId: fileId,
              pageIndex: page.index,
              words: '',
            ),
          );
        }
      }
      await _db.batch(
        (batch) =>
            batch.insertAll(words, noScans, mode: InsertMode.insertOrIgnore),
      );
    }
    return [
      for (final page in left)
        if (scans[page] case final ownText?) (page: page, ownText: ownText),
    ];
  }

  /// The text of each page of a PDF; none if it can't be read.
  Future<List<String>> _ownTexts(String fileId) async {
    try {
      return await _pdfRepository.pageTexts(fileId);
    } on Exception {
      return const [];
    }
  }

  static final _letter = RegExp(r'[\p{L}\p{N}]', unicode: true);

  static int _letters(String text) => _letter.allMatches(text).length;

  Future<String?> _kept(PdfPageRef page) async =>
      (await (_db.select(_db.pdfScanWords)..where(
                (row) =>
                    row.pdfFileId.equals(page.fileId) &
                    row.pageIndex.equals(page.index),
              ))
              .getSingleOrNull())
          ?.words;

  Future<void> _keep(PdfPageRef page, String words) => _db
      .into(_db.pdfScanWords)
      .insertOnConflictUpdate(
        PdfScanWordsRow(
          pdfFileId: page.fileId,
          pageIndex: page.index,
          words: words,
        ),
      );
}

/// Reads scanned pages one after another, keeping their PDFs open.
class PdfScanReader {
  PdfScanReader._(this._pages);

  final PdfScanWordsRepository _pages;
  final _pdfs = <String, Future<OpenPdf>>{};

  /// How far the last page had to be turned clockwise to stand upright, in
  /// quarter turns. The next one often lies the same way.
  int _turns = 0;

  /// The words on [page], which has [ownText] as text in the PDF: that, or
  /// what the device reads there if the page is a scan. Before reading it
  /// now, which takes a while, [onReading] is asked whether to; if not, it
  /// throws a [ReadingStoppedException].
  Future<String> wordsOn(
    PdfPageRef page,
    String ownText, {
    bool Function()? onReading,
  }) async {
    if (_letters(ownText) >= PdfScanWordsRepository.enoughLetters ||
        _pages._failed.contains(page)) {
      return ownText;
    }
    try {
      var words = await _pages._kept(page);
      if (words == null) {
        if (onReading?.call() == false) throw const ReadingStoppedException();
        words = await (_pages._underWay[page] ??= _read(page, ownText));
      }
      // What the PDF says itself has no reading mistakes, so it stays unless
      // the picture says clearly more.
      return _letters(words) > _letters(ownText) * 1.25 ? words : ownText;
    } on ReadingStoppedException {
      rethrow;
    } on PdfLeftOutException {
      return ownText;
    } on Exception {
      _pages._failed.add(page);
      return ownText;
    }
  }

  Future<String> _read(PdfPageRef ref, String ownText) async {
    try {
      final pdf = await (_pdfs[ref.fileId] ??= _pages._pdfRepository.open(
        ref.fileId,
      ));
      if (ref.index >= pdf.pages.length) {
        throw const FormatException('No such page');
      }
      final page = pdf.pages[ref.index];
      final isScan = _letters(ownText) == 0 || await page.pictureShare() >= 0.5;
      final words = isScan ? await _wordsIn(page) : '';
      await _pages._keep(ref, words);
      return words;
    } finally {
      // It gives this very reading back, so waiting for it would never end.
      unawaited(_pages._underWay.remove(ref));
    }
  }

  Future<String> _wordsIn(OpenPdfPage page) async {
    var lines = await _linesOf(page);
    // Pages lying on their side or upside down are read well, but not from
    // the top down.
    final turns = _turnsToUpright(lines);
    if (turns != 0) {
      _turns = (_turns + turns) % 4;
      lines = await _linesOf(page);
    }
    return firstPart(
      wellFormed(lines.map((line) => line.text).join('\n')).trim(),
      PdfScanWordsRepository.maxLength,
    );
  }

  Future<List<ScannedLine>> _linesOf(OpenPdfPage page) async {
    final size = _turns.isEven ? page.size : page.size.flipped;
    if (size.isEmpty || !size.isFinite) {
      throw const FormatException('A page of no size');
    }
    final pieces = _piecesOf(size);
    final scale = math.min(
      math.sqrt(
        PdfScanWordsRepository.pixels /
            (pieces.first.width * pieces.first.height),
      ),
      PdfScanWordsRepository.longestSide / pieces.first.longestSide,
    );
    final lines = <ScannedLine>[];
    for (final (index, piece) in pieces.indexed) {
      final picture = await page.drawPixels(piece, scale, quarterTurns: _turns);
      if (picture == null) throw const FormatException("Can't be drawn");
      // Two pieces share a strip, so that each line is whole on one of them.
      // The upper one keeps the lines in the strip's upper half.
      final from = index == 0
          ? double.negativeInfinity
          : (pieces[index - 1].bottom - piece.top) / 2;
      final to = index == pieces.length - 1
          ? double.infinity
          : (pieces[index + 1].top + piece.bottom) / 2 - piece.top;
      for (final line in await _pages._scanner.scanPixels(picture)) {
        final middle = line.y / scale;
        if (middle >= from && middle < to) lines.add(line);
      }
    }
    return lines;
  }

  /// The parts of a page of [size] to read one after another, from the top
  /// down: all of it, or pieces about as long as A4 paper.
  static List<Rect> _piecesOf(Size size) {
    if (size.height <= size.width * PdfScanWordsRepository.longestShape) {
      return [Offset.zero & size];
    }
    final shared = size.width * 0.15;
    final count = math.min(
      ((size.height - shared) / (size.width * 1.4)).ceil(),
      PdfScanWordsRepository.mostPieces,
    );
    final step = (size.height - shared) / count;
    return [
      for (var i = 0; i < count; i++)
        Rect.fromLTWH(0, i * step, size.width, step + shared),
    ];
  }

  /// How many quarter turns clockwise would have most of [lines]' letters
  /// stand upright.
  static int _turnsToUpright(List<ScannedLine> lines) {
    final letters = [0, 0, 0, 0];
    for (final line in lines) {
      letters[-(line.angle / 90).round() % 4] += line.text.length;
    }
    return letters.indexOf(letters.reduce(math.max));
  }

  static int _letters(String text) => PdfScanWordsRepository._letters(text);

  /// Closes the PDFs it opened.
  Future<void> close() async {
    for (final opening in _pdfs.values) {
      try {
        await (await opening).close();
      } on Exception {
        // It never opened.
      }
    }
  }
}
