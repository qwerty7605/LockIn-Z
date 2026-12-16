import 'package:flutter/foundation.dart';

import '../../../domain/models/stroke.dart';
import '../../../domain/models/stroke_change.dart';
import '../ink/eraser_cursor.dart';
import '../ink/rendered_stroke.dart';

/// The ink on one page: its finished strokes, the stroke being drawn and
/// the eraser.
/// The page paints straight from these, so drawing rebuilds no widgets.
class PageInk {
  PageInk(this.pageId, List<Stroke> strokes)
    : strokes = ValueNotifier([
        for (final stroke in strokes) RenderedStroke(stroke),
      ]);

  final String pageId;

  /// Finished strokes, in drawing order.
  final ValueNotifier<List<RenderedStroke>> strokes;

  /// The stroke being drawn: empty, or one stroke.
  final ValueNotifier<List<RenderedStroke>> active = ValueNotifier(const []);

  /// The eraser's outline while erasing.
  final ValueNotifier<EraserCursor?> eraser = ValueNotifier(null);

  /// Applies the part of [change] that is on this page.
  void apply(StrokeChange change) {
    final removed = {
      for (final stroke in change.removed)
        if (stroke.pageId == pageId) stroke.id,
    };
    final added = [
      for (final stroke in change.added)
        if (stroke.pageId == pageId) RenderedStroke(stroke),
    ];
    if (removed.isEmpty && added.isEmpty) return;
    strokes.value = [
      for (final rendered in strokes.value)
        if (!removed.contains(rendered.stroke.id)) rendered,
      ...added,
    ]..sort(_byDrawingOrder);
  }

  void dispose() {
    strokes.dispose();
    active.dispose();
    eraser.dispose();
  }
}

int _byDrawingOrder(RenderedStroke a, RenderedStroke b) {
  final byTime = a.stroke.startedAt.compareTo(b.stroke.startedAt);
  return byTime != 0 ? byTime : a.stroke.id.compareTo(b.stroke.id);
}
