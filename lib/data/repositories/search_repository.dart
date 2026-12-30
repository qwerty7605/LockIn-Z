import 'dart:convert';

import 'package:drift/drift.dart';

import '../../domain/models/note_match.dart';
import '../../domain/models/notebook.dart';
import '../../domain/models/notebook_page.dart';
import '../../domain/models/page_image.dart';
import '../../domain/models/placed_words.dart';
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

  /// The most matches found on one page. A page of print has fewer of its
  /// most common letter.
  static const mostOnPage = 300;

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
    final readBefore = _db.select(_db.pageWords);
    final times = _db.selectOnly(_db.pages)
      ..addColumns([_db.pages.id, _db.pages.updatedAt]);
    if (onlyNotebookId != null) {
      readBefore.where((row) => row.notebookId.equals(onlyNotebookId));
      times.where(_db.pages.notebookId.equals(onlyNotebookId));
    }
    final kept = {for (final row in await readBefore.get()) row.pageId: row};
    final changedAt = <String, DateTime>{
      for (final row in await times.get())
        row.read(_db.pages.id)!: row.read(_db.pages.updatedAt)!,
    };
    final pages = [
      for (final notebook in await _notebookRepository.watchNotebooks().first)
        if (onlyNotebookId == null || notebook.id == onlyNotebookId)
          ...await _pageRepository.getPages(notebook.id),
    ];
    final changed = {
      for (final page in pages)
        if (kept[page.id] case final row
            when row == null ||
                unreadPictures.contains(page.id) ||
                !row.pageUpdatedAt.isAtSameMomentAs(changedAt[page.id]!))
          page.id,
    };
    if (changed.isEmpty && kept.values.every((row) => row.handwritingRead)) {
      // Without asking whether handwriting can be read: while the phone reads
      // a scanned page, the answer waits until that's done.
      onProgress?.call(0, 0);
      return false;
    }
    final reader = await _notebookTextRepository.handwritingLanguage();
    final toRead = [
      for (final page in pages)
        if (changed.contains(page.id) ||
            reader.canRead && !kept[page.id]!.handwritingRead)
          page,
    ];
    final reading = {for (final page in toRead) page.id};
    var unread = kept.values.any(
      (row) => !row.handwritingRead && !reading.contains(row.pageId),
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
            // Not a row, whose null would leave what was read before.
            PageWordsCompanion.insert(
              pageId: page.id,
              notebookId: page.notebookId,
              words: words.text,
              pageUpdatedAt: changedAt[page.id]!,
              handwritingRead: !words.handwritingUnread,
              handwriting: Value(
                words.handwritingUnread
                    ? null
                    : _handwritingJson(words.handwriting),
              ),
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

  /// The lines of handwriting on page [pageId], as [readChangedPages] read
  /// them, and where each of their words is, in page points. Empty if they
  /// couldn't be read.
  Future<List<PlacedWords>> handwritingOn(String pageId) async {
    final row = await (_db.select(
      _db.pageWords,
    )..where((row) => row.pageId.equals(pageId))).getSingleOrNull();
    final kept = row?.handwriting;
    return kept == null ? const [] : _handwritingFrom(kept);
  }

  static String _handwritingJson(List<PlacedWords> lines) => jsonEncode([
    for (final line in lines) [line.text, line.toNumbers()],
  ]);

  static List<PlacedWords> _handwritingFrom(String json) => [
    for (final line in jsonDecode(json) as List<Object?>)
      if (line case [final String text, final List<Object?> numbers])
        PlacedWords(text, PlacedWords.boxesFrom(numbers)),
  ];

  /// The lines of text that show in [image], and where each of their words
  /// is, as shares of the whole picture's width and height.
  Future<List<PlacedWords>> wordsIn(PageImage image) async =>
      await _pictureWordsRepository?.placedIn(image) ?? const [];

  /// What was read on the scanned page [page] of a PDF, and where each word
  /// is, in points; null if it's no scan, or wasn't read yet.
  Future<PlacedWords?> wordsOnScan(PdfPageRef page) async =>
      _pdfScanWordsRepository?.placedOn(page);

  /// Pages whose kept words contain [query], whatever the case, in
  /// notebooks not in Recently deleted: notebook by notebook, most recently
  /// edited first, then page by page. Each comes with its first match.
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
          ?_matchesOn(row, words, notebook).firstOrNull,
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

  /// Every place where the kept words of the pages of notebook [notebookId]
  /// have [query], whatever the case: page by page, on each in the order its
  /// words are read in, up to [mostOnPage].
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
        ..._matchesOn(row, words, notebook).take(mostOnPage),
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

  /// The matches on the page of [row], found as they're asked for. What's
  /// written there or in the PDF itself comes before what was read on a scan.
  static Iterable<NoteMatch> _matchesOn(
    QueryRow row,
    String words,
    Notebook notebook,
  ) sync* {
    final pattern = NoteMatch.matching(words);
    final pageIndex = row.read<int>('position');
    var nth = 0;
    for (final column in const ['words', 'scan_words']) {
      final text = row.read<String?>(column);
      if (text == null) continue;
      for (final found in pattern.allMatches(text)) {
        yield NoteMatch(
          notebookId: notebook.id,
          notebookTitle: notebook.title,
          pageIndex: pageIndex,
          nth: nth++,
          text: text,
          start: found.start,
          end: found.end,
        );
      }
    }
  }

  static String _escape(String words) => words
      .replaceAll('\\', '\\\\')
      .replaceAll('%', '\\%')
      .replaceAll('_', '\\_');
}
