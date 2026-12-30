import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart' show Offset;

import 'guide.dart';
import 'ink_pointer.dart';
import 'rail.dart';

/// Where the compass stands on a page, and the circle it draws. A line that
/// starts near the circle runs along it, and others go where they like.
@immutable
class CompassOnPage implements RailedTool {
  /// [radius] is in logical pixels.
  CompassOnPage({required this.place, required double radius})
    : rails = [RoundRail(radius)];

  @override
  final ToolPlace place;

  @override
  final List<Rail> rails;

  @override
  Guide? guide(
    InkPointer start, {
    required double width,
    required LineKind kind,
  }) {
    if (kind != LineKind.free) return null;
    final at = place.fromTool(Offset(start.x, start.y));
    return nearestRail(this, at).$2 <= nearEdge(start)
        ? RailGuide(this, rail: 0)
        : null;
  }
}
