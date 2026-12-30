import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart' show Offset;

import 'guide.dart';
import 'ink_pointer.dart';

/// A line that ink can run right along, from or round the middle of a tool.
/// Places are as they are from the tool.
@immutable
sealed class Rail {
  const Rail();

  /// How far along it the place nearest to [at] is, for a line that started
  /// at [start] along it and is at [now].
  double along(Offset at, {double? start, double? now});

  /// The place [along] it.
  Offset at(double along);

  /// What a line passes on its way [from] one place [to] another.
  Iterable<double> between(double from, double to) => const [];

  /// How much of it a line covers, where a logical pixel is [pixel] page
  /// points.
  ToolMeasure measured(double from, double to, double pixel);
}

/// Runs straight from the tool's middle.
class StraightRail extends Rail {
  StraightRail(double angle, {this.goesBothWays = false})
    : _way = Offset.fromDirection(angle);

  final Offset _way;

  /// Whether it runs on on the other side of the middle.
  final bool goesBothWays;

  /// As near to the middle, a line ends right at it, where angles have their
  /// corner.
  static const _corner = 8.0;

  @override
  double along(Offset at, {double? start, double? now}) {
    final along = at.dx * _way.dx + at.dy * _way.dy;
    if (along.abs() < _corner) return 0;
    return goesBothWays ? along : math.max(0, along);
  }

  @override
  Offset at(double along) => _way * along;

  @override
  ToolMeasure measured(double from, double to, double pixel) =>
      MeasuredLength((to - from) * pixel);
}

/// A circle round the tool's middle. Along it is counted in radians,
/// clockwise.
class RoundRail extends Rail {
  const RoundRail(this.radius);

  final double radius;

  static const _round = 2 * math.pi;

  /// A line that comes as near to where it started closes the circle.
  static const _closes = 3 * math.pi / 180;

  @override
  double along(Offset at, {double? start, double? now}) {
    if (at == Offset.zero) return now ?? 0;
    final direction = at.direction;
    if (start == null || now == null) return direction;
    final turn = direction - now;
    final along = now + turn - (turn / _round).round() * _round;
    final since = along - start;
    // Once round is all of it.
    return since.abs() > _round - _closes ? start + since.sign * _round : along;
  }

  @override
  Offset at(double along) => Offset.fromDirection(along, radius);

  /// Near enough together that straight lines between them are no more than a
  /// twentieth of a pixel off the circle.
  @override
  Iterable<double> between(double from, double to) {
    final step = 2 * math.acos(math.max(0, 1 - 0.05 / radius));
    final steps = ((to - from).abs() / step).ceil();
    return [for (var i = 1; i < steps; i++) from + (to - from) * i / steps];
  }

  @override
  ToolMeasure measured(double from, double to, double pixel) =>
      MeasuredTurn(math.min(360, (to - from) * 180 / math.pi));
}

/// A tool with rails.
abstract interface class RailedTool implements ToolOnPage {
  ToolPlace get place;

  /// The same ones in the same order, wherever it lies.
  List<Rail> get rails;
}

/// Keeps a line on a rail of [tool] until the hand lifts, wherever it goes.
class RailGuide extends Guide {
  /// On the rail with index [rail]. Without one, the line starts at the
  /// tool's middle, where the rails meet, and takes the one that runs the way
  /// the hand goes.
  RailGuide(this.tool, {this._rail});

  RailGuide._goingOn(RailGuide before, this.tool)
    : _rail = before._rail,
      _landed = before._landed,
      _start = before._start,
      _now = before._now,
      _least = before._least,
      _most = before._most;

  final RailedTool tool;

  int? _rail;

  /// How far along it the line started, is now, and has been.
  double? _start;
  double? _now;
  double _least = 0;
  double _most = 0;

  /// Where the hand landed near the middle.
  Offset? _landed;

  /// How far a hand goes before the line takes a rail, how much nearer than
  /// the others that has to be, and how far it goes at most until then. All in
  /// logical pixels.
  static const _leastWay = 12.0;
  static const _nearer = 6.0;
  static const _farthest = 72.0;

  /// The same pointer can be asked for more than once.
  InkPointer? _asked;
  InkPointer? _answer;

  @override
  List<InkPointer> bends = const [];

  @override
  bool get touched => true;

  @override
  bool get isStraight => tool.rails.every((rail) => rail is StraightRail);

  @override
  bool blocks(Offset from, Offset to) => false;

  @override
  InkPointer follow(InkPointer pointer) {
    if (identical(pointer, _asked)) return _answer!;
    _asked = pointer;
    bends = const [];
    InkPointer at(Offset place) {
      final to = tool.place.onPage(place);
      return pointer.onAnotherPage(to.dx, to.dy, 1 / pointer.pixel);
    }

    final hand = tool.place.fromTool(Offset(pointer.x, pointer.y));
    if (_rail == null) {
      _start = _now = 0;
      _rail = _railFor(hand);
      if (_rail == null) return _answer = at(Offset.zero);
    }
    final rail = tool.rails[_rail!];
    final now = rail.along(hand, start: _start, now: _now);
    if (_now case final before?) {
      bends = [
        for (final along in rail.between(before, now)) at(rail.at(along)),
      ];
      _least = math.min(_least, now);
      _most = math.max(_most, now);
    } else {
      _start = _least = _most = now;
    }
    _now = now;
    return _answer = at(rail.at(now));
  }

  /// The rail that runs the way the [hand] goes; null until that's clear.
  int? _railFor(Offset hand) {
    // The hand may go on beside the rail or find it on its way, so this is
    // between the way from where it landed and the way from the middle.
    final way = hand - (_landed ??= hand) / 2;
    if (way.distance < _leastWay) return null;
    final (rail, away) = nearestRail(tool, way);
    final on = _placeOn(tool.rails[rail], way);
    final isClear = tool.rails.every((other) {
      final to = _placeOn(other, way);
      return (to - way).distance >= away + _nearer ||
          // The same one, or another right on it.
          (to - on).distance < 1e-6;
    });
    return isClear || way.distance >= _farthest ? rail : null;
  }

  @override
  ToolMeasure? get drawn => switch (_rail) {
    final rail? => tool.rails[rail].measured(_least, _most, tool.place.pixel),
    null => null,
  };

  @override
  ToolMeasure? between(Offset from, Offset to) =>
      MeasuredLength((to - from).distance);

  @override
  RailGuide? on(ToolOnPage tool) => tool.runtimeType == this.tool.runtimeType
      ? RailGuide._goingOn(this, tool as RailedTool)
      : null;
}

/// The index of the rail of [tool] nearest to [at], a place from the tool, and
/// how far away that is.
(int, double) nearestRail(RailedTool tool, Offset at) {
  var (nearest, away) = (0, double.infinity);
  for (final (i, rail) in tool.rails.indexed) {
    final distance = (_placeOn(rail, at) - at).distance;
    if (distance < away) (nearest, away) = (i, distance);
  }
  return (nearest, away);
}

/// The place on [rail] nearest to [at].
Offset _placeOn(Rail rail, Offset at) => rail.at(rail.along(at));
