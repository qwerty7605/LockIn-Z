import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart' show Offset;

import 'guide.dart';
import 'ink_pointer.dart';
import 'rail.dart';
import 'solid_guide.dart';

/// Where the protractor lies on a page: half a disc on its base line, with a
/// strip under that. Lines run along its base line and its arm, from the
/// middle of that line, and nothing is drawn through the rest of it.
@immutable
class ProtractorOnPage implements RailedTool, SolidTool {
  /// [radius] and the height of the [strip] are in logical pixels. The [arm]
  /// is at so many degrees, counting up from the right.
  ProtractorOnPage({
    required this.place,
    required this.radius,
    required this.strip,
    required int arm,
  }) : rails = [
         StraightRail(-arm * math.pi / 180),
         StraightRail(0, goesBothWays: true),
       ];

  @override
  final ToolPlace place;
  final double radius;
  final double strip;

  @override
  final List<Rail> rails;

  @override
  (Offset, Offset) edgeNear(Offset at) {
    final toBottom = at.dy - strip;
    if (at.dy <= 0) {
      final toArc = at.distance - radius;
      if (toArc < toBottom) return (Offset(at.dx, strip), const Offset(0, 1));
      final out = at == Offset.zero ? const Offset(0, -1) : at / at.distance;
      return (out * radius, out);
    }
    final side = at.dx < 0 ? -1.0 : 1.0;
    final toSide = at.dx.abs() - radius;
    if (toSide > 0 && toBottom > 0) {
      final corner = Offset(side * radius, strip);
      return (corner, (at - corner) / (at - corner).distance);
    }
    return toSide > toBottom
        ? (Offset(side * radius, at.dy), Offset(side, 0))
        : (Offset(at.dx, strip), const Offset(0, 1));
  }

  /// How far on it [at] is, a place from it; less than 0 beside it.
  double depthAt(Offset at) {
    final (edge, out) = edgeNear(at);
    final way = edge - at;
    return way.dx * out.dx + way.dy * out.dy;
  }

  @override
  Guide guide(
    InkPointer start, {
    required double width,
    required LineKind kind,
  }) {
    final at = place.fromTool(Offset(start.x, start.y));
    final depth = depthAt(at);
    if (kind != LineKind.box && depth > 0) {
      if (at.distance <= nearEdge(start)) return RailGuide(this);
      final (rail, away) = nearestRail(this, at);
      if (away <= depth) return RailGuide(this, rail: rail);
    }
    return SolidGuide(this, start, width: width, holds: kind != LineKind.box);
  }
}
