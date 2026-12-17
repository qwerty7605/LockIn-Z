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
        for (final image in images) image.bounds,
      ].reduce((a, b) => a.expandToInclude(b)),
      transform = null;

  const InkSelection._(this.strokes, this.images, this.bounds, this.transform);

  /// Space between the ink and the frame around it, in page points.
  static const framePadding = 4.0;

  /// How far the turning handle is from the frame, in pixels.
  static const turnHandleGap = 36.0;

  final List<RenderedStroke> strokes;
  final List<PageImage> images;

  /// The area the strokes and images cover, before [transform].
  final Rect bounds;

  /// How a drag in progress moves, resizes or turns the selection, if one
  /// is.
  final SelectionTransform? transform;

  /// How far the selected images are turned, if they're all turned alike;
  /// otherwise 0.
  double get turned {
    final turns = {for (final image in images) image.rotation};
    return turns.length == 1 ? turns.single : 0;
  }

  /// The frame's corners, clockwise from the top left. While the selection
  /// is turning, its frame turns with it.
  List<Offset> get frameCorners {
    final transform =
        this.transform ?? SelectionTransform(origin: bounds.topLeft);
    final cos = math.cos(transform.rotation) * framePadding;
    final sin = math.sin(transform.rotation) * framePadding;
    // The padding, turned like the rest.
    Offset pad(double dx, double dy) =>
        Offset(dx * cos - dy * sin, dx * sin + dy * cos);
    return [
      transform.apply(bounds.topLeft) + pad(-1, -1),
      transform.apply(bounds.topRight) + pad(1, -1),
      transform.apply(bounds.bottomRight) + pad(1, 1),
      transform.apply(bounds.bottomLeft) + pad(-1, 1),
    ];
  }

  /// The area the frame covers, with the resize handle at its bottom-right
  /// corner.
  Rect get frame {
    final corners = frameCorners;
    final xs = [for (final corner in corners) corner.dx];
    final ys = [for (final corner in corners) corner.dy];
    return Rect.fromLTRB(
      xs.reduce(math.min),
      ys.reduce(math.min),
      xs.reduce(math.max),
      ys.reduce(math.max),
    );
  }

  /// Where the turning handle is, and the spot on the frame it hangs from,
  /// in page points: [turnHandleGap] pixels above the middle of the
  /// frame's top, or below its bottom if the page has no room above, or
  /// inside its top if it has no room below either. [pixel] is a pixel's
  /// size in page points. While the selection is turning, the handle turns
  /// with it.
  ({Offset handle, Offset anchor}) turnHandle({
    required double pixel,
    required double pageHeight,
  }) {
    final transform = this.transform;
    final turning = transform != null && transform.rotation != 0;
    final frame = turning ? bounds.inflate(framePadding) : this.frame;
    final gap = turnHandleGap * pixel;
    final (anchor, handle) = frame.top - gap >= 0
        ? (frame.topCenter, frame.topCenter.translate(0, -gap))
        : frame.bottom + gap <= pageHeight
        ? (frame.bottomCenter, frame.bottomCenter.translate(0, gap))
        : (frame.topCenter, frame.topCenter.translate(0, gap));
    if (!turning) return (handle: handle, anchor: anchor);
    return (handle: transform.apply(handle), anchor: transform.apply(anchor));
  }

  InkSelection withTransform(SelectionTransform? transform) =>
      InkSelection._(strokes, images, bounds, transform);
}

/// Paints the selected strokes and a dashed frame with a resize handle and
/// a turning handle.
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

  /// The turning handle's radius, in pixels.
  static const turnHandleRadius = 10.0;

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
        ..rotate(transform.rotation)
        ..scale(transform.scale)
        ..translate(-transform.origin.dx, -transform.origin.dy);
    }
    for (final stroke in current.strokes) {
      canvas.drawPath(stroke.path, stroke.paint);
    }
    canvas.restore();

    // The frame stays the same thickness at any zoom.
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..color = color;
    final fill = Paint()..color = const Color(0xFFFFFFFF);
    final turn = current.turnHandle(
      pixel: 1 / scale,
      pageHeight: size.height / scale,
    );
    final handle = turn.handle * scale;
    canvas.drawLine(turn.anchor * scale, handle, line);
    final corners = [for (final corner in current.frameCorners) corner * scale];
    for (final (i, corner) in corners.indexed) {
      _drawDashedLine(canvas, corner, corners[(i + 1) % 4], line);
    }
    canvas
      ..drawCircle(corners[2], handleRadius, fill)
      ..drawCircle(corners[2], handleRadius, line)
      ..drawCircle(handle, turnHandleRadius, fill)
      ..drawCircle(handle, turnHandleRadius, line);
    _drawTurnArrow(canvas, handle, line);
  }

  /// A curved arrow going clockwise around [center].
  static void _drawTurnArrow(Canvas canvas, Offset center, Paint line) {
    const radius = 5.0;
    const head = 2.5;
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,
      math.pi * 1.5,
      false,
      line,
    );
    // The arc ends on the left, going up.
    final tip = center.translate(-radius, -1.5);
    canvas
      ..drawLine(tip, tip.translate(-head, head), line)
      ..drawLine(tip, tip.translate(head, head), line);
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

void _drawDashedLine(Canvas canvas, Offset from, Offset to, Paint paint) {
  const dash = 6.0;
  const gap = 4.0;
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
