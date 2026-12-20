import '../../../domain/models/page_change.dart';

/// The changes the user can undo and redo in this editing session.
class UndoHistory {
  UndoHistory({this.limit = 200});

  /// The most changes kept. Older ones can no longer be undone.
  final int limit;

  final _undoable = <PageChange>[];
  final _redoable = <PageChange>[];

  /// What can be undone, oldest first.
  List<PageChange> get undoable => List.unmodifiable(_undoable);

  /// What can be redone, in the order it was undone.
  List<PageChange> get redoable => List.unmodifiable(_redoable);

  /// Puts back what could be undone and redone, as [undoable] and
  /// [redoable] had it, such as when a notebook opens again.
  void restore({
    required List<PageChange> undoable,
    required List<PageChange> redoable,
  }) {
    _undoable
      ..clear()
      ..addAll(
        undoable.length > limit
            ? undoable.sublist(undoable.length - limit)
            : undoable,
      );
    _redoable
      ..clear()
      ..addAll(redoable);
  }

  bool get canUndo => _undoable.isNotEmpty;
  bool get canRedo => _redoable.isNotEmpty;

  /// Records a new change. Changes that could be redone are dropped.
  void record(PageChange change) {
    _undoable.add(change);
    if (_undoable.length > limit) _undoable.removeAt(0);
    _redoable.clear();
  }

  /// Drops what's on the page with [pageId] from every change, and the
  /// changes left empty, once that page is deleted.
  void forgetPage(String pageId) {
    for (final changes in [_undoable, _redoable]) {
      final kept = [
        for (final change in changes)
          if (change.withoutPage(pageId) case final rest when !rest.isEmpty)
            rest,
      ];
      changes
        ..clear()
        ..addAll(kept);
    }
  }

  /// Returns the change that undoes the latest one, or null if none is left.
  PageChange? undo() {
    if (_undoable.isEmpty) return null;
    final change = _undoable.removeLast();
    _redoable.add(change);
    return change.inverse;
  }

  /// Returns the change to redo, or null if nothing was undone.
  PageChange? redo() {
    if (_redoable.isEmpty) return null;
    final change = _redoable.removeLast();
    _undoable.add(change);
    return change;
  }
}
