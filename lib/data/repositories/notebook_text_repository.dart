import 'dart:math' as math;

import '../../domain/models/notebook_page.dart';
import '../../domain/models/notebook_text.dart';
import '../../domain/models/outside_text.dart';
import 'handwriting_repository.dart';
import 'page_repository.dart';
import 'pdf_repository.dart';
import 'pdf_scan_words_repository.dart';
import 'picture_words_repository.dart';
import 'settings_repository.dart';

/// The language handwriting is read in, and whether it's on the phone.
typedef HandwritingLanguage = ({String language, bool canRead});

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

  /// The words on [notebookId]'s pages, page by page, up to [maxLength].
  /// Each page's PDF text comes first, then its typed text, handwriting and
  /// the words in its pictures from the top down. Handwriting is read in the
  /// language picked for it, if that's on the phone.
  ///
  /// Scanned pages of PDFs are read too, which takes a while the first time;
  /// see [OnScan].
  Future<NotebookText> read(String notebookId, {OnScan? onScan}) async {
    final reader = await handwritingLanguage();
    final pageCount = (await _pageRepository.getPages(notebookId)).length;
    var handwritingUnread = false;
    var hasPictures = false;
    final pdfTexts = <String, List<String>>{};
    final scans = _pdfScanWordsRepository?.start();
    final parts = <String>[];
    final pagesRead = <NotesPage>[];
    var length = 0;
    try {
      final pages = _pageRepository.readNotebook(notebookId);
      await for (final (page, content) in pages) {
        final number = page.position + 1;
        final words = await pageWords(
          page,
          reader: reader,
          pdfTexts: pdfTexts,
          content: content,
          scans: scans,
          onScan: () => onScan?.call((page: number, pages: pageCount)) ?? true,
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
  /// is taken. Says if there's handwriting it couldn't read.
  Future<({String text, bool handwritingUnread})> pageWords(
    NotebookPage page, {
    required HandwritingLanguage reader,
    required Map<String, List<String>> pdfTexts,
    PageContent? content,
    PdfScanReader? scans,
    bool Function()? onScan,
  }) async {
    var handwritingUnread = false;
    final pieces = <({double top, double left, String text})>[
      for (final text
          in content?.texts ?? await _pageRepository.getTexts(page.id))
        if (text.content.trim().isNotEmpty)
          (top: text.y, left: text.x, text: text.content.trim()),
    ];
    final writing =
        (content?.strokes ?? await _pageRepository.getStrokes(page.id))
            .where(HandwritingRepository.isWriting)
            .toList();
    if (writing.isNotEmpty && !reader.canRead) {
      handwritingUnread = true;
    } else if (writing.isNotEmpty) {
      try {
        for (final (:line, :text) in await _handwritingRepository.readLines(
          writing,
          language: reader.language,
        )) {
          pieces.add((top: line.top, left: line.left, text: text));
        }
      } on Exception {
        handwritingUnread = true;
      }
    }
    if (_pictureWordsRepository case final pictures?) {
      for (final image
          in content?.images ?? await _pageRepository.getImages(page.id)) {
        final words = await pictures.wordsIn(image);
        if (words.isEmpty) continue;
        pieces.add((top: image.y, left: image.x, text: words));
      }
    }
    pieces.sort(
      (a, b) =>
          a.top != b.top ? a.top.compareTo(b.top) : a.left.compareTo(b.left),
    );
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
      for (final piece in pieces) piece.text,
    ].join('\n');
    return (text: text, handwritingUnread: handwritingUnread);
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
