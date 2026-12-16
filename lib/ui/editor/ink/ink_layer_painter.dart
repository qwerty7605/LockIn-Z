import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';

import 'rendered_stroke.dart';

/// Strokes started from [from] up to, but not including, [to] are drawn
/// faded: ink a recording playing hasn't reached yet.
typedef InkFade = ({DateTime from, DateTime to});

/// Paints a layer of strokes, scaled from page coordinates to the widget.
/// Repaints whenever [strokes] or [fade] changes, without rebuilding any
/// widgets.
class InkLayerPainter extends CustomPainter {
  InkLayerPainter(this.strokes, {required this.pageWidth, this.fade})
    : super(
        repaint: fade == null ? strokes : Listenable.merge([strokes, fade]),
      );

  final ValueListenable<List<RenderedStroke>> strokes;

  /// Which strokes to draw faded, if any.
  final ValueListenable<InkFade?>? fade;

  /// The page's width in page coordinates.
  final double pageWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final layer = strokes.value;
    if (layer.isEmpty) return;
    final fade = this.fade?.value;
    canvas
      ..save()
      ..scale(size.width / pageWidth);
    for (final stroke in layer) {
      final startedAt = stroke.stroke.startedAt;
      final faded =
          fade != null &&
          !startedAt.isBefore(fade.from) &&
          startedAt.isBefore(fade.to);
      canvas.drawPath(stroke.path, faded ? stroke.fadedPaint : stroke.paint);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(InkLayerPainter oldDelegate) =>
      oldDelegate.strokes != strokes ||
      oldDelegate.fade != fade ||
      oldDelegate.pageWidth != pageWidth;
}
