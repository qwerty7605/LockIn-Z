import 'stroke.dart';

/// What one user action changed on pages. Drawing adds a stroke, erasing
/// removes some, and moving or recoloring replaces strokes with edited
/// copies that keep their IDs. Undo applies the [inverse].
class PageChange {
  const PageChange({
    this.addedStrokes = const [],
    this.removedStrokes = const [],
  });

  final List<Stroke> addedStrokes;
  final List<Stroke> removedStrokes;

  PageChange get inverse =>
      PageChange(addedStrokes: removedStrokes, removedStrokes: addedStrokes);

  bool get isEmpty => addedStrokes.isEmpty && removedStrokes.isEmpty;
}
