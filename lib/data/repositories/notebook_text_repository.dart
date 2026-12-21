import 'dart:math' as math;

import '../../domain/models/notebook_page.dart';
import '../../domain/models/notebook_text.dart';
import 'handwriting_repository.dart';
import 'page_repository.dart';
import 'pdf_repository.dart';
import 'settings_repository.dart';

/// The language handwriting is read in, and whether it's on the phone.
typedef HandwritingLanguage = ({String language, bool canRead});

/// Reads all the words in a notebook: typed text, handwriting and the text
/// of PDF pages.
class NotebookTextRepository {
  NotebookTextRepository({
    required this._pageRepository,
    required this._pdfRepository,
    required this._handwritingRepository,
    required this._settingsRepository,
  });

  final PageRepository _pageRepository;
  final PdfRepository _pdfRepository;
  final HandwritingRepository _handwritingRepository;
  final SettingsRepository _settingsRepository;

  /// About 75,000 tokens: a long textbook chapter, well within what the AI
  /// reads at once, for about a cent with gpt-6-luna.
  static const maxLength = 300000;

  /// The words on [notebookId]'s pages, page by page. Each page's PDF text
  /// comes first, then its typed text and handwriting from the top down.
  /// Handwriting is read in the language picked for it, if that's on the
  /// phone.
  Future<NotebookText> read(String notebookId) async {
    final pages = await _pageRepository.getPages(notebookId);
    final reader = await handwritingLanguage();
    var handwritingUnread = false;
    final pdfTexts = <String, List<String>>{};
    final parts = <String>[];
    final pagesRead = <NotesPage>[];
    final content = await _pageRepository.getNotebookContent(notebookId);
    for (final page in pages) {
      final words = await pageWords(
        page,
        reader: reader,
        pdfTexts: pdfTexts,
        content: content[page.id] ?? (strokes: [], images: [], texts: []),
      );
      handwritingUnread |= words.handwritingUnread;
      if (words.text.isNotEmpty) {
        parts.add('Page ${page.position + 1}\n${words.text}');
        pagesRead.add((number: page.position + 1, length: words.text.length));
      }
    }
    final text = parts.join('\n\n');
    if (text.length <= maxLength) {
      return NotebookText(
        text,
        pages: pagesRead,
        handwritingUnread: handwritingUnread,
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
      text.substring(0, maxLength),
      pages: kept,
      cutShort: true,
      handwritingUnread: handwritingUnread,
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

  /// The words on [page]: its PDF text first, then its typed text and
  /// handwriting from the top down. [pdfTexts] keeps each PDF's text for
  /// the next pages. [content] is what's on the page, if it's been read
  /// already. Says if there's handwriting it couldn't read.
  Future<({String text, bool handwritingUnread})> pageWords(
    NotebookPage page, {
    required HandwritingLanguage reader,
    required Map<String, List<String>> pdfTexts,
    PageContent? content,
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
    pieces.sort(
      (a, b) =>
          a.top != b.top ? a.top.compareTo(b.top) : a.left.compareTo(b.left),
    );
    var pdfText = '';
    if (page.pdf case final pdf?) {
      final texts = pdfTexts[pdf.fileId] ??= await _pdfPageTexts(pdf.fileId);
      if (pdf.index < texts.length) pdfText = texts[pdf.index];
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
