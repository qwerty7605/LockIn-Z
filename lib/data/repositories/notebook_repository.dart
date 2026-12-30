import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../domain/models/binned_notebook.dart';
import '../../domain/models/notebook.dart';
import '../../domain/models/notebook_page.dart';
import '../../domain/models/notebook_start.dart';
import '../../domain/models/page_change.dart';
import '../../domain/models/page_design.dart';
import 'page_repository.dart';
import '../database/app_database.dart';
import '../database/notebook_data.dart';

/// Reads and writes notebooks. The only code that touches their tables.
class NotebookRepository {
  NotebookRepository(
    this._db, {
    this._uuid = const Uuid(),
    DateTime Function()? clock,
  }) : _clock = clock ?? (() => DateTime.now().toUtc());

  final AppDatabase _db;
  final Uuid _uuid;
  final DateTime Function() _clock;

  /// All notebooks but those in Recently deleted, most recently edited
  /// first. Emits again after each change.
  Stream<List<Notebook>> watchNotebooks() {
    final query = _db.select(_db.notebooks)
      ..where(_isNotBinned)
      ..orderBy([(n) => OrderingTerm.desc(n.updatedAt)]);
    return query.watch().map((rows) => rows.map(_toModel).toList());
  }

  /// Whether there's a notebook with [id] that isn't in Recently deleted.
  Future<bool> hasNotebook(String id) async {
    final query = _db.select(_db.notebooks)
      ..where((n) => n.id.equals(id) & _isNotBinned(n));
    return await query.getSingleOrNull() != null;
  }

  /// Whether there are any notebooks, also in Recently deleted.
  Future<bool> hasAny() async {
    final query = _db.select(_db.notebooks)..limit(1);
    return await query.getSingleOrNull() != null;
  }

  /// The ID of the last page of notebook [id]; null if it has none.
  Future<String?> lastPageOf(String id) async {
    final query = _db.select(_db.pages)
      ..where((page) => page.notebookId.equals(id))
      ..orderBy([(page) => OrderingTerm.desc(page.position)])
      ..limit(1);
    return (await query.getSingleOrNull())?.id;
  }

  Expression<bool> _isNotBinned($NotebooksTable n) => notExistsQuery(
    _db.select(_db.binnedNotebooks)
      ..where((binned) => binned.notebookId.equalsExp(n.id)),
  );

  /// The notebook with [id]. Emits null if it doesn't exist or gets deleted.
  Stream<Notebook?> watchNotebook(String id) {
    final query = _db.select(_db.notebooks)..where((n) => n.id.equals(id));
    return query.watchSingleOrNull().map(
      (row) => row == null ? null : _toModel(row),
    );
  }

  /// Makes a notebook called [title] with [pages] pages as [start] says, or
  /// with [design]'s paper and size, or for a planner, a blank A4 page for
  /// each of [planner]. What's on the design is put there apart.
  Future<Notebook> createNotebook(
    String title, {
    int pages = 1,
    List<PlannerTemplate> planner = const [],
    NotebookStart start = const NotebookStart(),
    PageDesign? design,
  }) {
    final paper = planner.isNotEmpty
        ? const PagePaper()
        : design?.paper ?? start.paper;
    final (width, height) = planner.isNotEmpty
        ? (NotebookPage.a4Width, NotebookPage.a4Height)
        : design != null
        ? (design.width, design.height)
        : (start.width, start.height);
    final now = _clock();
    return _db.transaction(() async {
      final notebook = NotebookRow(
        id: _uuid.v7(),
        title: title.trim().isEmpty ? await _untitled() : _cleanTitle(title),
        createdAt: now,
        updatedAt: now,
      );
      await _db.into(_db.notebooks).insert(notebook);
      await _db.batch(
        (batch) => batch.insertAll(_db.pages, [
          for (final (position, template)
              in (planner.isEmpty
                      ? List<PlannerTemplate?>.filled(pages, null)
                      : planner)
                  .indexed)
            PageRow(
              id: _uuid.v7(),
              notebookId: notebook.id,
              position: position,
              paper: paper.style,
              paperSpacing: paper.spacing,
              paperColor: paper.color == PagePaper.white ? null : paper.color,
              paperLineColor: paper.lineColor,
              paperTemplate: PageRepository.templateToSql(template),
              width: width,
              height: height,
              createdAt: now,
              updatedAt: now,
            ),
        ]),
      );
      return _toModel(notebook);
    });
  }

  Future<void> renameNotebook(String id, String title) async {
    await (_db.update(_db.notebooks)..where((n) => n.id.equals(id))).write(
      NotebooksCompanion(
        title: Value(_cleanTitle(title)),
        updatedAt: Value(_clock()),
      ),
    );
  }

  /// Deletes the notebook, and its saved versions; the database deletes
  /// its pages with it.
  Future<void> deleteNotebook(String id) => _db.transaction(() async {
    await (_db.delete(_db.notebooks)..where((n) => n.id.equals(id))).go();
    await (_db.delete(
      _db.notebookVersions,
    )..where((version) => version.notebookId.equals(id))).go();
    await (_db.delete(
      _db.versionPages,
    )..where((page) => page.notebookId.equals(id))).go();
  });

  /// The notebooks in Recently deleted, most recently deleted first.
  Stream<List<BinnedNotebook>> watchBin() {
    final query = _db.select(_db.binnedNotebooks).join([
      innerJoin(
        _db.notebooks,
        _db.notebooks.id.equalsExp(_db.binnedNotebooks.notebookId),
      ),
    ])..orderBy([OrderingTerm.desc(_db.binnedNotebooks.deletedAt)]);
    return query.watch().map(
      (rows) => [
        for (final row in rows)
          BinnedNotebook(
            notebook: _toModel(row.readTable(_db.notebooks)),
            deletedAt: row.readTable(_db.binnedNotebooks).deletedAt,
          ),
      ],
    );
  }

  /// Puts the notebook in Recently deleted, from where it can come back.
  Future<void> moveToBin(String id) => _db
      .into(_db.binnedNotebooks)
      .insertOnConflictUpdate(
        BinnedNotebookRow(notebookId: id, deletedAt: _clock()),
      );

  /// Brings the notebook back from Recently deleted.
  Future<void> restoreFromBin(String id) => (_db.delete(
    _db.binnedNotebooks,
  )..where((binned) => binned.notebookId.equals(id))).go();

  /// Deletes for good the notebooks that have been in Recently deleted for
  /// [BinnedNotebook.keptFor], or all of them if [all]. Returns their IDs.
  Future<List<String>> emptyBin({bool all = false}) async {
    final cutoff = _clock().subtract(BinnedNotebook.keptFor);
    final query = _db.select(_db.binnedNotebooks);
    if (!all) {
      query.where((binned) => binned.deletedAt.isSmallerThanValue(cutoff));
    }
    final ids = [for (final row in await query.get()) row.notebookId];
    for (final id in ids) {
      await deleteNotebook(id);
    }
    return ids;
  }

  /// Makes a notebook called [title] with [pages] blank A4 pages and what
  /// [contentOf] puts on them, by their IDs: all of it, or nothing. It counts
  /// as never edited, as a new one does.
  Future<Notebook> createFilledNotebook(
    String title, {
    required int pages,
    required PageChange Function(List<String> pageIds) contentOf,
  }) => _db.transaction(() async {
    final notebook = await createNotebook(title, pages: pages);
    final repository = PageRepository(_db, clock: _clock);
    await repository.applyChange(
      contentOf([
        for (final page in await repository.getPages(notebook.id)) page.id,
      ]),
    );
    await (_db.update(_db.notebooks)..where((n) => n.id.equals(notebook.id)))
        .write(NotebooksCompanion(updatedAt: Value(notebook.updatedAt)));
    return notebook;
  });

  /// What a notebook without a name is called: with a number after the first
  /// one, so they can be told apart.
  Future<String> _untitled() async {
    final titles = {
      for (final row in await _db.select(_db.notebooks).get()) row.title,
    };
    return titles.contains(Notebook.defaultTitle)
        ? NotebookData.copyTitle(Notebook.defaultTitle, titles)
        : Notebook.defaultTitle;
  }

  String _cleanTitle(String title) {
    final trimmed = title.trim();
    return trimmed.isEmpty ? Notebook.defaultTitle : trimmed;
  }

  Notebook _toModel(NotebookRow row) => Notebook(
    id: row.id,
    title: row.title,
    createdAt: row.createdAt,
    updatedAt: row.updatedAt,
  );
}
