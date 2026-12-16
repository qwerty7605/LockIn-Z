import '../../../domain/models/stroke_change.dart';

/// The changes the user can undo and redo in this editing session.
class UndoHistory {
  UndoHistory({this.limit = 200});

  /// The most changes kept. Older ones can no longer be undone.
  final int limit;

  final _undoable = <StrokeChange>[];
  final _redoable = <StrokeChange>[];

  bool get canUndo => _undoable.isNotEmpty;
  bool get canRedo => _redoable.isNotEmpty;

  /// Records a new change. Changes that could be redone are dropped.
  void record(StrokeChange change) {
    _undoable.add(change);
    if (_undoable.length > limit) _undoable.removeAt(0);
    _redoable.clear();
  }

  /// Drops the strokes on the page with [pageId] from every change, and the
  /// changes left empty, once that page is deleted.
  void forgetPage(String pageId) {
    for (final changes in [_undoable, _redoable]) {
      final kept = [
        for (final change in changes)
          if (_without(change, pageId) case final rest when !rest.isEmpty) rest,
      ];
      changes
        ..clear()
        ..addAll(kept);
    }
  }

  static StrokeChange _without(StrokeChange change, String pageId) =>
      StrokeChange(
        added: [
          for (final stroke in change.added)
            if (stroke.pageId != pageId) stroke,
        ],
        removed: [
          for (final stroke in change.removed)
            if (stroke.pageId != pageId) stroke,
        ],
      );

  /// Returns the change that undoes the latest one, or null if none is left.
  StrokeChange? undo() {
    if (_undoable.isEmpty) return null;
    final change = _undoable.removeLast();
    _redoable.add(change);
    return change.inverse;
  }

  /// Returns the change to redo, or null if nothing was undone.
  StrokeChange? redo() {
    if (_redoable.isEmpty) return null;
    final change = _redoable.removeLast();
    _undoable.add(change);
    return change;
  }
}
