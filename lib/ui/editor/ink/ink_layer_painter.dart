import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';

import 'rendered_stroke.dart';

/// Paints a layer of strokes, scaled from page coordinates to the widget.
/// Repaints whenever [strokes] changes, without rebuilding any widgets.
class InkLayerPainter extends CustomPainter {
  InkLayerPainter(
    this.strokes, {
    required this.pageWidth,
    this.shownThrough,
    this.onDark = false,
  }) : super(repaint: Listenable.merge([strokes, shownThrough]));

  final ValueListenable<List<RenderedStroke>> strokes;

  /// The ids of the tape that shows what's under it.
  final ValueListenable<Set<String>>? shownThrough;

  /// Whether the paper is dark.
  final bool onDark;

  /// The page's width in page coordinates.
  final double pageWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final layer = strokes.value;
    if (layer.isEmpty) return;
    canvas
      ..save()
      ..scale(size.width / pageWidth);
    final shown = shownThrough?.value ?? const <String>{};
    for (final stroke in layer) {
      final showsThrough = shown.contains(stroke.stroke.id);
      stroke.paintOn(
        canvas,
        showsThrough
            ? stroke.shownThroughPaint
            : onDark
            ? stroke.onDarkPaint
            : stroke.paint,
        plain: showsThrough,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(InkLayerPainter oldDelegate) =>
      oldDelegate.strokes != strokes ||
      oldDelegate.shownThrough != shownThrough ||
      oldDelegate.onDark != onDark ||
      oldDelegate.pageWidth != pageWidth;
}
