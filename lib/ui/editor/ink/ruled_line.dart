import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart' show Offset;

import 'ink_pointer.dart';

/// Where the ruler lies on a page, in page points.
@immutable
class RulerOnPage {
  const RulerOnPage({
    required this.center,
    required this.angle,
    required this.halfThickness,
    required this.reach,
  });

  final Offset center;

  /// In radians, clockwise.
  final double angle;
  final double halfThickness;

  /// How near an edge a line still starts along it.
  final double reach;

  /// The line that ink [width] thick, started at [at], runs along: beside
  /// the nearest edge. Null if that's too far away.
  RuledLine? lineAt(Offset at, {required double width}) {
    final along = Offset.fromDirection(angle);
    final out = Offset(-along.dy, along.dx);
    final from = at - center;
    final across = from.dx * out.dx + from.dy * out.dy;
    if (across.abs() > halfThickness + reach) return null;
    final side = across < 0 ? -1 : 1;
    return RuledLine(
      center + out * (side * (halfThickness + width / 2)),
      along,
    );
  }
}

/// A line along the ruler, that what's drawn stays on.
@immutable
class RuledLine {
  const RuledLine(this.from, this.along);

  final Offset from;

  /// Which way it goes, one point long.
  final Offset along;

  /// [pointer] as near to where it is as the line comes.
  InkPointer follow(InkPointer pointer) {
    final at = Offset(pointer.x, pointer.y) - from;
    final on = from + along * (at.dx * along.dx + at.dy * along.dy);
    return pointer.onAnotherPage(on.dx, on.dy, 1 / pointer.pixel);
  }
}
