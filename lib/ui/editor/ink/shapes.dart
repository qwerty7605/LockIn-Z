import 'dart:math' as math;
import 'dart:ui';

import '../../../domain/models/stroke.dart';
import '../../../domain/models/tool_preferences.dart';

/// The points of a [kind] shape dragged from [from] to [to], in page
/// coordinates. Lines and arrows run from [from] to [to]; rectangles and
/// ellipses fill the box between them. [width] sizes the arrow's head.
List<StrokePoint> shapePoints(
  ShapeKind kind,
  Offset from,
  Offset to, {
  required double width,
}) {
  final corners = switch (kind) {
    ShapeKind.line => [from, to],
    ShapeKind.arrow => _arrow(from, to, width),
    ShapeKind.rectangle => [
      from,
      Offset(to.dx, from.dy),
      to,
      Offset(from.dx, to.dy),
      from,
    ],
    ShapeKind.ellipse => _ellipse(Rect.fromPoints(from, to)),
  };
  return [for (final point in corners) StrokePoint(x: point.dx, y: point.dy)];
}

/// A shaft and a two-line head, drawn as one line that goes back over the
/// tip.
List<Offset> _arrow(Offset from, Offset to, double width) {
  final shaft = to - from;
  if (shaft.distance == 0) return [from, to];
  final head = math.min(shaft.distance * 0.4, math.max(10.0, width * 5));
  Offset wing(double turn) =>
      to - Offset.fromDirection(shaft.direction + turn, head);
  return [from, to, wing(0.5), to, wing(-0.5)];
}

/// Points around the ellipse that fits [box], ending back at the start.
List<Offset> _ellipse(Rect box) {
  const segments = 64;
  return [
    for (var i = 0; i <= segments; i++)
      box.center +
          Offset(
            math.cos(i * 2 * math.pi / segments) * box.width / 2,
            math.sin(i * 2 * math.pi / segments) * box.height / 2,
          ),
  ];
}
