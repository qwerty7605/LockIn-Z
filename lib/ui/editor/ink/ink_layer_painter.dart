import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';

import '../../../domain/models/notebook_page.dart';
import 'rendered_stroke.dart';

/// Paints a layer of strokes, scaled from page coordinates to the widget.
/// Repaints whenever [strokes] changes, without rebuilding any widgets.
class InkLayerPainter extends CustomPainter {
  InkLayerPainter(this.strokes) : super(repaint: strokes);

  final ValueListenable<List<RenderedStroke>> strokes;

  @override
  void paint(Canvas canvas, Size size) {
    final layer = strokes.value;
    if (layer.isEmpty) return;
    canvas
      ..save()
      ..scale(size.width / NotebookPage.width);
    for (final stroke in layer) {
      canvas.drawPath(stroke.path, stroke.paint);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(InkLayerPainter oldDelegate) =>
      oldDelegate.strokes != strokes;
}
