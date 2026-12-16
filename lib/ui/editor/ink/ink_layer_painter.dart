import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';

import 'rendered_stroke.dart';

/// Paints a layer of strokes, scaled from page coordinates to the widget.
/// Repaints whenever [strokes] changes, without rebuilding any widgets.
class InkLayerPainter extends CustomPainter {
  InkLayerPainter(this.strokes, {required this.pageWidth})
    : super(repaint: strokes);

  final ValueListenable<List<RenderedStroke>> strokes;

  /// The page's width in page coordinates.
  final double pageWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final layer = strokes.value;
    if (layer.isEmpty) return;
    canvas
      ..save()
      ..scale(size.width / pageWidth);
    for (final stroke in layer) {
      canvas.drawPath(stroke.path, stroke.paint);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(InkLayerPainter oldDelegate) =>
      oldDelegate.strokes != strokes || oldDelegate.pageWidth != pageWidth;
}
