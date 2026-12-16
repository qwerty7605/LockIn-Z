import 'package:drift/drift.dart';

import '../../domain/models/notebook_page.dart';
import '../../domain/models/stroke.dart';
import '../../domain/models/page_change.dart';
import '../database/app_database.dart';

/// Reads and writes pages and the ink on them.
class PageRepository {
  PageRepository(this._db, {DateTime Function()? clock})
    : _clock = clock ?? (() => DateTime.now().toUtc());

  final AppDatabase _db;
  final DateTime Function() _clock;

  /// The notebook's pages, in order.
  Future<List<NotebookPage>> getPages(String notebookId) async {
    final query = _db.select(_db.pages)
      ..where((p) => p.notebookId.equals(notebookId))
      ..orderBy([(p) => OrderingTerm.asc(p.position)]);
    return [
      for (final row in await query.get())
        NotebookPage(
          id: row.id,
          notebookId: row.notebookId,
          position: row.position,
          paper: row.paper,
          width: row.width,
          height: row.height,
          pdf: switch ((row.pdfFileId, row.pdfPageIndex)) {
            (final fileId?, final index?) => PdfPageRef(
              fileId: fileId,
              index: index,
            ),
            _ => null,
          },
        ),
    ];
  }

  /// Adds [page] at its position, moving the pages from there on down one.
  Future<void> insertPage(NotebookPage page) async {
    final now = _clock();
    await _db.transaction(() async {
      await (_db.update(_db.pages)..where(
            (p) =>
                p.notebookId.equals(page.notebookId) &
                p.position.isBiggerOrEqualValue(page.position),
          ))
          .write(
            PagesCompanion.custom(
              position: _db.pages.position + const Constant(1),
            ),
          );
      await _db
          .into(_db.pages)
          .insert(
            PageRow(
              id: page.id,
              notebookId: page.notebookId,
              position: page.position,
              paper: page.paper,
              width: page.width,
              height: page.height,
              pdfFileId: page.pdf?.fileId,
              pdfPageIndex: page.pdf?.index,
              createdAt: now,
              updatedAt: now,
            ),
          );
      await _touchNotebook(page.notebookId, now);
    });
  }

  /// Deletes the page with [pageId] and its ink, moving the pages after it
  /// up one.
  Future<void> deletePage(String pageId) async {
    final now = _clock();
    await _db.transaction(() async {
      final page = await (_db.select(
        _db.pages,
      )..where((p) => p.id.equals(pageId))).getSingleOrNull();
      if (page == null) return;
      await (_db.delete(_db.pages)..where((p) => p.id.equals(pageId))).go();
      await (_db.update(_db.pages)..where(
            (p) =>
                p.notebookId.equals(page.notebookId) &
                p.position.isBiggerThanValue(page.position),
          ))
          .write(
            PagesCompanion.custom(
              position: _db.pages.position - const Constant(1),
            ),
          );
      await _touchNotebook(page.notebookId, now);
    });
  }

  /// Changes the paper of the page with [pageId].
  Future<void> setPaper(String pageId, PaperStyle paper) async {
    final now = _clock();
    await _db.transaction(() async {
      await (_db.update(_db.pages)..where((p) => p.id.equals(pageId))).write(
        PagesCompanion(paper: Value(paper), updatedAt: Value(now)),
      );
      await _touchNotebooksOf({pageId}, now);
    });
  }

  /// The page's strokes, in the order they were drawn.
  Future<List<Stroke>> getStrokes(String pageId) async {
    final query = _db.select(_db.strokes)
      ..where((s) => s.pageId.equals(pageId))
      ..orderBy([
        (s) => OrderingTerm.asc(s.startedAt),
        (s) => OrderingTerm.asc(s.id),
      ]);
    return [for (final row in await query.get()) _toStroke(row)];
  }

  /// Saves [change] in one transaction, and marks the pages and notebooks it
  /// touches as edited.
  Future<void> applyChange(PageChange change) async {
    if (change.isEmpty) return;
    final now = _clock();
    final pageIds = {
      for (final stroke in [...change.removedStrokes, ...change.addedStrokes])
        stroke.pageId,
    };
    await _db.transaction(() async {
      if (change.removedStrokes.isNotEmpty) {
        final ids = [for (final stroke in change.removedStrokes) stroke.id];
        await (_db.delete(_db.strokes)..where((s) => s.id.isIn(ids))).go();
      }
      if (change.addedStrokes.isNotEmpty) {
        await _db.batch(
          (batch) => batch.insertAll(_db.strokes, [
            for (final stroke in change.addedStrokes) _toRow(stroke, now),
          ], mode: InsertMode.insertOrReplace),
        );
      }
      await (_db.update(_db.pages)..where((p) => p.id.isIn(pageIds))).write(
        PagesCompanion(updatedAt: Value(now)),
      );
      await _touchNotebooksOf(pageIds, now);
    });
  }

  Future<void> _touchNotebook(String notebookId, DateTime now) =>
      (_db.update(_db.notebooks)..where((n) => n.id.equals(notebookId))).write(
        NotebooksCompanion(updatedAt: Value(now)),
      );

  /// Marks the notebooks holding [pageIds] as edited at [now].
  Future<void> _touchNotebooksOf(Set<String> pageIds, DateTime now) async {
    final notebookIds = _db.selectOnly(_db.pages)
      ..addColumns([_db.pages.notebookId])
      ..where(_db.pages.id.isIn(pageIds));
    await (_db.update(_db.notebooks)..where((n) => n.id.isInQuery(notebookIds)))
        .write(NotebooksCompanion(updatedAt: Value(now)));
  }

  Stroke _toStroke(StrokeRow row) => Stroke(
    id: row.id,
    pageId: row.pageId,
    tool: row.tool,
    color: row.color,
    width: row.width,
    points: row.points,
    startedAt: row.startedAt,
  );

  StrokeRow _toRow(Stroke stroke, DateTime now) => StrokeRow(
    id: stroke.id,
    pageId: stroke.pageId,
    tool: stroke.tool,
    color: stroke.color,
    width: stroke.width,
    points: stroke.points,
    startedAt: stroke.startedAt,
    createdAt: now,
    updatedAt: now,
  );
}
