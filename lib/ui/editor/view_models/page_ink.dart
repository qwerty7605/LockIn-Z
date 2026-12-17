import 'dart:ui' show Offset;

import 'package:flutter/foundation.dart';

import '../../../data/services/pdf_reader.dart';
import '../../../domain/models/notebook_page.dart';
import '../../../domain/models/stroke.dart';
import '../../../domain/models/page_change.dart';
import '../../../domain/models/page_image.dart';
import '../ink/eraser_cursor.dart';
import '../ink/erasing.dart';
import '../ink/page_image_frame.dart';
import '../ink/rendered_stroke.dart';
import '../ink/selection_painter.dart';
import '../ink/selection_transform.dart';

/// What's on one page: its images, its finished strokes, the stroke being
/// drawn and the eraser.
/// The page paints straight from these, so drawing rebuilds no widgets.
class PageInk {
  PageInk(
    this.pageId,
    List<Stroke> strokes, {
    List<PageImage> images = const [],
    this.paper = PaperStyle.blank,
    this.width = NotebookPage.a4Width,
    this.height = NotebookPage.a4Height,
    this.pdf,
    this.pdfPage,
  }) : strokes = ValueNotifier([
         for (final stroke in strokes) RenderedStroke(stroke),
       ]),
       images = ValueNotifier(
         List.unmodifiable(<PageImage>[...images]..sort(_byPlacing)),
       );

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

  /// The images, bottom first, under all the ink. Selected images stay
  /// here, and the [selection] says how a drag moves them.
  final ValueNotifier<List<PageImage>> images;

  /// The ids of the tape that shows what's under it, since it was tapped.
  /// Not saved: all tape covers again when the notebook is next opened.
  final ValueNotifier<Set<String>> shownThrough = ValueNotifier(const {});

  /// The stroke being drawn: empty, or one stroke.
  final ValueNotifier<List<RenderedStroke>> active = ValueNotifier(const []);

  /// The eraser's outline while erasing.
  final ValueNotifier<EraserCursor?> eraser = ValueNotifier(null);

  /// The lasso being drawn, in page coordinates.
  final ValueNotifier<List<Offset>> lasso = ValueNotifier(const []);

  /// Selected strokes and images. Selected strokes are out of [strokes]
  /// while selected, so they can be dragged as one layer.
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
    if (removed.isNotEmpty || added.isNotEmpty) {
      strokes.value = [
        for (final rendered in strokes.value)
          if (!removed.contains(rendered.stroke.id)) rendered,
        ...added,
      ]..sort(_byDrawingOrder);
    }
    final removedImages = {
      for (final image in change.removedImages)
        if (image.pageId == pageId) image.id,
    };
    final addedImages = [
      for (final image in change.addedImages)
        if (image.pageId == pageId) image,
    ];
    if (removedImages.isNotEmpty || addedImages.isNotEmpty) {
      images.value = List.unmodifiable(
        <PageImage>[
          for (final image in images.value)
            if (!removedImages.contains(image.id)) image,
          ...addedImages,
        ]..sort(_byPlacing),
      );
    }
  }

  /// All the page's strokes in drawing order, the selected ones too.
  List<RenderedStroke> get allStrokes {
    final selected = selection.value?.strokes ?? const [];
    if (selected.isEmpty) return strokes.value;
    return [...strokes.value, ...selected]..sort(_byDrawingOrder);
  }

  /// The page's tape.
  Iterable<Stroke> get tape => [
    for (final rendered in allStrokes)
      if (rendered.stroke.tool == StrokeTool.tape) rendered.stroke,
  ];

  /// The top tape under [point], in page coordinates, if any.
  Stroke? tapeAt(Offset point) {
    final touch = EraserSweep(point, point, 1);
    for (final rendered in strokes.value.reversed) {
      if (rendered.stroke.tool == StrokeTool.tape &&
          rendered.bounds.contains(point) &&
          touchesStroke(rendered.stroke, touch)) {
        return rendered.stroke;
      }
    }
    return null;
  }

  /// The top image under [point], in page coordinates, if any.
  PageImage? imageAt(Offset point) {
    for (final image in images.value.reversed) {
      if (image.covers(point)) return image;
    }
    return null;
  }

  /// Selects the strokes with [strokeIds] and the images with [imageIds],
  /// moving the strokes from [strokes] into [selection].
  void select(Set<String> strokeIds, {Set<String> imageIds = const {}}) {
    final selected = <RenderedStroke>[];
    final rest = <RenderedStroke>[];
    for (final rendered in strokes.value) {
      (strokeIds.contains(rendered.stroke.id) ? selected : rest).add(rendered);
    }
    final selectedImages = [
      for (final image in images.value)
        if (imageIds.contains(image.id)) image,
    ];
    if (selected.isEmpty && selectedImages.isEmpty) return;
    if (selected.isNotEmpty) strokes.value = rest;
    selection.value = InkSelection(selected, images: selectedImages);
  }

  /// Puts the selected strokes back among [strokes].
  void deselect() {
    final selected = selection.value;
    if (selected == null) return;
    selection.value = null;
    if (selected.strokes.isEmpty) return;
    strokes.value = [...strokes.value, ...selected.strokes]
      ..sort(_byDrawingOrder);
  }

  /// Replaces the selected strokes and images with [updated] and
  /// [updatedImages], such as after a move. Images keep their IDs.
  void replaceSelection(
    List<Stroke> updated, {
    List<PageImage> updatedImages = const [],
  }) {
    if (updatedImages.isNotEmpty) {
      final byId = {for (final image in updatedImages) image.id: image};
      images.value = List<PageImage>.unmodifiable([
        for (final image in images.value) byId[image.id] ?? image,
      ]);
    }
    selection.value = InkSelection([
      for (final stroke in updated) RenderedStroke(stroke),
    ], images: updatedImages);
  }

  /// Shows the selection moved or resized by [transform], without changing
  /// the strokes yet.
  void transformSelection(SelectionTransform? transform) {
    selection.value = selection.value?.withTransform(transform);
  }

  void dispose() {
    strokes.dispose();
    images.dispose();
    shownThrough.dispose();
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

int _byPlacing(PageImage a, PageImage b) {
  final byTime = a.addedAt.compareTo(b.addedAt);
  return byTime != 0 ? byTime : a.id.compareTo(b.id);
}
