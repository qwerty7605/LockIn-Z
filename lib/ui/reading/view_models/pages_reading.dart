import '../../../data/repositories/notebook_text_repository.dart';
import 'reading_view_model.dart';

/// Reads a notebook page by page: PDF text, typed text, handwriting and the
/// words in pictures.
class PagesReading implements ReadingSource {
  PagesReading({
    required this._texts,
    required this._notebookId,
    required this._pageIds,
    required this._save,
  });

  final NotebookTextRepository _texts;
  final String _notebookId;

  /// The pages as they are now: some may be added meanwhile.
  final List<String> Function() _pageIds;

  /// Saves what was just written, so it's read too.
  final Future<void> Function() _save;

  final _pdfTexts = <String, List<String>>{};

  @override
  int get length => _pageIds().length;

  @override
  Future<String> textOf(int index) async {
    await _save();
    final pages = _pageIds();
    if (index >= pages.length) return '';
    return _texts.wordsOn(_notebookId, pages[index], pdfTexts: _pdfTexts);
  }
}
