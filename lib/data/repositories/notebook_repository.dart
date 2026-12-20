import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../domain/models/notebook.dart';
import '../../domain/models/notebook_page.dart';
import '../database/app_database.dart';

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

  /// All notebooks, most recently edited first. Emits again after each change.
  Stream<List<Notebook>> watchNotebooks() {
    final query = _db.select(_db.notebooks)
      ..orderBy([(n) => OrderingTerm.desc(n.updatedAt)]);
    return query.watch().map((rows) => rows.map(_toModel).toList());
  }

  /// The notebook with [id]. Emits null if it doesn't exist or gets deleted.
  Stream<Notebook?> watchNotebook(String id) {
    final query = _db.select(_db.notebooks)..where((n) => n.id.equals(id));
    return query.watchSingleOrNull().map(
      (row) => row == null ? null : _toModel(row),
    );
  }

  /// Creates a notebook with one blank page.
  Future<Notebook> createNotebook(String title) {
    final now = _clock();
    final notebook = NotebookRow(
      id: _uuid.v7(),
      title: _cleanTitle(title),
      createdAt: now,
      updatedAt: now,
    );
    return _db.transaction(() async {
      await _db.into(_db.notebooks).insert(notebook);
      await _db
          .into(_db.pages)
          .insert(
            PageRow(
              id: _uuid.v7(),
              notebookId: notebook.id,
              position: 0,
              paper: PaperStyle.blank,
              width: NotebookPage.a4Width,
              height: NotebookPage.a4Height,
              createdAt: now,
              updatedAt: now,
            ),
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
  });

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
