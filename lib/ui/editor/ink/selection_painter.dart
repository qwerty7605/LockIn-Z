import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';

import '../../../domain/models/page_image.dart';
import '../../../domain/models/page_item.dart';
import '../../../domain/models/page_text.dart';
import 'page_image_frame.dart';
import 'rendered_stroke.dart';
import 'selection_transform.dart';

/// Selected strokes, images and text. The strokes are painted apart from the rest
/// of the page, so dragging them only moves a layer and doesn't rebuild
/// their outlines. Images and text stay under the ink, where their layers
/// draw them moved by the [transform].
@immutable
class InkSelection {
  InkSelection(this.strokes, {this.images = const [], this.texts = const []})
    : assert(strokes.isNotEmpty || images.isNotEmpty || texts.isNotEmpty),
      bounds = [
        for (final stroke in strokes) stroke.bounds,
        for (final image in images) image.bounds,
        for (final text in texts) text.bounds,
      ].reduce((a, b) => a.expandToInclude(b)),
      transform = null;

  InkSelection._(
    this.strokes,
    this.images,
    this.texts,
    this.bounds,
    this.transform,
  );

  /// Space between the ink and the frame around it, in page points.
  static const framePadding = 4.0;

  /// How far the turning handle is from the frame, in pixels.
  static const turnHandleGap = 36.0;

  final List<RenderedStroke> strokes;
  final List<PageImage> images;
  final List<PageText> texts;

  /// The images and text.
  late final List<PageItem> _items = [...images, ...texts];

  /// The area the strokes, images and text cover, before [transform].
  final Rect bounds;

  /// How a drag in progress moves, resizes or turns the selection, if one
  /// is.
  final SelectionTransform? transform;

  /// How far the selected images and text are turned, if they're all turned alike;
  /// otherwise 0.
  double get turned {
    final turns = {for (final item in _items) item.rotation};
    return turns.length == 1 ? turns.single : 0;
  }

  /// How far the frame is tilted: as much as the image or text, if it's
  /// selected alone, but never past halfway to lying on its side.
  late final double tilt = () {
    if (strokes.isNotEmpty || _items.length != 1) return 0.0;
    final rotation = _items.single.rotation;
    return rotation - _quarterTurns(rotation) * math.pi / 2;
  }();

  static int _quarterTurns(double angle) => (angle / (math.pi / 2)).round();

  /// What the frame goes around, before it's tilted by [tilt] about its
  /// middle, and before [transform].
  late final Rect box = () {
    if (tilt == 0) return bounds;
    final item = _items.single;
    final lying = _quarterTurns(item.rotation).isOdd;
    return Rect.fromCenter(
      center: item.frame.center,
      width: lying ? item.height : item.width,
      height: lying ? item.width : item.height,
    );
  }();

  /// The frame's corners, clockwise from the top left. While the selection
  /// is turning, its frame turns with it.
  List<Offset> get frameCorners => _cornersAfter(transform);

  List<Offset> _cornersAfter(SelectionTransform? transform) => [
    for (final side in const [
      Offset(-1, -1),
      Offset(1, -1),
      Offset(1, 1),
      Offset(-1, 1),
    ])
      _onFrame(side, transform),
  ];

  /// The spot to [side] of the frame, such as a corner, once [transform]
  /// moved it. The padding stays as wide, but turns with the rest.
  Offset _onFrame(Offset side, SelectionTransform? transform) {
    final spot = turnedAbout(box.center, SelectionHandle.on(box, side), tilt);
    return (transform?.apply(spot) ?? spot) +
        turnedAbout(
          Offset.zero,
          side * framePadding,
          tilt + (transform?.rotation ?? 0),
        );
  }

  /// The area the frame covers.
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

  /// Whether [point], on the page, is inside the frame.
  bool covers(Offset point) =>
      box.inflate(framePadding).contains(turnedAbout(box.center, point, -tilt));

  /// How long a side must be, in pixels, for a handle in its middle to be
  /// clear of those at its corners.
  static const _roomySide = 80.0;

  /// How thin the frame is, in pixels, when its corners are too close
  /// together to have handles each.
  static const _thin = 40.0;

  /// The handles that resize the selection, and where they are on the
  /// page. Small frames have fewer, so they can be told apart: one around a
  /// level line, for example, has only those at its ends, which make it
  /// longer. [pixel] is a pixel's size in page points.
  Map<SelectionHandle, Offset> resizeHandles({required double pixel}) {
    final width = (box.width + 2 * framePadding) / pixel;
    final height = (box.height + 2 * framePadding) / pixel;
    final onlyText = strokes.isEmpty && images.isEmpty;
    // Text wraps by its sides, so those come before the corners.
    final thin = onlyText ? _roomySide : _thin;
    final flat = height < thin && width >= _roomySide;
    final upright = width < thin && height >= _roomySide;
    // Text is as high as its lines, so there's no stretching it that way,
    // but a table's rows can get more room.
    final onlyLines = onlyText && texts.every((text) => text.table == null);
    final lying = turned == 0 || _quarterTurns(turned).isEven;
    bool useless(SelectionHandle handle) =>
        onlyLines && !handle.isCorner && (handle.side.dx == 0) == lying;
    return {
      for (final handle in SelectionHandle.values)
        if (useless(handle)
            ? false
            : handle.isCorner
            ? !flat && !upright
            : handle.side.dx == 0
            ? upright || (!flat && width >= _roomySide)
            : flat || (!upright && height >= _roomySide))
          handle: _onFrame(handle.side, transform),
    };
  }

  /// The resize handle that a touch at [point] is on, if any: the nearest
  /// within [reach] page points. Inside the frame they reach less far, so
  /// there's always room to touch the selection and move it.
  SelectionHandle? handleAt(
    Offset point, {
    required double reach,
    required double pixel,
  }) {
    final within = covers(point)
        ? math.min(reach, (box.shortestSide + 2 * framePadding) / 4)
        : reach;
    SelectionHandle? nearest;
    var distance = within;
    for (final MapEntry(key: handle, value: at) in resizeHandles(
      pixel: pixel,
    ).entries) {
      final away = (at - point).distance;
      if (away <= distance) {
        distance = away;
        nearest = handle;
      }
    }
    return nearest;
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
    final shown = turning ? null : transform;
    final top = _onFrame(const Offset(0, -1), shown);
    final bottom = _onFrame(const Offset(0, 1), shown);
    final out = turnedAbout(
      Offset.zero,
      Offset(0, -turnHandleGap * pixel),
      tilt,
    );
    final (anchor, handle) = (top + out).dy >= 0
        ? (top, top + out)
        : (bottom - out).dy <= pageHeight
        ? (bottom, bottom - out)
        : (top, top - out);
    if (!turning) return (handle: handle, anchor: anchor);
    return (handle: transform.apply(handle), anchor: transform.apply(anchor));
  }

  InkSelection withTransform(SelectionTransform? transform) =>
      InkSelection._(strokes, images, texts, bounds, transform);
}

/// Paints the selected strokes and a dashed frame with resize handles and a
/// turning handle.
class SelectionPainter extends CustomPainter {
  SelectionPainter(
    this.selection, {
    required this.color,
    required this.pageWidth,
    this.onDark = false,
  }) : super(repaint: selection);

  final ValueListenable<InkSelection?> selection;

  /// Whether the paper is dark.
  final bool onDark;

  /// The page's width in page coordinates.
  final double pageWidth;

  /// The frame's color.
  final Color color;

  /// The radius of resize handles at corners, in pixels.
  static const handleRadius = 7.0;

  /// The length and thickness of those on sides, in pixels.
  static const sideHandleSize = Size(20, 8);

  /// With more strokes than this, a stretch shows them stretched as they
  /// are, line widths too, until it ends: rebuilding them all on each move
  /// would be slow.
  static const _maxRebuilt = 100;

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
    final rebuilds =
        transform != null &&
        transform.stretches &&
        current.strokes.length <= _maxRebuilt;
    if (rebuilds) {
      for (final stroke in current.strokes) {
        final stretched = RenderedStroke(
          transform.applyToStroke(stroke.stroke),
        );
        stretched.paintOn(
          canvas,
          onDark ? stretched.onDarkPaint : stretched.paint,
        );
      }
    } else if (transform != null) {
      canvas
        ..translate(
          transform.origin.dx + transform.offset.dx,
          transform.origin.dy + transform.offset.dy,
        )
        ..rotate(transform.rotation)
        ..rotate(transform.axis)
        ..scale(transform.scaleX, transform.scaleY)
        ..rotate(-transform.axis)
        ..translate(-transform.origin.dx, -transform.origin.dy);
    }
    if (!rebuilds) {
      for (final stroke in current.strokes) {
        stroke.paintOn(canvas, onDark ? stroke.onDarkPaint : stroke.paint);
      }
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
    final top = corners[1] - corners[0];
    for (final MapEntry(key: resize, value: at)
        in current.resizeHandles(pixel: 1 / scale).entries) {
      final center = at * scale;
      if (resize.isCorner) {
        canvas
          ..drawCircle(center, handleRadius, fill)
          ..drawCircle(center, handleRadius, line);
        continue;
      }
      // A pill along the side.
      final pill = RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset.zero,
          width: sideHandleSize.width,
          height: sideHandleSize.height,
        ),
        Radius.circular(sideHandleSize.height / 2),
      );
      canvas
        ..save()
        ..translate(center.dx, center.dy)
        ..rotate(top.direction + (resize.side.dx == 0 ? 0 : math.pi / 2))
        ..drawRRect(pill, fill)
        ..drawRRect(pill, line)
        ..restore();
    }
    canvas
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
      oldDelegate.onDark != onDark ||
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
