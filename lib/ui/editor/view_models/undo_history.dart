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
