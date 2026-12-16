import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/domain/models/stroke.dart';
import 'package:lockin_z/domain/models/page_change.dart';
import 'package:lockin_z/ui/editor/view_models/undo_history.dart';

PageChange _add(String id, {String pageId = 'page'}) => PageChange(
  addedStrokes: [
    Stroke(
      id: id,
      pageId: pageId,
      tool: StrokeTool.pen,
      color: 0xFF000000,
      width: 2,
      points: const [],
      startedAt: DateTime.utc(2026),
    ),
  ],
);

void main() {
  test('undo returns the inverse of the latest change', () {
    final history = UndoHistory()
      ..record(_add('a'))
      ..record(_add('b'));

    final undo = history.undo()!;

    expect(undo.removedStrokes.single.id, 'b');
    expect(undo.addedStrokes, isEmpty);
    expect(history.canRedo, isTrue);
  });

  test('redo returns the undone change', () {
    final history = UndoHistory()..record(_add('a'));
    history.undo();

    expect(history.redo()!.addedStrokes.single.id, 'a');
    expect(history.canRedo, isFalse);
    expect(history.canUndo, isTrue);
  });

  test('a new change clears what could be redone', () {
    final history = UndoHistory()..record(_add('a'));
    history.undo();

    history.record(_add('b'));

    expect(history.canRedo, isFalse);
    expect(history.redo(), isNull);
  });

  test('keeps only the most recent changes', () {
    final history = UndoHistory(limit: 2)
      ..record(_add('a'))
      ..record(_add('b'))
      ..record(_add('c'));

    expect(history.undo()!.removedStrokes.single.id, 'c');
    expect(history.undo()!.removedStrokes.single.id, 'b');
    expect(history.undo(), isNull);
  });

  test('forgets the changes to a deleted page', () {
    final history = UndoHistory()
      ..record(_add('a'))
      ..record(_add('b', pageId: 'other'))
      ..record(_add('c'));
    history.undo();

    history.forgetPage('page');

    expect(history.canRedo, isFalse);
    expect(history.undo()!.removedStrokes.single.id, 'b');
    expect(history.canUndo, isFalse);
  });
}
