import '../../domain/models/notebook_text.dart';
import 'handwriting_repository.dart';
import 'page_repository.dart';
import 'pdf_repository.dart';
import 'settings_repository.dart';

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
  /// reads at once, for under two cents with gpt-4o-mini.
  static const maxLength = 300000;

  /// The words on [notebookId]'s pages, page by page. Each page's PDF text
  /// comes first, then its typed text and handwriting from the top down.
  /// Handwriting is read in the language picked for it, if that's on the
  /// phone.
  Future<NotebookText> read(String notebookId) async {
    final pages = await _pageRepository.getPages(notebookId);
    final language = (await _settingsRepository.textPreferences()).language;
    final canRead = await _handwritingRepository.isReady(language);
    var handwritingUnread = false;
    final pdfTexts = <String, List<String>>{};
    final parts = <String>[];
    for (final page in pages) {
      final pieces = <({double top, double left, String text})>[
        for (final text in await _pageRepository.getTexts(page.id))
          if (text.content.trim().isNotEmpty)
            (top: text.y, left: text.x, text: text.content.trim()),
      ];
      final writing = (await _pageRepository.getStrokes(page.id))
          .where(HandwritingRepository.isWriting)
          .toList();
      if (writing.isNotEmpty && !canRead) {
        handwritingUnread = true;
      } else if (writing.isNotEmpty) {
        try {
          for (final (:line, :text) in await _handwritingRepository.readLines(
            writing,
            language: language,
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
      final words = [
        if (pdfText.isNotEmpty) pdfText,
        for (final piece in pieces) piece.text,
      ].join('\n');
      if (words.isNotEmpty) parts.add('Page ${page.position + 1}\n$words');
    }
    final text = parts.join('\n\n');
    return text.length > maxLength
        ? NotebookText(
            text.substring(0, maxLength),
            cutShort: true,
            handwritingUnread: handwritingUnread,
          )
        : NotebookText(text, handwritingUnread: handwritingUnread);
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
