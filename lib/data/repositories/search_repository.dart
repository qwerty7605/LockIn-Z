import 'package:drift/drift.dart';

import '../../domain/models/note_match.dart';
import '../database/app_database.dart';
import 'notebook_repository.dart';
import 'notebook_text_repository.dart';
import 'page_repository.dart';

/// Searches the words in notebooks: PDF text, typed text and handwriting.
/// Each page's words are read once and kept until the page changes.
class SearchRepository {
  SearchRepository(
    this._db, {
    required this._notebookRepository,
    required this._pageRepository,
    required this._notebookTextRepository,
  });

  final AppDatabase _db;
  final NotebookRepository _notebookRepository;
  final PageRepository _pageRepository;
  final NotebookTextRepository _notebookTextRepository;

  /// The most pages a search returns.
  static const maxMatches = 100;

  /// How many letters show on each side of a match.
  static const _around = 40;

  Future<void>? _reading;

  /// Reads the words of pages that changed since they were last read, or
  /// whose handwriting can be read now. [onProgress] gets how many pages
  /// are done out of how many need reading. Returns whether some
  /// handwriting couldn't be read, because its language isn't on the phone.
  /// Calls made while it's reading wait for that reading instead.
  Future<bool> readChangedPages({
    void Function(int done, int total)? onProgress,
  }) async {
    for (var reading = _reading; reading != null; reading = _reading) {
      await reading;
    }
    var unread = false;
    final task = () async {
      unread = await _readChangedPages(onProgress);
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
  ) async {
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
    final notebooks = await _notebookRepository.watchNotebooks().first;
    final toRead = [
      for (final notebook in notebooks)
        for (final page in await _pageRepository.getPages(notebook.id))
          if (kept[page.id] case final row
              when row == null ||
                  !row.pageUpdatedAt.isAtSameMomentAs(changedAt[page.id]!) ||
                  (!row.handwritingRead && reader.canRead))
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

  /// Pages whose kept words contain [query], whatever the case, in
  /// notebooks not in Recently deleted: notebook by notebook, most recently
  /// edited first, then page by page.
  Future<List<NoteMatch>> search(String query) async {
    final words = query.trim();
    if (words.isEmpty) return const [];
    final pattern = '%${_escape(words)}%';
    final notebooks = {
      for (final notebook in await _notebookRepository.watchNotebooks().first)
        notebook.id: notebook,
    };
    final matches = <NoteMatch>[];
    // LIKE with ESCAPE, so % and _ are searched for as themselves.
    for (final row
        in await _db
            .customSelect(
              'SELECT w.notebook_id AS notebook_id, w.words AS words, '
              'p.position AS position FROM page_words w '
              'JOIN pages p ON p.id = w.page_id '
              "WHERE w.words LIKE ? ESCAPE '\\' "
              'ORDER BY p.position',
              variables: [Variable.withString(pattern)],
              readsFrom: {_db.pageWords, _db.pages},
            )
            .get()) {
      final notebook = notebooks[row.read<String>('notebook_id')];
      if (notebook == null) continue;
      final text = row.read<String>('words');
      final at = text.toLowerCase().indexOf(words.toLowerCase());
      if (at < 0) continue;
      final start = (at - _around).clamp(0, text.length);
      final end = (at + words.length + _around).clamp(0, text.length);
      String flat(String part) => part.replaceAll(RegExp(r'\s+'), ' ');
      matches.add(
        NoteMatch(
          notebookId: notebook.id,
          notebookTitle: notebook.title,
          pageIndex: row.read<int>('position'),
          before: '${start > 0 ? '…' : ''}${flat(text.substring(start, at))}',
          match: flat(text.substring(at, at + words.length)),
          after:
              '${flat(text.substring(at + words.length, end))}'
              '${end < text.length ? '…' : ''}',
        ),
      );
    }
    final order = notebooks.keys.toList();
    matches.sort((a, b) {
      final byNotebook = order
          .indexOf(a.notebookId)
          .compareTo(order.indexOf(b.notebookId));
      return byNotebook != 0 ? byNotebook : a.pageIndex.compareTo(b.pageIndex);
    });
    return matches.take(maxMatches).toList();
  }

  static String _escape(String words) => words
      .replaceAll('\\', '\\\\')
      .replaceAll('%', '\\%')
      .replaceAll('_', '\\_');
}
