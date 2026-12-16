import 'dart:math' as math;
import 'dart:ui';

import '../../../domain/models/stroke.dart';

/// Moves and resizes selected ink: points scale by [scale] about [origin],
/// then move by [offset]. Line widths scale too, so ink keeps its look.
class SelectionTransform {
  const SelectionTransform({
    required this.origin,
    this.offset = Offset.zero,
    this.scale = 1,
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

  final Offset origin;
  final Offset offset;
  final double scale;

  bool get isIdentity => offset == Offset.zero && scale == 1;

  Offset apply(Offset point) => origin + (point - origin) * scale + offset;

  Rect applyToRect(Rect rect) =>
      Rect.fromPoints(apply(rect.topLeft), apply(rect.bottomRight));

  Stroke applyToStroke(Stroke stroke) => stroke.copyWith(
    width: stroke.width * scale,
    points: List.unmodifiable([
      for (final point in stroke.points)
        StrokePoint(
          x: origin.dx + (point.x - origin.dx) * scale + offset.dx,
          y: origin.dy + (point.y - origin.dy) * scale + offset.dy,
          pressure: point.pressure,
          tilt: point.tilt,
          orientation: point.orientation,
          time: point.time,
        ),
    ]),
  );
}
