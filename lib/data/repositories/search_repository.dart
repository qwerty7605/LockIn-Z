import 'package:drift/drift.dart';

import '../../domain/models/note_match.dart';
import '../../domain/models/notebook.dart';
import '../../domain/models/outside_text.dart';
import '../database/app_database.dart';
import 'notebook_repository.dart';
import 'notebook_text_repository.dart';
import 'page_repository.dart';
import 'pdf_scan_words_repository.dart';
import 'picture_words_repository.dart';

/// Searches the words in notebooks: PDF text, typed text, handwriting, and
/// the words in pictures and on scanned pages. Each page's words are read
/// once and kept until the page changes.
class SearchRepository {
  SearchRepository(
    this._db, {
    required this._notebookRepository,
    required this._pageRepository,
    required this._notebookTextRepository,
    this._pictureWordsRepository,
    this._pdfScanWordsRepository,
  });

  final AppDatabase _db;
  final NotebookRepository _notebookRepository;
  final PageRepository _pageRepository;
  final NotebookTextRepository _notebookTextRepository;

  /// Knows which pictures' words weren't read yet; none in some tests.
  final PictureWordsRepository? _pictureWordsRepository;

  /// Reads PDF pages that are only pictures; none in some tests.
  final PdfScanWordsRepository? _pdfScanWordsRepository;

  /// The most pages a search returns.
  static const maxMatches = 100;

  /// How many letters show on each side of a match.
  static const _around = 40;

  Future<void>? _reading;

  /// Reads the words of pages that changed since they were last read, or
  /// whose handwriting or pictures can be read now. Only [notebookId]'s
  /// pages are read, if given. [onProgress] gets how many pages are done out
  /// of how many need reading. Returns whether some handwriting couldn't be
  /// read, because its language isn't on the phone. Calls made while it's
  /// reading wait for that reading instead.
  Future<bool> readChangedPages({
    void Function(int done, int total)? onProgress,
    String? notebookId,
  }) async {
    for (var reading = _reading; reading != null; reading = _reading) {
      await reading;
    }
    var unread = false;
    final task = () async {
      unread = await _readChangedPages(onProgress, notebookId);
    }();
    _reading = task;
    try {
      await task;
    } finally {
      _reading = null;
    }
    return unread;
  }

  Future<bool> _readChangedPages(
    void Function(int done, int total)? onProgress,
    String? onlyNotebookId,
  ) async {
    final pictures = _pictureWordsRepository;
    await pictures?.deleteUnused();
    final unreadPictures = await pictures?.unreadPages() ?? const <String>{};
    final reader = await _notebookTextRepository.handwritingLanguage();
    final kept = {
      for (final row in await _db.select(_db.pageWords).get()) row.pageId: row,
    };
    final changedAt = <String, DateTime>{
      for (final row in await (_db.selectOnly(
        _db.pages,
      )..addColumns([_db.pages.id, _db.pages.updatedAt])).get())
        row.read(_db.pages.id)!: row.read(_db.pages.updatedAt)!,
    };
    final notebooks = [
      for (final notebook in await _notebookRepository.watchNotebooks().first)
        if (onlyNotebookId == null || notebook.id == onlyNotebookId) notebook,
    ];
    final toRead = [
      for (final notebook in notebooks)
        for (final page in await _pageRepository.getPages(notebook.id))
          if (kept[page.id] case final row
              when row == null ||
                  unreadPictures.contains(page.id) ||
                  !row.pageUpdatedAt.isAtSameMomentAs(changedAt[page.id]!) ||
                  (!row.handwritingRead && reader.canRead))
            page,
    ];
    final reading = {for (final page in toRead) page.id};
    var unread = kept.values.any(
      (row) =>
          !row.handwritingRead &&
          !reading.contains(row.pageId) &&
          (onlyNotebookId == null || row.notebookId == onlyNotebookId),
    );
    final pdfTexts = <String, List<String>>{};
    for (final (index, page) in toRead.indexed) {
      onProgress?.call(index, toRead.length);
      final words = await _notebookTextRepository.pageWords(
        page,
        reader: reader,
        pdfTexts: pdfTexts,
      );
      unread |= words.handwritingUnread;
      await _db
          .into(_db.pageWords)
          .insertOnConflictUpdate(
            PageWordsRow(
              pageId: page.id,
              notebookId: page.notebookId,
              words: words.text,
              pageUpdatedAt: changedAt[page.id]!,
              handwritingRead: !words.handwritingUnread,
            ),
          );
    }
    onProgress?.call(toRead.length, toRead.length);
    return unread;
  }

  /// Reads the scanned pages of PDFs that nobody has read yet, or only those
  /// in [notebookId], in the order searching finds them. That takes a second
  /// or two for each, so it comes after [readChangedPages], and what's found
  /// so far can show meanwhile.
  ///
  /// Before each page, and once after the last, [onProgress] gets how many
  /// are done out of how many there are, none while it looks for them, and
  /// says whether to go on. Returns whether it got through all of them;
  /// those read stay read.
  Future<bool> readScannedPages({
    required bool Function(int done, int total) onProgress,
    String? notebookId,
  }) async {
    final scans = _pdfScanWordsRepository;
    if (scans == null) return true;
    final unread = await scans.unread([
      for (final notebook in await _notebookRepository.watchNotebooks().first)
        if (notebookId == null || notebook.id == notebookId)
          for (final page in await _pageRepository.getPages(notebook.id))
            ?page.pdf,
    ], goOn: () => onProgress(0, 0));
    if (unread == null) return false;
    PdfScanReader? reader;
    String? fileId;
    try {
      for (final (index, (:page, :ownText)) in unread.indexed) {
        if (!onProgress(index, unread.length)) return false;
        if (page.fileId != fileId) {
          // One PDF open at a time: there can be hundreds.
          await reader?.close();
          reader = scans.start();
          fileId = page.fileId;
        }
        await reader!.wordsOn(page, ownText);
      }
      if (unread.isNotEmpty) onProgress(unread.length, unread.length);
      return true;
    } finally {
      await reader?.close();
    }
  }

  /// Pages whose kept words contain [query], whatever the case, in
  /// notebooks not in Recently deleted: notebook by notebook, most recently
  /// edited first, then page by page.
  Future<List<NoteMatch>> search(String query) async {
    final words = query.trim();
    if (words.isEmpty) return const [];
    final notebooks = {
      for (final notebook in await _notebookRepository.watchNotebooks().first)
        notebook.id: notebook,
    };
    final matches = [
      for (final row in await _pagesWith(words).get())
        if (notebooks[row.read<String>('notebook_id')] case final notebook?)
          ?_matchOn(row, words, notebook),
    ];
    final order = notebooks.keys.toList();
    matches.sort((a, b) {
      final byNotebook = order
          .indexOf(a.notebookId)
          .compareTo(order.indexOf(b.notebookId));
      return byNotebook != 0 ? byNotebook : a.pageIndex.compareTo(b.pageIndex);
    });
    return matches.take(maxMatches).toList();
  }

  /// The pages of notebook [notebookId] whose kept words contain [query],
  /// whatever the case, in page order.
  Future<List<NoteMatch>> findInNotebook(
    String notebookId,
    String query,
  ) async {
    final words = query.trim();
    if (words.isEmpty) return const [];
    final notebook = (await _notebookRepository.watchNotebooks().first)
        .where((notebook) => notebook.id == notebookId)
        .firstOrNull;
    if (notebook == null) return const [];
    return [
      for (final row in await _pagesWith(words, notebookId: notebookId).get())
        ?_matchOn(row, words, notebook),
    ];
  }

  /// The pages that have [words] among what they say or what was read on
  /// their scan, in page order, or only those of [notebookId].
  Selectable<QueryRow> _pagesWith(String words, {String? notebookId}) {
    // LIKE with ESCAPE, so % and _ are searched for as themselves.
    final pattern = Variable.withString('%${_escape(words)}%');
    return _db.customSelect(
      'SELECT p.notebook_id AS notebook_id, p.position AS position, '
      'w.words AS words, s.words AS scan_words FROM pages p '
      'LEFT JOIN page_words w ON w.page_id = p.id '
      'LEFT JOIN pdf_scan_words s ON s.pdf_file_id = p.pdf_file_id '
      'AND s.page_index = p.pdf_page_index '
      "WHERE (w.words LIKE ? ESCAPE '\\' OR s.words LIKE ? ESCAPE '\\') "
      '${notebookId == null ? '' : 'AND p.notebook_id = ? '}'
      'ORDER BY p.position',
      variables: [
        pattern,
        pattern,
        if (notebookId != null) Variable.withString(notebookId),
      ],
      readsFrom: {_db.pages, _db.pageWords, _db.pdfScanWords},
    );
  }

  /// The match on the page of [row]. What's written there or in the PDF
  /// itself comes before what was read on a scan.
  static NoteMatch? _matchOn(QueryRow row, String words, Notebook notebook) {
    for (final column in const ['words', 'scan_words']) {
      final match = _match(
        row.read<String?>(column) ?? '',
        words,
        notebookId: notebook.id,
        notebookTitle: notebook.title,
        pageIndex: row.read<int>('position'),
      );
      if (match != null) return match;
    }
    return null;
  }

  /// The first place in [text] that has [words], with what's around it;
  /// null if none does.
  static NoteMatch? _match(
    String text,
    String words, {
    required String notebookId,
    required String notebookTitle,
    required int pageIndex,
  }) {
    // Not by lower-casing the text, which makes some letters two and moves
    // the rest along.
    final found = RegExp(
      RegExp.escape(words),
      caseSensitive: false,
      unicode: true,
    ).firstMatch(text);
    if (found == null) return null;
    final start = (found.start - _around).clamp(0, text.length);
    final end = (found.end + _around).clamp(0, text.length);
    // An emoji at either end may be cut in two there.
    String flat(String part) =>
        wellFormed(part.replaceAll(RegExp(r'\s+'), ' '));
    return NoteMatch(
      notebookId: notebookId,
      notebookTitle: notebookTitle,
      pageIndex: pageIndex,
      before:
          '${start > 0 ? '…' : ''}'
          '${flat(text.substring(start, found.start))}',
      match: flat(text.substring(found.start, found.end)),
      after:
          '${flat(text.substring(found.end, end))}'
          '${end < text.length ? '…' : ''}',
    );
  }

  static String _escape(String words) => words
      .replaceAll('\\', '\\\\')
      .replaceAll('%', '\\%')
      .replaceAll('_', '\\_');
}
