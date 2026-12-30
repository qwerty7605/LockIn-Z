import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/rendering.dart' show Offset;

import 'ink_pointer.dart';

/// Where the ruler lies on a page, in page points.
@immutable
class RulerOnPage {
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
}

/// The edge of the ruler that something is drawn beside. Ink never goes past
/// it, as if the ruler lay on the paper: what would is drawn along it.
class RulerEdge {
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
       _side = ruler.from(Offset(start.x, start.y)).dy < 0 ? -1 : 1 {
    final away = _away(Offset(start.x, start.y)) / start.pixel;
    final near = start.kind == PointerDeviceKind.touch ? _nearFinger : _near;
    if (holds && away <= near) _hold = math.max(0, away) + _stray;
  }

  RulerEdge._goingOn(RulerEdge before, this._ruler)
    : width = before.width,
      holds = before.holds,
      _side = before._side,
      _hold = before._hold,
      _touched = before._touched {
    // A page beside another can be shown at another size.
    final scale = _ruler.halfThickness / before._ruler.halfThickness;
    if (before._drawn case (final least, final most)) {
      _drawn = (least * scale, most * scale);
    }
  }

  /// The same edge where the ruler lies on the next page, for a line that
  /// goes on there.
  RulerEdge on(RulerOnPage ruler) => RulerEdge._goingOn(this, ruler);

  final RulerOnPage _ruler;
  final double width;
  final bool holds;

  /// 1 below a level ruler, or -1 above it.
  final double _side;

  /// How near the edge a line starts along it, in logical pixels: a finger
  /// is less exact than a pen.
  static const _near = 20.0;
  static const _nearFinger = 32.0;

  /// How far the hand can stray from the edge before the line leaves it, in
  /// logical pixels: from just enough for a line that only touches it, to
  /// far for one that follows it.
  static const _stray = 12.0;
  static const _mostStray = 48.0;

  /// How much further that is for each pixel along the edge.
  static const _strayMore = 0.3;

  /// How far the hand can stray now; 0 while the line isn't on the edge.
  double _hold = 0;

  /// How far along the ruler the line on the edge is.
  double? _along;

  /// Whether the line has been on the edge.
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

  /// How far ink with its middle at [at] is from touching the edge, in page
  /// points; less than 0 on the ruler and beyond.
  double _away(Offset at) =>
      _ruler.from(at).dy * _side - _ruler.halfThickness - width / 2;

  /// Whether ink at [at] would be on the ruler or beyond it.
  bool isPast(Offset at) => _away(at) < -precisionErrorTolerance;

  /// [pointer] as near to where it is as the ruler lets it draw.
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
    if (_hold == 0) {
      if (away > 0) return away;
      _hold = _stray;
    }
    final hold = _hold * pixel;
    if (away <= hold) {
      if (_along case final before?) {
        final further = (along - before).abs() / pixel;
        _hold = math.min(_mostStray, _hold + further * _strayMore);
      }
      _along = along;
      return 0;
    }
    _along = null;
    // It leaves without a jump: the ink catches up with the hand.
    final drawn = 2 * (away - hold);
    if (drawn < away) return drawn;
    _hold = 0;
    return away;
  }
}
