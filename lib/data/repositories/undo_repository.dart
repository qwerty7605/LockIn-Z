import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart';

import '../../domain/models/page_change.dart';
import '../database/app_database.dart';
import '../database/stroke_points_converter.dart';
import '../services/page_content_json.dart';

/// What can be undone and redone, oldest first.
typedef SavedUndo = ({List<PageChange> undoable, List<PageChange> redoable});

/// Saves each notebook's undo and redo steps, so they still work after the
/// app is closed.
///
/// They're kept as gzipped JSON: `version`, then `undoable` and
/// `redoable`, lists of changes, each with `addedStrokes`,
/// `removedStrokes`, `addedImages`, `removedImages`, `addedTexts` and
/// `removedTexts`, left out when empty. Strokes' `points` are in the
/// database's format (see [StrokePointsConverter]), in base64.
class UndoRepository {
  UndoRepository(this._db, {DateTime Function()? clock})
    : _clock = clock ?? (() => DateTime.now().toUtc());

  /// The most steps of each kind saved; older ones are dropped.
  static const maxSteps = 100;

  static const _version = 1;

  final AppDatabase _db;
  final DateTime Function() _clock;

  /// Notebook [notebookId]'s saved steps, without those on pages it no
  /// longer has. Null if there are none, or they can't be read.
  Future<SavedUndo?> load(String notebookId) async {
    final row = await (_db.select(
      _db.undoHistories,
    )..where((row) => row.notebookId.equals(notebookId))).getSingleOrNull();
    if (row == null) return null;
    final SavedUndo saved;
    try {
      final json = jsonDecode(utf8.decode(gzip.decode(row.data)));
      if (json is! Map<String, Object?> || json['version'] != _version) {
        return null;
      }
      saved = (
        undoable: pageChangesFromJson(json['undoable']),
        redoable: pageChangesFromJson(json['redoable']),
      );
    } on Object {
      // Damaged steps are only lost steps.
      return null;
    }
    final pageQuery = _db.selectOnly(_db.pages)
      ..addColumns([_db.pages.id])
      ..where(_db.pages.notebookId.equals(notebookId));
    final pages = {
      for (final page in await pageQuery.get()) page.read(_db.pages.id)!,
    };
    List<PageChange> onPages(List<PageChange> changes) => [
      for (final change in changes)
        if (_onlyOn(change, pages) case final kept when !kept.isEmpty) kept,
    ];
    return (
      undoable: onPages(saved.undoable),
      redoable: onPages(saved.redoable),
    );
  }

  /// Saves [undoable] and [redoable] steps for notebook [notebookId], the
  /// newest [maxSteps] of each.
  Future<void> save(
    String notebookId, {
    required List<PageChange> undoable,
    required List<PageChange> redoable,
  }) async {
    List<PageChange> newest(List<PageChange> changes) =>
        changes.length > maxSteps
        ? changes.sublist(changes.length - maxSteps)
        : changes;
    final kept = (undoable: newest(undoable), redoable: newest(redoable));
    if (kept.undoable.isEmpty && kept.redoable.isEmpty) {
      await (_db.delete(
        _db.undoHistories,
      )..where((row) => row.notebookId.equals(notebookId))).go();
      return;
    }
    final json = {
      'version': _version,
      'undoable': [
        for (final change in kept.undoable) pageChangeToJson(change),
      ],
      'redoable': [
        for (final change in kept.redoable) pageChangeToJson(change),
      ],
    };
    final files = {
      for (final change in [...kept.undoable, ...kept.redoable])
        for (final image in [...change.addedImages, ...change.removedImages])
          image.fileId,
    };
    // The notebook may be gone, deleted meanwhile.
    await _db.transaction(() async {
      final exists = await (_db.select(
        _db.notebooks,
      )..where((row) => row.id.equals(notebookId))).getSingleOrNull();
      if (exists == null) return;
      await _db
          .into(_db.undoHistories)
          .insertOnConflictUpdate(
            UndoHistoryRow(
              notebookId: notebookId,
              data: Uint8List.fromList(
                gzip.encode(utf8.encode(jsonEncode(json))),
              ),
              files: jsonEncode(files.toList()),
              updatedAt: _clock(),
            ),
          );
    });
  }

  static PageChange _onlyOn(PageChange change, Set<String> pages) => PageChange(
    addedStrokes: [
      for (final stroke in change.addedStrokes)
        if (pages.contains(stroke.pageId)) stroke,
    ],
    removedStrokes: [
      for (final stroke in change.removedStrokes)
        if (pages.contains(stroke.pageId)) stroke,
    ],
    addedImages: [
      for (final image in change.addedImages)
        if (pages.contains(image.pageId)) image,
    ],
    removedImages: [
      for (final image in change.removedImages)
        if (pages.contains(image.pageId)) image,
    ],
    addedTexts: [
      for (final text in change.addedTexts)
        if (pages.contains(text.pageId)) text,
    ],
    removedTexts: [
      for (final text in change.removedTexts)
        if (pages.contains(text.pageId)) text,
    ],
  );
}
