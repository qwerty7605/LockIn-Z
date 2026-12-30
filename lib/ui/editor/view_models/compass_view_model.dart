import 'dart:math' as math;

import 'package:flutter/rendering.dart' show Rect;

import '../../../domain/models/ruler_unit.dart';
import '../ink/compass_on_page.dart';
import 'drawing_tool_view_model.dart';

/// The compass over the pages: where its needle is, and how far it's open.
class CompassViewModel extends DrawingToolViewModel {
  CompassViewModel(RulerUnit unit)
    : _unit = unit,
      _opening = unit == RulerUnit.inches ? 20 : 30;

  @override
  bool get canTurn => false;

  /// What its opening is measured in.
  RulerUnit get unit => _unit;
  RulerUnit _unit;

  /// How far it's open, in the smallest marks of a ruler in [unit].
  int get opening => _opening;
  int _opening;

  /// The least it opens, and the most: from an eighth of an inch to 8 inches,
  /// or from 3 millimeters to 20 centimeters.
  static int leastIn(RulerUnit unit) => unit == RulerUnit.inches ? 2 : 3;
  static int mostIn(RulerUnit unit) => unit == RulerUnit.inches ? 128 : 200;

  /// The radius of its circle, in page points.
  double get radius => _opening * _unit.part;

  /// How big a point of the page in view is, in logical pixels.
  double pointSize = 1;

  /// The way its handle is from its needle, in radians, clockwise from the
  /// right.
  double get direction => _direction;
  double _direction = -math.pi / 4;

  /// Opens it [marks] far, with its handle in [direction].
  void open(int marks, {double? direction}) {
    final opening = marks.clamp(leastIn(_unit), mostIn(_unit));
    if (opening == _opening && (direction ?? _direction) == _direction) return;
    _opening = opening;
    _direction = direction ?? _direction;
    notifyListeners();
  }

  /// Measures in [unit], as near to how far it's open now as that has a mark.
  void measureIn(RulerUnit unit) {
    if (unit == _unit) return;
    final points = radius;
    _unit = unit;
    _opening = (points / unit.part).round().clamp(leastIn(unit), mostIn(unit));
    notifyListeners();
  }

  @override
  CompassOnPage on(Rect page, double pageWidth) => CompassOnPage(
    place: placeOn(page, pageWidth),
    radius: radius * pointSize,
  );
}
