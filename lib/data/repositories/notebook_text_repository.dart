import 'dart:convert';
import 'dart:math' as math;

import '../../domain/models/notebook_page.dart';
import '../../domain/models/notebook_text.dart';
import '../../domain/models/outside_text.dart';
import '../../domain/models/placed_words.dart';
import '../../domain/models/stroke.dart';
import 'handwriting_repository.dart';
import 'page_repository.dart';
import 'pdf_repository.dart';
import 'pdf_scan_words_repository.dart';
import 'picture_words_repository.dart';
import 'settings_repository.dart';

/// The language handwriting is read in, and whether it's on the phone.
typedef HandwritingLanguage = ({String language, bool canRead});

/// What was read on a page: all its words, its lines of handwriting, and
/// whether there's more of that which couldn't be read.
typedef PageWordsRead = ({
  String text,
  List<PlacedWords> handwriting,
  bool handwritingUnread,
});

/// Something that says words on a page, and where its top left corner is.
typedef PagePiece<T> = ({double top, double left, T piece});

/// [pieces] in the order their words are read in: from the top down, and from
/// the left where they start at the same height, to the point. Those in the
/// same spot stay in the order they're in.
List<T> fromTheTop<T>(List<PagePiece<T>> pieces) => [
  for (final (_, (top: _, left: _, :piece))
      in [...pieces.indexed]..sort((a, b) {
        final ((index, first), (other, second)) = (a, b);
        for (final way in [
          first.top.round().compareTo(second.top.round()),
          first.left.round().compareTo(second.left.round()),
        ]) {
          if (way != 0) return way;
        }
        return index.compareTo(other);
      }))
    piece,
];

/// Reads all the words in a notebook: typed text, handwriting, the text of
/// PDF pages and the words in pictures.
class NotebookTextRepository {
  NotebookTextRepository({
    required this._pageRepository,
    required this._pdfRepository,
    required this._handwritingRepository,
    required this._settingsRepository,
    this._pictureWordsRepository,
    this._pdfScanWordsRepository,
  });

  final PageRepository _pageRepository;
  final PdfRepository _pdfRepository;
  final HandwritingRepository _handwritingRepository;
  final SettingsRepository _settingsRepository;

  /// Reads the words in pictures; none in some tests.
  final PictureWordsRepository? _pictureWordsRepository;

  /// Reads PDF pages that are only pictures; none in some tests.
  final PdfScanWordsRepository? _pdfScanWordsRepository;

  /// About 75,000 tokens: a long textbook chapter, well within what the AI
  /// reads at once, for about a cent with gpt-6-luna.
  static const maxLength = 300000;

  /// The words on [notebookId]'s pages, or only on those of [range], page by
  /// page, up to [maxLength]. Each page's PDF text comes first, then its typed
  /// text, handwriting and the words in its pictures from the top down.
  /// Handwriting is read in the language picked for it, if that's on the
  /// phone.
  ///
  /// Scanned pages of PDFs are read too, which takes a while the first time;
  /// see [OnScan].
  Future<NotebookText> read(
    String notebookId, {
    PageRange? range,
    OnScan? onScan,
  }) async {
    final reader = await handwritingLanguage();
    final numbers = [
      for (final page in await _pageRepository.getPages(notebookId))
        if (range?.has(page.position + 1) ?? true) page.position + 1,
    ];
    var handwritingUnread = false;
    var hasPictures = false;
    final pdfTexts = <String, List<String>>{};
    final scans = _pdfScanWordsRepository?.start();
    final parts = <String>[];
    final pagesRead = <NotesPage>[];
    var length = 0;
    try {
      final pages = _pageRepository.readNotebook(notebookId, range: range);
      await for (final (page, content) in pages) {
        final number = page.position + 1;
        final words = await pageWords(
          page,
          reader: reader,
          pdfTexts: pdfTexts,
          content: content,
          scans: scans,
          onScan: () =>
              onScan?.call((
                page: numbers.indexOf(number) + 1,
                pages: numbers.length,
              )) ??
              true,
        );
        handwritingUnread |= words.handwritingUnread;
        hasPictures |= content.images.isNotEmpty || page.pdf != null;
        if (words.text.isEmpty) continue;
        final part = 'Page $number\n${words.text}';
        parts.add(part);
        pagesRead.add((number: number, length: words.text.length));
        length += part.length;
        // What comes after is left out, and may take minutes to read.
        if (length > maxLength) break;
      }
    } finally {
      await scans?.close();
      onScan?.call(null);
    }
    final text = parts.join('\n\n');
    if (text.length <= maxLength) {
      return NotebookText(
        text,
        pages: pagesRead,
        handwritingUnread: handwritingUnread,
        hasPictures: hasPictures,
      );
    }
    // Only the pages whose words start before the cut, the last shortened.
    final kept = <NotesPage>[];
    var start = 0;
    for (final (index, page) in pagesRead.indexed) {
      final words = start + parts[index].length - page.length;
      if (words >= maxLength) break;
      kept.add((
        number: page.number,
        length: math.min(page.length, maxLength - words),
      ));
      start += parts[index].length + 2;
    }
    return NotebookText(
      firstPart(text, maxLength),
      pages: kept,
      cutShort: true,
      handwritingUnread: handwritingUnread,
      hasPictures: hasPictures,
    );
  }

  /// How many pages [notebookId] has, and whether any are a PDF's.
  Future<({int count, bool hasPdf})> pagesOf(String notebookId) async {
    final pages = await _pageRepository.getPages(notebookId);
    return (count: pages.length, hasPdf: pages.any((page) => page.pdf != null));
  }

  /// How many letters a page of print has, about.
  static const _usualPage = 1700;

  /// About how much [read] will give the AI of each of [notebookId]'s pages,
  /// to tell before it does. That's quick: handwriting, photos and scanned
  /// pages are only guessed at, as reading them can take minutes.
  Future<NotesSize> sizeOf(String notebookId) async {
    final typed = await _pageRepository.getTextsByPage(notebookId);
    final ink = await _pageRepository.countInk(notebookId);
    final pdfTexts = <String, List<String>>{};
    final sizes = <({int letters, int bytes})>[];
    for (final page in await _pageRepository.getPages(notebookId)) {
      // Written by hand, most letters take a stroke.
      final (:strokes, :photos) = ink[page.id] ?? (strokes: 0, photos: 0);
      var guessed = strokes + photos * _usualPage;
      final texts = [...?typed[page.id]?.map((text) => text.content)];
      if (page.pdf case final pdf?) {
        final all = pdfTexts[pdf.fileId] ??= await _pdfPageTexts(pdf.fileId);
        final text = pdf.index < all.length ? all[pdf.index] : null;
        // One that says next to nothing is most likely a scan.
        if (text != null && text.length < 20) {
          guessed += _usualPage;
        } else if (text != null) {
          texts.add(text);
        }
      }
      sizes.add((
        letters: texts.fold(guessed, (sum, text) => sum + text.length),
        bytes: texts.fold(
          guessed,
          (sum, text) => sum + utf8.encode(text).length,
        ),
      ));
    }
    return NotesSize(sizes, atOnce: maxLength);
  }

  /// The words on the page [pageId] of [notebookId], to read aloud. [pdfTexts]
  /// is as in [pageWords]. Empty if the page is gone.
  Future<String> wordsOn(
    String notebookId,
    String pageId, {
    required Map<String, List<String>> pdfTexts,
  }) async {
    final page = (await _pageRepository.getPages(notebookId))
        .where((page) => page.id == pageId)
        .firstOrNull;
    if (page == null) return '';
    final scans = _pdfScanWordsRepository?.start();
    try {
      final words = await pageWords(
        page,
        reader: await handwritingLanguage(),
        pdfTexts: pdfTexts,
        scans: scans,
      );
      return words.text;
    } finally {
      await scans?.close();
    }
  }

  /// Whether [notebookId] has handwriting that can't be read yet, as its
  /// language isn't on the phone. False if the phone can't tell: it wouldn't
  /// download it either.
  Future<bool> hasUnreadHandwriting(String notebookId) async {
    final hasSome = await _pageRepository.hasStrokesOf(
      notebookId,
      HandwritingRepository.writingTools,
    );
    if (!hasSome) return false;
    try {
      return !(await handwritingLanguage()).canRead;
    } on Exception {
      return false;
    }
  }

  /// The language handwriting is read in, and whether it's on the phone.
  Future<HandwritingLanguage> handwritingLanguage() async {
    final language = (await _settingsRepository.textPreferences()).language;
    return (
      language: language,
      canRead: await _handwritingRepository.isReady(language),
    );
  }

  /// The words on [page]: its PDF text first, then its typed text,
  /// handwriting and the words in its pictures from the top down, so notes
  /// on a photographed page come after what's printed there. [pdfTexts]
  /// keeps each PDF's text for the next pages. [content] is what's on the
  /// page, if it's been read already. With [scans], a scanned page of a PDF
  /// is read too, unless [onScan] says no; without, only the PDF's own text
  /// is taken. Says if there's handwriting it couldn't read, and where on
  /// the page the words of what it could are.
  Future<PageWordsRead> pageWords(
    NotebookPage page, {
    required HandwritingLanguage reader,
    required Map<String, List<String>> pdfTexts,
    PageContent? content,
    PdfScanReader? scans,
    bool Function()? onScan,
  }) async {
    final pieces = <PagePiece<String>>[
      for (final text
          in content?.texts ?? await _pageRepository.getTexts(page.id))
        if (text.content.trim().isNotEmpty)
          (top: text.y, left: text.x, piece: text.content.trim()),
    ];
    final handwriting = await readHandwriting(
      content?.strokes ?? await _pageRepository.getStrokes(page.id),
      reader: reader,
    );
    for (final line in handwriting ?? const <PlacedWords>[]) {
      pieces.add((top: line.top, left: line.left, piece: line.text));
    }
    if (_pictureWordsRepository case final pictures?) {
      for (final image
          in content?.images ?? await _pageRepository.getImages(page.id)) {
        final words = await pictures.wordsIn(image);
        if (words.isEmpty) continue;
        pieces.add((top: image.y, left: image.x, piece: words));
      }
    }
    var pdfText = '';
    if (page.pdf case final pdf?) {
      final texts = pdfTexts[pdf.fileId] ??= await _pdfPageTexts(pdf.fileId);
      if (pdf.index < texts.length) pdfText = texts[pdf.index];
      if (scans != null) {
        pdfText = await scans.wordsOn(pdf, pdfText, onReading: onScan);
      }
    }
    final text = [
      if (pdfText.isNotEmpty) pdfText,
      ...fromTheTop(pieces),
    ].join('\n');
    return (
      text: text,
      handwriting: handwriting ?? const [],
      handwritingUnread: handwriting == null,
    );
  }

  /// The lines of handwriting among [strokes], and where each of their words
  /// is, in page points. Null if there is some, but it can't be read.
  Future<List<PlacedWords>?> readHandwriting(
    List<Stroke> strokes, {
    required HandwritingLanguage reader,
  }) async {
    final writing = strokes.where(HandwritingRepository.isWriting).toList();
    if (writing.isEmpty) return const [];
    if (!reader.canRead) return null;
    try {
      return await _handwritingRepository.readPlaced(
        writing,
        language: reader.language,
      );
    } on Exception {
      return null;
    }
  }

  /// A PDF that can't be read has no words to give.
  Future<List<String>> _pdfPageTexts(String fileId) async {
    try {
      return await _pdfRepository.pageTexts(fileId);
    } on Exception {
      return const [];
    }
  }
}
