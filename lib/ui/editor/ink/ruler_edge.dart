import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart' show Offset;

import 'guide.dart';
import 'ink_pointer.dart';

/// Where the ruler lies on a page, in page points.
@immutable
class RulerOnPage implements ToolOnPage {
  const RulerOnPage({
    required this.center,
    required this.angle,
    required this.halfThickness,
  });

  final Offset center;

  /// In radians, clockwise.
  final double angle;
  final double halfThickness;

  /// How far [at] is from its middle, along it and across it: to the right
  /// and down while it's level.
  Offset from(Offset at) {
    final along = Offset.fromDirection(angle);
    final way = at - center;
    return Offset(
      way.dx * along.dx + way.dy * along.dy,
      way.dy * along.dx - way.dx * along.dy,
    );
  }

  /// One point long, across it.
  Offset get across => Offset.fromDirection(angle + math.pi / 2);

  @override
  RulerEdge guide(
    InkPointer start, {
    required double width,
    required LineKind kind,
  }) => RulerEdge(start, this, width: width, holds: kind != LineKind.box);
}

/// The edge of the ruler that something is drawn beside. Ink never goes past
/// it, as if the ruler lay on the paper: what would is drawn along it.
class RulerEdge extends Guide {
  /// The edge on the side of [ruler] where [start] is, or the nearest if
  /// that's on the ruler, for ink [width] thick. With [holds], a line that
  /// starts near it or comes to it stays on it, though the hand strays a
  /// little, so that it's straight.
  RulerEdge(
    InkPointer start,
    RulerOnPage ruler, {
    required this.width,
    required this.holds,
  }) : _ruler = ruler,
       _side = ruler.from(Offset(start.x, start.y)).dy < 0 ? -1 : 1,
       _hold = EdgeHold() {
    final away = _away(Offset(start.x, start.y)) / start.pixel;
    if (holds && away <= nearEdge(start)) _hold.start(away);
  }

  RulerEdge._goingOn(RulerEdge before, this._ruler)
    : width = before.width,
      holds = before.holds,
      _side = before._side,
      _hold = EdgeHold.from(before._hold),
      _touched = before._touched {
    // A page beside another can be shown at another size.
    final scale = _ruler.halfThickness / before._ruler.halfThickness;
    if (before._drawn case (final least, final most)) {
      _drawn = (least * scale, most * scale);
    }
  }

  @override
  RulerEdge? on(ToolOnPage tool) =>
      tool is RulerOnPage ? RulerEdge._goingOn(this, tool) : null;

  final RulerOnPage _ruler;
  final double width;
  final bool holds;

  /// 1 below a level ruler, or -1 above it.
  final double _side;

  final EdgeHold _hold;

  /// How far along the ruler the line on the edge is.
  double? _along;

  @override
  bool get touched => _touched;
  bool _touched = false;

  /// Between which places along the ruler the line on the edge runs.
  (double, double)? _drawn;

  /// How long the line on the edge is, in page points; null while it isn't
  /// on it.
  double? get length => switch (_drawn) {
    (final least, final most) => most - least,
    null => null,
  };

  /// How long the straight line from [from] to [to] is; null if it isn't one
  /// along the edge.
  double? lengthBetween(Offset from, Offset to) =>
      _isBeside(from) && _isBeside(to) ? (to - from).distance : null;

  bool _isBeside(Offset at) => _away(at).abs() < 0.01;

  @override
  ToolMeasure? get drawn => switch (length) {
    final length? => MeasuredLength(length),
    null => null,
  };

  @override
  ToolMeasure? between(Offset from, Offset to) =>
      switch (lengthBetween(from, to)) {
        final length? => MeasuredLength(length),
        null => null,
      };

  /// How far ink with its middle at [at] is from touching the edge, in page
  /// points; less than 0 on the ruler and beyond.
  double _away(Offset at) =>
      _ruler.from(at).dy * _side - _ruler.halfThickness - width / 2;

  /// Whether ink at [at] would be on the ruler or beyond it.
  bool isPast(Offset at) => _away(at) < -precisionErrorTolerance;

  @override
  bool blocks(Offset from, Offset to) => isPast(from) || isPast(to);

  /// [pointer] as near to where it is as the ruler lets it draw.
  @override
  InkPointer follow(InkPointer pointer) {
    final at = Offset(pointer.x, pointer.y);
    final away = _away(at);
    final drawn = holds
        ? _held(away, _ruler.from(at).dx, pointer.pixel)
        : math.max(0.0, away);
    if (drawn == 0) {
      _touched = true;
      final along = _ruler.from(at).dx;
      final (least, most) = _drawn ?? (along, along);
      _drawn = (math.min(least, along), math.max(most, along));
    } else {
      _drawn = null;
    }
    if (drawn == away) return pointer;
    final to = at + _ruler.across * (_side * (drawn - away));
    return pointer.onAnotherPage(to.dx, to.dy, 1 / pointer.pixel);
  }

  /// How far from the edge a line that holds on to it is drawn, for a hand
  /// that's [away] from it and [along] the ruler. A logical pixel is
  /// [pixel] big.
  double _held(double away, double along, double pixel) {
    if (!_hold.isOn) {
      if (away > 0) return away;
      _hold.start();
    }
    final drawn = _hold.drawn(away / pixel) * pixel;
    if (drawn > 0) {
      _along = null;
      return _hold.isOn ? drawn : away;
    }
    if (_along case final before?) _hold.grow((along - before).abs() / pixel);
    _along = along;
    return 0;
  }
}
