import 'dart:ui' show Offset;

import 'package:flutter/foundation.dart';

import '../../../data/services/pdf_reader.dart';
import '../../../domain/models/notebook_page.dart';
import '../../../domain/models/stroke.dart';
import '../../../domain/models/page_change.dart';
import '../ink/eraser_cursor.dart';
import '../ink/rendered_stroke.dart';
import '../ink/selection_painter.dart';
import '../ink/selection_transform.dart';

/// The ink on one page: its finished strokes, the stroke being drawn and
/// the eraser.
/// The page paints straight from these, so drawing rebuilds no widgets.
class PageInk {
  PageInk(
    this.pageId,
    List<Stroke> strokes, {
    this.paper = PaperStyle.blank,
    this.width = NotebookPage.a4Width,
    this.height = NotebookPage.a4Height,
    this.pdf,
    this.pdfPage,
  }) : strokes = ValueNotifier([
         for (final stroke in strokes) RenderedStroke(stroke),
       ]);

  final String pageId;

  /// The page's ruling.
  PaperStyle paper;

  /// The page's size in PDF points, the unit of its ink's coordinates.
  final double width;
  final double height;

  /// The PDF page under the ink, for pages imported from a PDF: where it
  /// comes from, and the open page that draws it.
  final PdfPageRef? pdf;
  final OpenPdfPage? pdfPage;

  /// Finished strokes, in drawing order.
  final ValueNotifier<List<RenderedStroke>> strokes;

  /// The stroke being drawn: empty, or one stroke.
  final ValueNotifier<List<RenderedStroke>> active = ValueNotifier(const []);

  /// The eraser's outline while erasing.
  final ValueNotifier<EraserCursor?> eraser = ValueNotifier(null);

  /// The lasso being drawn, in page coordinates.
  final ValueNotifier<List<Offset>> lasso = ValueNotifier(const []);

  /// Selected strokes. While selected they're out of [strokes], so they can
  /// be dragged as one layer.
  final ValueNotifier<InkSelection?> selection = ValueNotifier(null);

  /// Applies the part of [change] that is on this page.
  void apply(PageChange change) {
    final removed = {
      for (final stroke in change.removedStrokes)
        if (stroke.pageId == pageId) stroke.id,
    };
    final added = [
      for (final stroke in change.addedStrokes)
        if (stroke.pageId == pageId) RenderedStroke(stroke),
    ];
    if (removed.isEmpty && added.isEmpty) return;
    strokes.value = [
      for (final rendered in strokes.value)
        if (!removed.contains(rendered.stroke.id)) rendered,
      ...added,
    ]..sort(_byDrawingOrder);
  }

  /// Moves the strokes with [ids] from [strokes] into [selection].
  void select(Set<String> ids) {
    final selected = <RenderedStroke>[];
    final rest = <RenderedStroke>[];
    for (final rendered in strokes.value) {
      (ids.contains(rendered.stroke.id) ? selected : rest).add(rendered);
    }
    if (selected.isEmpty) return;
    strokes.value = rest;
    selection.value = InkSelection(selected);
  }

  /// Puts the selected strokes back among [strokes].
  void deselect() {
    final selected = selection.value;
    if (selected == null) return;
    selection.value = null;
    strokes.value = [...strokes.value, ...selected.strokes]
      ..sort(_byDrawingOrder);
  }

  /// Replaces the selected strokes with [updated], such as after a move.
  void replaceSelection(List<Stroke> updated) {
    selection.value = InkSelection([
      for (final stroke in updated) RenderedStroke(stroke),
    ]);
  }

  /// Shows the selection moved or resized by [transform], without changing
  /// the strokes yet.
  void transformSelection(SelectionTransform? transform) {
    selection.value = selection.value?.withTransform(transform);
  }

  void dispose() {
    strokes.dispose();
    active.dispose();
    eraser.dispose();
    lasso.dispose();
    selection.dispose();
  }
}

int _byDrawingOrder(RenderedStroke a, RenderedStroke b) {
  final byTime = a.stroke.startedAt.compareTo(b.stroke.startedAt);
  return byTime != 0 ? byTime : a.stroke.id.compareTo(b.stroke.id);
}
