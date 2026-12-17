import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';

import '../../../domain/models/page_image.dart';
import 'page_image_frame.dart';
import 'rendered_stroke.dart';
import 'selection_transform.dart';

/// Selected strokes and images. The strokes are painted apart from the rest
/// of the page, so dragging them only moves a layer and doesn't rebuild
/// their outlines. Images stay under the ink, where the image layer draws
/// them moved by the [transform].
@immutable
class InkSelection {
  InkSelection(this.strokes, {this.images = const []})
    : assert(strokes.isNotEmpty || images.isNotEmpty),
      bounds = [
        for (final stroke in strokes) stroke.bounds,
        for (final image in images) image.frame,
      ].reduce((a, b) => a.expandToInclude(b)),
      transform = null;

  const InkSelection._(this.strokes, this.images, this.bounds, this.transform);

  /// Space between the ink and the frame around it, in page points.
  static const framePadding = 4.0;

  final List<RenderedStroke> strokes;
  final List<PageImage> images;

  /// The area the strokes and images cover, before [transform].
  final Rect bounds;

  /// How a drag in progress moves or resizes the selection, if one is.
  final SelectionTransform? transform;

  /// The frame shown around the selection, with the resize handle at its
  /// bottom-right corner.
  Rect get frame =>
      (transform?.applyToRect(bounds) ?? bounds).inflate(framePadding);

  InkSelection withTransform(SelectionTransform? transform) =>
      InkSelection._(strokes, images, bounds, transform);
}

/// Paints the selected strokes and a dashed frame with a resize handle.
class SelectionPainter extends CustomPainter {
  SelectionPainter(
    this.selection, {
    required this.color,
    required this.pageWidth,
  }) : super(repaint: selection);

  final ValueListenable<InkSelection?> selection;

  /// The page's width in page coordinates.
  final double pageWidth;

  /// The frame's color.
  final Color color;

  /// The resize handle's radius, in pixels.
  static const handleRadius = 7.0;

  @override
  void paint(Canvas canvas, Size size) {
    final current = selection.value;
    if (current == null) return;
    final scale = size.width / pageWidth;
    canvas
      ..save()
      ..scale(scale);
    final transform = current.transform;
    if (transform != null) {
      canvas
        ..translate(
          transform.origin.dx + transform.offset.dx,
          transform.origin.dy + transform.offset.dy,
        )
        ..scale(transform.scale)
        ..translate(-transform.origin.dx, -transform.origin.dy);
    }
    for (final stroke in current.strokes) {
      canvas.drawPath(stroke.path, stroke.paint);
    }
    canvas.restore();

    // The frame stays the same thickness at any zoom.
    final frame = current.frame;
    final rect = Rect.fromLTRB(
      frame.left * scale,
      frame.top * scale,
      frame.right * scale,
      frame.bottom * scale,
    );
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..color = color;
    _drawDashedRect(canvas, rect, line);
    canvas
      ..drawCircle(
        rect.bottomRight,
        handleRadius,
        Paint()..color = const Color(0xFFFFFFFF),
      )
      ..drawCircle(rect.bottomRight, handleRadius, line);
  }

  @override
  bool shouldRepaint(SelectionPainter oldDelegate) =>
      oldDelegate.selection != selection ||
      oldDelegate.color != color ||
      oldDelegate.pageWidth != pageWidth;
}

/// Paints the lasso while it's being drawn.
class LassoPainter extends CustomPainter {
  LassoPainter(this.lasso, {required this.color, required this.pageWidth})
    : super(repaint: lasso);

  /// The lasso's points, in page coordinates.
  final ValueListenable<List<Offset>> lasso;
  final Color color;

  /// The page's width in page coordinates.
  final double pageWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final points = lasso.value;
    if (points.length < 2) return;
    final scale = size.width / pageWidth;
    final path = Path()
      ..addPolygon([for (final point in points) point * scale], false);
    canvas
      ..drawPath(path, Paint()..color = color.withValues(alpha: 0.08))
      ..drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..strokeJoin = StrokeJoin.round
          ..color = color,
      );
  }

  @override
  bool shouldRepaint(LassoPainter oldDelegate) =>
      oldDelegate.lasso != lasso ||
      oldDelegate.color != color ||
      oldDelegate.pageWidth != pageWidth;
}

void _drawDashedRect(Canvas canvas, Rect rect, Paint paint) {
  const dash = 6.0;
  const gap = 4.0;
  void dashed(Offset from, Offset to) {
    final length = (to - from).distance;
    if (length == 0) return;
    final direction = (to - from) / length;
    for (var start = 0.0; start < length; start += dash + gap) {
      canvas.drawLine(
        from + direction * start,
        from + direction * math.min(start + dash, length),
        paint,
      );
    }
  }

  dashed(rect.topLeft, rect.topRight);
  dashed(rect.topRight, rect.bottomRight);
  dashed(rect.bottomRight, rect.bottomLeft);
  dashed(rect.bottomLeft, rect.topLeft);
}
