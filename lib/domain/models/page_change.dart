import 'page_image.dart';
import 'page_text.dart';
import 'stroke.dart';

/// What one user action changed on pages. Drawing adds a stroke, erasing
/// removes some, and moving or recoloring replaces strokes with edited
/// copies that keep their IDs. Images and text are added, changed and
/// removed the same way. Undo applies the [inverse].
class PageChange {
  const PageChange({
    this.addedStrokes = const [],
    this.removedStrokes = const [],
    this.addedImages = const [],
    this.removedImages = const [],
    this.addedTexts = const [],
    this.removedTexts = const [],
  });

  final List<Stroke> addedStrokes;
  final List<Stroke> removedStrokes;
  final List<PageImage> addedImages;
  final List<PageImage> removedImages;
  final List<PageText> addedTexts;
  final List<PageText> removedTexts;

  PageChange get inverse => PageChange(
    addedStrokes: removedStrokes,
    removedStrokes: addedStrokes,
    addedImages: removedImages,
    removedImages: addedImages,
    addedTexts: removedTexts,
    removedTexts: addedTexts,
  );

  bool get isEmpty =>
      addedStrokes.isEmpty &&
      removedStrokes.isEmpty &&
      addedImages.isEmpty &&
      removedImages.isEmpty &&
      addedTexts.isEmpty &&
      removedTexts.isEmpty;

  /// The part of this change that isn't on the page with [pageId].
  PageChange withoutPage(String pageId) => PageChange(
    addedStrokes: [
      for (final stroke in addedStrokes)
        if (stroke.pageId != pageId) stroke,
    ],
    removedStrokes: [
      for (final stroke in removedStrokes)
        if (stroke.pageId != pageId) stroke,
    ],
    addedImages: [
      for (final image in addedImages)
        if (image.pageId != pageId) image,
    ],
    removedImages: [
      for (final image in removedImages)
        if (image.pageId != pageId) image,
    ],
    addedTexts: [
      for (final text in addedTexts)
        if (text.pageId != pageId) text,
    ],
    removedTexts: [
      for (final text in removedTexts)
        if (text.pageId != pageId) text,
    ],
  );
}
