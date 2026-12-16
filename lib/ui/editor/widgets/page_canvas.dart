import 'package:material_ui/material_ui.dart';

import '../../../domain/models/notebook_page.dart';
import '../ink/eraser_cursor.dart';
import '../ink/ink_layer_painter.dart';
import '../ink/ink_pointer.dart';
import '../ink/selection_painter.dart';
import '../view_models/page_ink.dart';
import 'paper_painter.dart';

/// One page as large as fits in the space given, showing its ink and passing
/// pointer input on in page coordinates.
class PageCanvas extends StatelessWidget {
  const PageCanvas({
    super.key,
    required this.ink,
    required this.onPointerDown,
    required this.onPointerMove,
    required this.onPointerUp,
    required this.onPointerCancel,
    this.margin = 16,
  });

  final PageInk ink;
  final ValueChanged<InkPointer> onPointerDown;
  final ValueChanged<InkPointer> onPointerMove;
  final ValueChanged<InkPointer> onPointerUp;

  /// Called with the pointer's ID when the system takes the pointer away.
  final ValueChanged<int> onPointerCancel;

  /// Space between the page and the edges of the screen.
  final double margin;

  static const aspectRatio = NotebookPage.width / NotebookPage.height;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: EdgeInsets.all(margin),
      child: Center(
        child: AspectRatio(
          aspectRatio: aspectRatio,
          // Paper stays white in dark mode, like a real page.
          child: Material(
            color: Colors.white,
            elevation: 2,
            clipBehavior: Clip.hardEdge,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final scale = constraints.maxWidth / NotebookPage.width;
                return Listener(
                  behavior: HitTestBehavior.opaque,
                  onPointerDown: (event) =>
                      onPointerDown(InkPointer.fromEvent(event, scale)),
                  onPointerMove: (event) =>
                      onPointerMove(InkPointer.fromEvent(event, scale)),
                  onPointerUp: (event) =>
                      onPointerUp(InkPointer.fromEvent(event, scale)),
                  onPointerCancel: (event) => onPointerCancel(event.pointer),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      RepaintBoundary(
                        child: CustomPaint(painter: PaperPainter(ink.paper)),
                      ),
                      // Separate layers: drawing repaints only the stroke in
                      // progress, not every finished stroke.
                      RepaintBoundary(
                        child: CustomPaint(
                          painter: InkLayerPainter(ink.strokes),
                        ),
                      ),
                      RepaintBoundary(
                        child: CustomPaint(
                          painter: SelectionPainter(
                            ink.selection,
                            color: colors.primary,
                          ),
                          foregroundPainter: LassoPainter(
                            ink.lasso,
                            color: colors.primary,
                          ),
                        ),
                      ),
                      RepaintBoundary(
                        child: CustomPaint(
                          painter: InkLayerPainter(ink.active),
                          foregroundPainter: EraserCursorPainter(ink.eraser),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
