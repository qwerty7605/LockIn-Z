import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../../domain/models/page_paper.dart';
import '../ink/eraser_cursor.dart';
import '../ink/image_layer_painter.dart';
import '../ink/ink_layer_painter.dart';
import '../ink/ink_pointer.dart';
import '../ink/laser_marks.dart';
import '../ink/selection_painter.dart';
import '../ink/text_layer_painter.dart';
import '../view_models/editor_view_model.dart';
import '../view_models/find_view_model.dart';
import '../view_models/page_ink.dart';
import '../view_models/page_pictures.dart';
import 'found_words.dart';
import 'paper_painter.dart';
import 'paper_ruling.dart';
import 'pdf_page_layer.dart';

/// One page filling the space it's given, showing its paper, images, text and
/// ink and passing pointer input on in page coordinates. The page scroller gives it
/// the page's proportions at the current zoom.
class PageCanvas extends StatelessWidget {
  const PageCanvas({
    super.key,
    required this.ink,
    required this.pictures,
    this.plannerFill,
    this.finder,
    required this.onPointerDown,
    required this.onPointerMove,
    required this.onPointerUp,
    required this.onPointerCancel,
  });

  final PageInk ink;

  /// The decoded images that [ink]'s images show.
  final PagePictures pictures;

  /// For a planner's page, its entries and study time.
  final ValueListenable<PlannerFill>? plannerFill;

  /// Marks the words it finds, while words are looked for.
  final FindViewModel? finder;
  final ValueChanged<InkPointer> onPointerDown;

  /// Called as a pointer that touched this page moves, with where it is on
  /// the screen, as it may have moved onto another page.
  final void Function(InkPointer pointer, Offset globalPosition) onPointerMove;
  final void Function(InkPointer pointer, Offset globalPosition) onPointerUp;

  /// Called with the pointer's ID when the system takes the pointer away.
  final ValueChanged<int> onPointerCancel;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final paperColor = ink.pdf == null ? ink.paper.color : PagePaper.white;
    final onDark = isDarkPaper(paperColor);
    // Paper keeps its color in dark mode, like a real page.
    return Material(
      color: Color(paperColor),
      elevation: 2,
      clipBehavior: Clip.hardEdge,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final scale = constraints.maxWidth / ink.width;
          return Listener(
            behavior: HitTestBehavior.opaque,
            onPointerDown: (event) =>
                onPointerDown(InkPointer.fromEvent(event, scale)),
            onPointerMove: (event) => onPointerMove(
              InkPointer.fromEvent(event, scale),
              event.position,
            ),
            onPointerUp: (event) =>
                onPointerUp(InkPointer.fromEvent(event, scale), event.position),
            onPointerCancel: (event) => onPointerCancel(event.pointer),
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (ink.pdfPage case final pdfPage?)
                  PdfPageLayer(page: pdfPage),
                RepaintBoundary(
                  child: CustomPaint(
                    painter: PaperPainter(
                      ink.paper,
                      pageSize: Size(ink.width, ink.height),
                    ),
                  ),
                ),
                if ((ink.paper.template, plannerFill) case (
                  final template?,
                  final fill?,
                ))
                  RepaintBoundary(
                    child: CustomPaint(
                      painter: PlannerEntriesPainter(
                        template,
                        fill,
                        pageSize: Size(ink.width, ink.height),
                      ),
                    ),
                  ),
                // Images lie under all the ink, so writing on them shows.
                RepaintBoundary(
                  child: CustomPaint(
                    painter: ImageLayerPainter(
                      images: ink.images,
                      selection: ink.selection,
                      pictures: pictures,
                      pageWidth: ink.width,
                    ),
                  ),
                ),
                RepaintBoundary(
                  child: CustomPaint(
                    painter: TextLayerPainter(
                      texts: ink.texts,
                      selection: ink.selection,
                      pageWidth: ink.width,
                    ),
                  ),
                ),
                // Separate layers: drawing repaints only the stroke in
                // progress, not every finished stroke.
                RepaintBoundary(
                  child: CustomPaint(
                    painter: InkLayerPainter(
                      ink.strokes,
                      shownThrough: ink.shownThrough,
                      onDark: onDark,
                      pageWidth: ink.width,
                    ),
                  ),
                ),
                RepaintBoundary(
                  child: CustomPaint(
                    painter: SelectionPainter(
                      ink.selection,
                      color: colors.primary,
                      onDark: onDark,
                      pageWidth: ink.width,
                    ),
                    foregroundPainter: LassoPainter(
                      ink.lasso,
                      color: colors.primary,
                      pageWidth: ink.width,
                    ),
                  ),
                ),
                RepaintBoundary(
                  child: CustomPaint(
                    painter: InkLayerPainter(
                      ink.active,
                      onDark: onDark,
                      pageWidth: ink.width,
                    ),
                    foregroundPainter: EraserCursorPainter(
                      ink.eraser,
                      pageWidth: ink.width,
                    ),
                  ),
                ),
                IgnorePointer(
                  child: LaserLayer(ink.laser, pageWidth: ink.width),
                ),
                // A ribbon on the corner of a bookmarked page. It doesn't
                // take touches, so writing there still works.
                ValueListenableBuilder(
                  valueListenable: ink.bookmark,
                  builder: (context, bookmark, _) => bookmark == null
                      ? const SizedBox.shrink()
                      : Positioned(
                          top: 0,
                          right: 24 * scale,
                          child: IgnorePointer(
                            child: Icon(
                              Icons.bookmark,
                              size: 28 * scale,
                              color: colors.primary,
                              semanticLabel: 'Bookmarked',
                            ),
                          ),
                        ),
                ),
                if (finder case final finder?)
                  FoundWords(finder: finder, page: ink, onDark: onDark),
              ],
            ),
          );
        },
      ),
    );
  }
}
