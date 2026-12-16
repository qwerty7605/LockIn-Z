import 'stroke.dart';

/// The strokes one user action removed and added. Drawing adds a stroke,
/// erasing removes some, and moving or recoloring replaces strokes with
/// edited copies that keep their IDs. Undo applies the [inverse].
class StrokeChange {
  const StrokeChange({this.added = const [], this.removed = const []});

  final List<Stroke> added;
  final List<Stroke> removed;

  StrokeChange get inverse => StrokeChange(added: removed, removed: added);

  bool get isEmpty => added.isEmpty && removed.isEmpty;
}
