import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart';

import '../../domain/models/page_image.dart';
import 'app_database.dart';
import 'notebook_data.dart';

/// Keeps notebooks as versions, and brings them back.
///
/// A version keeps a list of its pages' copies. A page that didn't change
/// since another version is kept once for both, so a version only takes the
/// room, and the time, of the pages that changed. Versions from before that
/// have all their pages inside.
///
/// It's apart from VersionRepository so it can run on a thread of its own,
/// with its own connection to the database. Only one thing at a time may
/// use it: a cleanup would delete copies that another is about to use.
class VersionCopies {
  VersionCopies(this._db);

  /// The most versions kept of one notebook.
  static const maxPerNotebook = 60;

  final AppDatabase _db;

  /// Keeps notebook [notebookId] as it is now as [version]. Returns false if
  /// the notebook is gone.
  Future<bool> save(String notebookId, NewVersion version) async {
    await _copyChangedPages(notebookId);
    return _db.transaction(() async {
      final saved = await _keep(notebookId, version);
      await _thinOut(notebookId, version.now);
      return saved;
    });
  }

  /// Puts the notebook back as version [versionId] has it, after keeping it
  /// as it is now as [saveAs]. Pages that are still the same stay.
  Future<void> restore(String versionId, {required NewVersion saveAs}) async {
    final saved = await _open(versionId);
    final notebookId = saved.notebook.notebook.id;
    await _copyChangedPages(notebookId);
    await _db.transaction(() async {
      if (!await _keep(notebookId, saveAs)) {
        throw StateError('Notebook $notebookId is gone');
      }
      final current = (await _notebook(notebookId))!;
      await saved.notebook
          .copyWith(
            notebook: saved.notebook.notebook.copyWith(
              createdAt: current.createdAt,
              updatedAt: saveAs.now,
            ),
          )
          .replace(
            _db,
            withAudio: saveAs.withAudio,
            replacePages: () => _replacePages(saved),
          );
      await _thinOut(notebookId, saveAs.now);
    });
  }

  Future<void> _replacePages(_Saved saved) async {
    final notebookId = saved.notebook.notebook.id;
    final here = {
      for (final (id, updatedAt) in await _pagesOf(notebookId))
        _edit(id, updatedAt),
    };
    final same = {
      for (final page in saved.pages)
        if (here.contains(_edit(page.id, page.updatedAt))) page.id,
    };
    await (_db.delete(_db.pages)..where(
          (page) => page.notebookId.equals(notebookId) & page.id.isNotIn(same),
        ))
        .go();
    // Out of the way first, as two pages can't share a position.
    await (_db.update(
      _db.pages,
    )..where((page) => page.notebookId.equals(notebookId))).write(
      PagesCompanion.custom(position: -_db.pages.position - const Constant(1)),
    );
    for (final (position, page) in saved.pages.indexed) {
      if (same.contains(page.id)) {
        await (_db.update(_db.pages)..where((row) => row.id.equals(page.id)))
            .write(PagesCompanion(position: Value(position)));
      } else {
        await (await page.read(position)).insert(_db);
      }
    }
  }

  /// Makes a new notebook from version [versionId] at [now], with new IDs
  /// made by [newId]. It's called [title] or, if that's taken, the first
  /// free "[title] (2)". [withAudio] has the recordings whose audio is on
  /// this device.
  Future<NewCopy> restoreAsCopy(
    String versionId, {
    required String title,
    required String Function() newId,
    required DateTime now,
    required Set<String> withAudio,
  }) async {
    final saved = await _open(versionId);
    return _db.transaction(() async {
      final titles = {
        for (final notebook in await _db.select(_db.notebooks).get())
          notebook.title,
      };
      var copy = saved.notebook.copy(
        newId: newId,
        title: titles.contains(title)
            ? NotebookData.copyTitle(title, titles)
            : title,
      );
      copy = copy.copyWith(
        notebook: copy.notebook.copyWith(createdAt: now, updatedAt: now),
      );
      final source = copy.sourceIds;
      // Its recordings have new IDs; their audio is copied after.
      await copy.insert(
        _db,
        withAudio: {
          for (final recording in copy.recordings)
            if (withAudio.contains(source[recording.id])) recording.id,
        },
      );
      final fileIds = {
        for (final MapEntry(key: id, value: from) in source.entries) from: id,
      };
      final pageIds = {for (final page in saved.pages) page.id: newId()};
      for (final (position, page) in saved.pages.indexed) {
        final data = await page.read(position);
        await data
            .copy(
              newId: newId,
              notebookId: copy.notebook.id,
              fileIds: fileIds,
              pageIds: pageIds,
            )
            .insert(_db);
      }
      return (
        notebook: copy.notebook,
        pdfs: [
          for (final pdf in copy.pdfFiles) (id: pdf.id, from: source[pdf.id]!),
        ],
        images: [
          for (final image in copy.imageFiles)
            (id: image.id, from: source[image.id]!, format: image.format),
        ],
        recordings: [
          for (final recording in copy.recordings)
            (id: recording.id, from: source[recording.id]!),
        ],
      );
    });
  }

  /// Deletes version [versionId].
  Future<void> delete(String versionId) => _db.transaction(() async {
    final version = _db.delete(_db.notebookVersions)
      ..where((row) => row.id.equals(versionId));
    for (final deleted in await version.goAndReturn()) {
      await _deleteUnusedPages(deleted.notebookId);
    }
  });

  /// Copies the pages of notebook [notebookId] that changed since they were
  /// last copied. They're read one at a time, so what's drawn meanwhile is
  /// saved in between instead of waiting for all of them.
  Future<void> _copyChangedPages(String notebookId) async {
    final copied = await _copiesOf(notebookId);
    for (final (id, updatedAt) in await _pagesOf(notebookId)) {
      if (!copied.containsKey(_edit(id, updatedAt))) await _copyPage(id);
    }
  }

  /// The IDs of notebook [notebookId]'s pages, in order, and when each last
  /// changed.
  Future<List<(String, DateTime)>> _pagesOf(String notebookId) async {
    final table = _db.pages;
    final query = _db.selectOnly(table)
      ..addColumns([table.id, table.updatedAt])
      ..where(table.notebookId.equals(notebookId))
      ..orderBy([OrderingTerm(expression: table.position)]);
    return [
      for (final row in await query.get())
        (row.read(table.id)!, row.read(table.updatedAt)!),
    ];
  }

  /// The copies kept of notebook [notebookId]'s pages: their IDs, by the
  /// [_edit] of the page they have.
  Future<Map<_Edit, int>> _copiesOf(String notebookId) async {
    final table = _db.versionPages;
    final query = _db.selectOnly(table)
      ..addColumns([table.id, table.pageId, table.pageUpdatedAt])
      ..where(table.notebookId.equals(notebookId));
    final copies = <_Edit, int>{};
    for (final row in await query.get()) {
      final edit = _edit(
        row.read(table.pageId)!,
        row.read(table.pageUpdatedAt)!,
      );
      copies[edit] = row.read(table.id)!;
    }
    return copies;
  }

  /// Copies the page with [pageId] and returns the copy's ID, or null if
  /// the page is gone.
  Future<int?> _copyPage(String pageId) async {
    final page = await PageData.read(_db, pageId);
    if (page == null) return null;
    return _db
        .into(_db.versionPages)
        .insert(
          VersionPagesCompanion.insert(
            notebookId: page.row.notebookId,
            pageId: pageId,
            pageUpdatedAt: page.row.updatedAt,
            data: _pack(page.toJson()),
          ),
        );
  }

  /// Keeps notebook [notebookId] as it is now as [version], in a
  /// transaction: pages that changed since [_copyChangedPages] are copied
  /// now. Returns false if the notebook is gone.
  Future<bool> _keep(String notebookId, NewVersion version) async {
    final notebook = await _notebook(notebookId);
    if (notebook == null) return false;
    final data = await NotebookData.read(
      _db,
      notebook,
      withAudio: version.withAudio,
      withContent: false,
    );
    final copied = await _copiesOf(notebookId);
    final pages = [
      for (final PageData(:row) in data.pages)
        copied[_edit(row.id, row.updatedAt)] ?? (await _copyPage(row.id))!,
    ];
    await _db
        .into(_db.notebookVersions)
        .insert(
          NotebookVersionRow(
            id: version.id,
            notebookId: notebookId,
            title: notebook.title,
            pageCount: pages.length,
            notebookUpdatedAt: notebook.updatedAt,
            data: _pack(data.toJsonWithoutPages()),
            pages: jsonEncode(pages),
            files: jsonEncode([
              for (final pdf in data.pdfFiles) pdf.id,
              for (final image in data.imageFiles) image.id,
              for (final recording in data.recordings) recording.id,
            ]),
            createdAt: version.now,
          ),
        );
    return true;
  }

  /// Keeps every version from the last day, the newest of each day for a
  /// month, the newest of each week after that, and no more than
  /// [maxPerNotebook]. Deletes the others, and the copies of pages only
  /// they had.
  Future<void> _thinOut(String notebookId, DateTime now) async {
    final table = _db.notebookVersions;
    final query = _db.selectOnly(table)
      ..addColumns([table.id, table.createdAt])
      ..where(table.notebookId.equals(notebookId))
      ..orderBy([OrderingTerm.desc(table.createdAt)]);
    final buckets = <String>{};
    final drop = <String>[];
    var kept = 0;
    for (final row in await query.get()) {
      final age = now.difference(row.read(table.createdAt)!);
      final String? bucket = switch (age.inDays) {
        < 1 => null,
        < 30 => 'day ${age.inDays}',
        _ => 'week ${age.inDays ~/ 7}',
      };
      final keep =
          kept < maxPerNotebook && (bucket == null || buckets.add(bucket));
      if (keep) {
        kept++;
      } else {
        drop.add(row.read(table.id)!);
      }
    }
    if (drop.isNotEmpty) {
      await (_db.delete(table)..where((row) => row.id.isIn(drop))).go();
    }
    await _deleteUnusedPages(notebookId);
  }

  /// Deletes the copies of notebook [notebookId]'s pages that no version
  /// has.
  Future<void> _deleteUnusedPages(String notebookId) => _db.customUpdate(
    'DELETE FROM version_pages WHERE notebook_id = ?1 AND id NOT IN ('
    'SELECT page.value FROM notebook_versions AS version, '
    'json_each(version.pages) AS page WHERE version.notebook_id = ?1)',
    variables: [Variable.withString(notebookId)],
    updates: {_db.versionPages},
    updateKind: UpdateKind.delete,
  );

  Future<NotebookRow?> _notebook(String id) => (_db.select(
    _db.notebooks,
  )..where((row) => row.id.equals(id))).getSingleOrNull();

  /// The notebook as version [versionId] has it. Its pages are only read
  /// when they're needed, so a long notebook fits in memory.
  Future<_Saved> _open(String versionId) async {
    final row = await (_db.select(
      _db.notebookVersions,
    )..where((version) => version.id.equals(versionId))).getSingleOrNull();
    if (row == null) throw StateError('Version $versionId is gone');
    final json = CheckedJson.decode(_unpack(row.data));
    final notebook = NotebookData.withoutPages(json, row.notebookId);
    PageData page(CheckedJson json, int position) =>
        PageData.fromJson(json, notebook: notebook, position: position);

    final list = row.pages;
    if (list == null) {
      return (
        notebook: notebook,
        pages: [
          for (final json in NotebookData.pagesIn(json))
            (
              id: json.id('id'),
              updatedAt: json.time('updatedAt'),
              read: (position) async => page(json, position),
            ),
        ],
      );
    }
    final ids = (jsonDecode(list) as List<Object?>).cast<int>();
    final table = _db.versionPages;
    final query = _db.selectOnly(table)
      ..addColumns([table.id, table.pageId, table.pageUpdatedAt])
      ..where(table.id.isIn(ids));
    final copies = {
      for (final copy in await query.get())
        copy.read(table.id)!: (
          id: copy.read(table.pageId)!,
          updatedAt: copy.read(table.pageUpdatedAt)!,
        ),
    };
    return (
      notebook: notebook,
      pages: [
        for (final id in ids)
          (
            id: copies[id]!.id,
            updatedAt: copies[id]!.updatedAt,
            read: (position) async {
              final copy = await (_db.select(
                table,
              )..where((row) => row.id.equals(id))).getSingle();
              return page(CheckedJson.decode(_unpack(copy.data)), position);
            },
          ),
      ],
    );
  }

  static _Edit _edit(String pageId, DateTime updatedAt) =>
      (pageId, updatedAt.microsecondsSinceEpoch);

  static Uint8List _pack(Uint8List json) =>
      Uint8List.fromList(gzip.encode(json));

  static Uint8List _unpack(Uint8List data) =>
      Uint8List.fromList(gzip.decode(data));
}

/// A version about to be saved: its ID, the time, and the recordings whose
/// audio is on this device.
typedef NewVersion = ({String id, DateTime now, Set<String> withAudio});

/// A notebook made from a version, with where its files are to be copied
/// from.
typedef NewCopy = ({
  NotebookRow notebook,
  List<({String id, String from})> pdfs,
  List<({String id, String from, ImageFormat format})> images,
  List<({String id, String from})> recordings,
});

/// A page as it was after one edit: its ID, and when that was. No two edits
/// of a page have the same time.
typedef _Edit = (String pageId, int updatedAt);

/// A notebook as a version has it, without its pages, and how to read each
/// page for a place in the notebook.
typedef _Saved = ({
  NotebookData notebook,
  List<
    ({
      String id,
      DateTime updatedAt,
      Future<PageData> Function(int position) read,
    })
  >
  pages,
});
