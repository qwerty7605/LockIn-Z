import 'dart:math' as math;
import 'dart:ui';

import '../../../domain/models/page_image.dart';
import '../../../domain/models/stroke.dart';
import 'page_image_frame.dart';

/// Moves, resizes and turns selected ink and images: points scale by
/// [scale] and turn clockwise by [rotation] about [origin], then move by
/// [offset]. Line widths scale too, so ink keeps its look.
class SelectionTransform {
  const SelectionTransform({
    required this.origin,
    this.offset = Offset.zero,
    this.scale = 1,
    this.rotation = 0,
  });

  /// Moves [bounds] by [delta].
  factory SelectionTransform.move(Rect bounds, Offset delta) =>
      SelectionTransform(origin: bounds.topLeft, offset: delta);

  /// Resizes [bounds] as if its bottom-right corner were dragged by [delta],
  /// keeping its top-left corner and its proportions. It can't shrink below
  /// [minSize] page points across, or grow past [maxScale] times its size.
  factory SelectionTransform.resize(
    Rect bounds,
    Offset delta, {
    double minSize = 4,
    double maxScale = 20,
  }) {
    final diagonal = bounds.bottomRight - bounds.topLeft;
    final lengthSquared = diagonal.distanceSquared;
    if (lengthSquared == 0) return SelectionTransform(origin: bounds.topLeft);
    // How far along the diagonal the dragged corner is now.
    final corner = diagonal + delta;
    final scale =
        (corner.dx * diagonal.dx + corner.dy * diagonal.dy) / lengthSquared;
    final longest = math.max(diagonal.dx, diagonal.dy);
    final smallest = math.min(1.0, minSize / longest);
    return SelectionTransform(
      origin: bounds.topLeft,
      scale: scale.clamp(smallest, maxScale),
    );
  }

  /// Turns [bounds] about its middle as far as a handle dragged from [from]
  /// to [to] goes around it. A selection already [turned] that far ends up
  /// turned a whole number of quarter turns when it's within [snap]
  /// radians of one, so pictures are easy to stand straight.
  factory SelectionTransform.rotate(
    Rect bounds,
    Offset from,
    Offset to, {
    double turned = 0,
    double snap = 0.07,
  }) {
    final center = bounds.center;
    if (from == center || to == center) {
      return SelectionTransform(origin: center);
    }
    final angle = (to - center).direction - (from - center).direction;
    const quarter = math.pi / 2;
    final total = turned + angle;
    final nearest = (total / quarter).roundToDouble() * quarter;
    return SelectionTransform(
      origin: center,
      rotation: (total - nearest).abs() <= snap ? nearest - turned : angle,
    );
  }

  final Offset origin;
  final Offset offset;
  final double scale;

  /// How far it turns clockwise, in radians.
  final double rotation;

  bool get isIdentity =>
      offset == Offset.zero && scale == 1 && rotation % (2 * math.pi) == 0;

  Offset apply(Offset point) {
    final from = (point - origin) * scale;
    if (rotation == 0) return origin + from + offset;
    final cos = math.cos(rotation);
    final sin = math.sin(rotation);
    return origin +
        Offset(from.dx * cos - from.dy * sin, from.dx * sin + from.dy * cos) +
        offset;
  }

  /// [rect] moved and resized. For transforms that don't turn.
  Rect applyToRect(Rect rect) =>
      Rect.fromPoints(apply(rect.topLeft), apply(rect.bottomRight));

  Stroke applyToStroke(Stroke stroke) => stroke.copyWith(
    width: stroke.width * scale,
    points: List.unmodifiable([
      for (final point in stroke.points)
        if (apply(Offset(point.x, point.y)) case final moved)
          StrokePoint(
            x: moved.dx,
            y: moved.dy,
            pressure: point.pressure,
            tilt: point.tilt,
            orientation: point.orientation,
            time: point.time,
          ),
    ]),
  );

  /// [image] moved, resized and turned: its middle goes where the
  /// transform takes it, and it turns with the rest.
  PageImage applyToImage(PageImage image) {
    final middle = apply(image.frame.center);
    final width = image.width * scale;
    final height = image.height * scale;
    return image.copyWith(
      x: middle.dx - width / 2,
      y: middle.dy - height / 2,
      width: width,
      height: height,
      rotation: rotation == 0
          ? image.rotation
          : normalizedTurn(image.rotation + rotation),
    );
  }
}
