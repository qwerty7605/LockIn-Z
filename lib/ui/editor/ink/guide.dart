import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/rendering.dart' show Offset;

import '../../../domain/models/ruler_unit.dart';
import 'ink_pointer.dart';

/// What's drawn while a tool such as the ruler lies on the page.
enum LineKind {
  /// Goes wherever the hand does.
  free,

  /// Runs straight from where it starts to where the hand is.
  straight,

  /// Fills the box between those two, such as a circle.
  box,
}

/// A tool to draw along, such as the ruler, where it lies on a page.
abstract interface class ToolOnPage {
  /// What keeps ink [width] thick that starts at [start] to this tool, or off
  /// it; null if the tool doesn't mind it.
  Guide? guide(
    InkPointer start, {
    required double width,
    required LineKind kind,
  });
}

/// Keeps what's being drawn along a tool, or off it.
abstract class Guide {
  /// [pointer] where the tool lets it draw.
  InkPointer follow(InkPointer pointer);

  /// What a line passes on its way to where it was followed last, if it
  /// doesn't go straight there.
  List<InkPointer> get bends => const [];

  /// Whether a line has been on the tool.
  bool get touched;

  /// Whether a line on the tool is straight, and stays so when it's steadied.
  bool get isStraight => true;

  /// Whether ink from [from] straight to [to] would be on the tool.
  bool blocks(Offset from, Offset to);

  /// How much of the line runs along the tool; null while it doesn't.
  ToolMeasure? get drawn => null;

  /// How much a straight line from [from] to [to] is; null if it doesn't run
  /// along the tool.
  ToolMeasure? between(Offset from, Offset to) => null;

  /// The same where [tool] lies on the next page, for a line that goes on
  /// there; null if that's another tool.
  Guide? on(ToolOnPage tool);
}

/// How much is drawn along a tool.
@immutable
sealed class ToolMeasure {
  const ToolMeasure();

  bool get isNothing;

  /// To be read while it's drawn, with lengths in [unit].
  String words(RulerUnit unit);
}

class MeasuredLength extends ToolMeasure {
  const MeasuredLength(this.points);

  /// In page points.
  final double points;

  @override
  bool get isNothing => points == 0;

  @override
  String words(RulerUnit unit) => unit.lengthOf(points);
}

/// How far round a circle.
class MeasuredTurn extends ToolMeasure {
  const MeasuredTurn(this.degrees);

  final double degrees;

  @override
  bool get isNothing => degrees == 0;

  @override
  String words(RulerUnit unit) => '${degrees.round()}°';
}

/// Where a tool is on a page and how far it's turned. From the tool, places
/// are to the right of its middle and down, in logical pixels.
@immutable
class ToolPlace {
  const ToolPlace({required this.middle, required this.pixel, this.angle = 0});

  /// In page points.
  final Offset middle;

  /// How big a logical pixel is, in page points.
  final double pixel;

  /// In radians, clockwise.
  final double angle;

  /// Where [at], in page points, is from the tool.
  Offset fromTool(Offset at) {
    final way = (at - middle) / pixel;
    final (sin, cos) = (math.sin(angle), math.cos(angle));
    return Offset(way.dx * cos + way.dy * sin, way.dy * cos - way.dx * sin);
  }

  /// Where [at], from the tool, is on the page.
  Offset onPage(Offset at) {
    final (sin, cos) = (math.sin(angle), math.cos(angle));
    final way = Offset(at.dx * cos - at.dy * sin, at.dx * sin + at.dy * cos);
    return middle + way * pixel;
  }
}

/// How near an edge a line that starts at [start] starts along it, in logical
/// pixels: a finger is less exact than a pen.
double nearEdge(InkPointer start) =>
    start.kind == PointerDeviceKind.touch ? 32 : 20;

/// How well a line holds on to an edge, though the hand strays from it. All
/// in logical pixels.
class EdgeHold {
  EdgeHold();

  EdgeHold.from(EdgeHold other) : _far = other._far;

  /// How far the hand can stray before the line leaves: from just enough for
  /// a line that only touches the edge, to far for one that follows it.
  static const _least = 12.0;
  static const _most = 48.0;

  /// How much further that is for each pixel along the edge.
  static const _more = 0.3;

  double _far = 0;

  bool get isOn => _far > 0;

  /// The line comes to the edge, with the hand [away] from it.
  void start([double away = 0]) => _far = math.max(0, away) + _least;

  /// The line went [further] along the edge.
  void grow(double further) => _far = math.min(_most, _far + further * _more);

  /// How far from the edge the line is drawn for a hand that's [away] from
  /// it. It leaves without a jump: the ink catches up with the hand.
  double drawn(double away) {
    if (away <= _far) return 0;
    final drawn = 2 * (away - _far);
    if (drawn < away) return drawn;
    _far = 0;
    return away;
  }
}
