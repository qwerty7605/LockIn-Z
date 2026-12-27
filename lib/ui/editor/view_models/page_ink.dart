import 'dart:ui' show Offset;

import 'package:flutter/foundation.dart';

import '../../../data/services/pdf_reader.dart';
import '../../../domain/models/notebook_page.dart';
import '../../../domain/models/stroke.dart';
import '../../../domain/models/page_change.dart';
import '../../../domain/models/page_image.dart';
import '../../../domain/models/page_text.dart';
import '../ink/eraser_cursor.dart';
import '../ink/laser_marks.dart';
import '../ink/erasing.dart';
import '../ink/page_image_frame.dart';
import '../ink/rendered_stroke.dart';
import '../ink/selection_painter.dart';
import '../ink/selection_transform.dart';

/// What's on one page: its images, its finished strokes, the stroke being
/// drawn and the eraser.
/// The page paints straight from these, so drawing rebuilds no widgets.
///
/// A page far from view is unloaded: a big notebook has far more on its
/// pages than fits in memory. What's put on it meanwhile shows, and the rest
/// comes with [load].
class PageInk {
  PageInk(
    this.pageId,
    List<Stroke> strokes, {
    List<PageImage> images = const [],
    List<PageText> texts = const [],
    this.paper = const PagePaper(),
    this.width = NotebookPage.a4Width,
    this.height = NotebookPage.a4Height,
    this.pdf,
    this.pdfPage,
    String? bookmark,
  }) : _isLoaded = true,
       bookmark = ValueNotifier(bookmark),
       strokes = ValueNotifier([
         for (final stroke in strokes) RenderedStroke(stroke),
       ]),
       images = ValueNotifier(
         List.unmodifiable(<PageImage>[...images]..sort(_byPlacing)),
       ),
       texts = ValueNotifier(
         List.unmodifiable(<PageText>[...texts]..sort(_textByPlacing)),
       );

  /// [page] before what's on it is read; see [load].
  PageInk.unloaded(NotebookPage page, {this.pdfPage})
    : pageId = page.id,
      paper = page.paper,
      width = page.width,
      height = page.height,
      pdf = page.pdf,
      _isLoaded = false,
      bookmark = ValueNotifier(page.bookmark),
      strokes = ValueNotifier(const []),
      images = ValueNotifier(const []),
      texts = ValueNotifier(const []);

  final String pageId;

  /// Whether [strokes], [images] and [texts] hold all that's on the page.
  bool get isLoaded => _isLoaded;
  bool _isLoaded;

  /// Whether what's on the page couldn't be read.
  final ValueNotifier<bool> unreadable = ValueNotifier(false);

  /// The page's lines and colors.
  PagePaper paper;

  /// The page's size in PDF points, the unit of its ink's coordinates.
  final double width;
  final double height;

  /// The PDF page under the ink, for pages imported from a PDF: where it
  /// comes from, and the open page that draws it.
  final PdfPageRef? pdf;
  OpenPdfPage? pdfPage;

  /// The page's bookmark's name, empty if it has none; null when the page
  /// isn't bookmarked.
  final ValueNotifier<String?> bookmark;

  /// Finished strokes, in drawing order.
  final ValueNotifier<List<RenderedStroke>> strokes;

  /// The images, bottom first, under all the ink. Selected images stay
  /// here, and the [selection] says how a drag moves them.
  final ValueNotifier<List<PageImage>> images;

  /// The typed text, bottom first, over the images and under all the ink.
  /// Selected text stays here, like images.
  final ValueNotifier<List<PageText>> texts;

  /// The ids of the tape that shows what's under it, since it was tapped.
  /// Not saved: all tape covers again when the notebook is next opened.
  final ValueNotifier<Set<String>> shownThrough = ValueNotifier(const {});

  /// The stroke being drawn: empty, or one stroke.
  final ValueNotifier<List<RenderedStroke>> active = ValueNotifier(const []);

  /// What the laser pointer drew, until it fades.
  final ValueNotifier<LaserMarks> laser = ValueNotifier(const LaserMarks());

  /// The eraser's outline while erasing.
  final ValueNotifier<EraserCursor?> eraser = ValueNotifier(null);

  /// The lasso being drawn, in page coordinates.
  final ValueNotifier<List<Offset>> lasso = ValueNotifier(const []);

  /// Selected strokes, images and text. Selected strokes are out of [strokes]
  /// while selected, so they can be dragged as one layer.
  final ValueNotifier<InkSelection?> selection = ValueNotifier(null);

  /// Puts all that was saved on the page on it: [ink], [images] and
  /// [texts], each bottom first. [since] are the changes saved after they
  /// were read. What's selected stays selected.
  void load({
    List<RenderedStroke> ink = const [],
    List<PageImage> images = const [],
    List<PageText> texts = const [],
    List<PageChange> since = const [],
  }) {
    _isLoaded = true;
    unreadable.value = false;
    this.images.value = List.unmodifiable(images);
    this.texts.value = List.unmodifiable(texts);
    strokes.value = ink;
    since.forEach(apply);
    // Selected strokes are kept apart from the others.
    final selected = {
      for (final rendered in selection.value?.strokes ?? <RenderedStroke>[])
        rendered.stroke.id,
    };
    if (selected.isEmpty) return;
    strokes.value = [
      for (final rendered in strokes.value)
        if (!selected.contains(rendered.stroke.id)) rendered,
    ];
  }

  /// Lets go of what's on the page, to save memory. Nothing on it may be
  /// selected.
  void unload() {
    _isLoaded = false;
    strokes.value = const [];
    images.value = const [];
    texts.value = const [];
  }

  /// Applies the part of [change] that is on this page.
  void apply(PageChange change) {
    _applyToTexts(change);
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

  void _applyToTexts(PageChange change) {
    final removed = {
      for (final text in change.removedTexts)
        if (text.pageId == pageId) text.id,
    };
    final added = [
      for (final text in change.addedTexts)
        if (text.pageId == pageId) text,
    ];
    if (removed.isEmpty && added.isEmpty) return;
    texts.value = List.unmodifiable(
      <PageText>[
        for (final text in texts.value)
          if (!removed.contains(text.id)) text,
        ...added,
      ]..sort(_textByPlacing),
    );
  }

  /// All the page's strokes in drawing order, the selected ones too.
  List<RenderedStroke> get allStrokes {
    final selected = selection.value?.strokes ?? const [];
    if (selected.isEmpty) return strokes.value;
    return [...strokes.value, ...selected]..sort(_byDrawingOrder);
  }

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

  /// The top text under [point], in page coordinates, if any.
  PageText? textAt(Offset point) {
    for (final text in texts.value.reversed) {
      if (text.covers(point)) return text;
    }
    return null;
  }

  /// Selects the strokes with [strokeIds], the images with [imageIds] and
  /// the text with [textIds], moving the strokes from [strokes] into [selection].
  void select(
    Set<String> strokeIds, {
    Set<String> imageIds = const {},
    Set<String> textIds = const {},
  }) {
    final selected = <RenderedStroke>[];
    final rest = <RenderedStroke>[];
    for (final rendered in strokes.value) {
      (strokeIds.contains(rendered.stroke.id) ? selected : rest).add(rendered);
    }
    final selectedImages = [
      for (final image in images.value)
        if (imageIds.contains(image.id)) image,
    ];
    final selectedTexts = [
      for (final text in texts.value)
        if (textIds.contains(text.id)) text,
    ];
    if (selected.isEmpty && selectedImages.isEmpty && selectedTexts.isEmpty) {
      return;
    }
    if (selected.isNotEmpty) strokes.value = rest;
    selection.value = InkSelection(
      selected,
      images: selectedImages,
      texts: selectedTexts,
    );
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

  /// Replaces the selected strokes, images and text with [updated],
  /// [updatedImages] and [updatedTexts], such as after a move. Images and
  /// text keep their IDs.
  void replaceSelection(
    List<Stroke> updated, {
    List<PageImage> updatedImages = const [],
    List<PageText> updatedTexts = const [],
  }) {
    if (updatedTexts.isNotEmpty) {
      final byId = {for (final text in updatedTexts) text.id: text};
      texts.value = List<PageText>.unmodifiable([
        for (final text in texts.value) byId[text.id] ?? text,
      ]);
    }
    if (updatedImages.isNotEmpty) {
      final byId = {for (final image in updatedImages) image.id: image};
      images.value = List<PageImage>.unmodifiable([
        for (final image in images.value) byId[image.id] ?? image,
      ]);
    }
    selection.value = InkSelection(
      [for (final stroke in updated) RenderedStroke(stroke)],
      images: updatedImages,
      texts: updatedTexts,
    );
  }

  /// Shows the selection moved or resized by [transform], without changing
  /// the strokes yet.
  void transformSelection(SelectionTransform? transform) {
    selection.value = selection.value?.withTransform(transform);
  }

  void dispose() {
    unreadable.dispose();
    bookmark.dispose();
    strokes.dispose();
    images.dispose();
    texts.dispose();
    shownThrough.dispose();
    active.dispose();
    eraser.dispose();
    laser.dispose();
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

int _textByPlacing(PageText a, PageText b) {
  final byTime = a.addedAt.compareTo(b.addedAt);
  return byTime != 0 ? byTime : a.id.compareTo(b.id);
}
