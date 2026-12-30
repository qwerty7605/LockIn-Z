import 'dart:math' as math;

import 'package:flutter/rendering.dart' show Rect;

import '../ink/ruler_edge.dart';
import 'drawing_tool_view_model.dart';

/// The ruler over the pages.
class RulerViewModel extends DrawingToolViewModel {
  /// Half of how thick it is.
  static const halfThickness = 36.0;

  /// How far its marks reach from its edges. There a finger that draws draws
  /// along the edge, rather than moving the ruler.
  static const marks = 12.0;

  /// It looks the same upside down.
  @override
  int get turnsIn => 180;

  /// In radians, clockwise, from -90° to 90°.
  @override
  double get angle => super.angle + (degrees < 90 ? 0 : math.pi);

  @override
  RulerOnPage on(Rect page, double pageWidth) {
    final place = placeOn(page, pageWidth);
    return RulerOnPage(
      center: place.middle,
      angle: place.angle,
      halfThickness: halfThickness * place.pixel,
    );
  }
}
