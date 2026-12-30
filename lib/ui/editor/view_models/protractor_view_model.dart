import 'dart:math' as math;

import 'package:flutter/rendering.dart' show Offset, Rect;

import '../ink/protractor_on_page.dart';
import 'drawing_tool_view_model.dart';

/// The protractor over the pages: half a disc on its base line, with a strip
/// under that for its buttons, and an arm to measure with. Its middle is where
/// the angles have their corner.
class ProtractorViewModel extends DrawingToolViewModel {
  /// How high the strip is.
  static const strip = 52.0;

  /// Beside the half disc, for the end of its arm.
  static const armEnd = 48.0;

  static const _smallest = 90.0;
  static const _biggest = 240.0;

  /// As big as there's room for in the view.
  double get radius => (math.min(view.width / 2, view.height - strip) - armEnd)
      .clamp(_smallest, _biggest);

  /// All of it is in the middle then, not only its corner.
  @override
  Offset get startsAt =>
      Offset(view.width / 2, (view.height + radius + armEnd - strip) / 2);

  /// At how many degrees its arm is, counting up from its right end, from 0 to
  /// 180.
  int get arm => _arm;
  int _arm = 90;

  void moveArm(int degrees) {
    final arm = degrees.clamp(0, 180);
    if (arm == _arm) return;
    _arm = arm;
    notifyListeners();
  }

  @override
  ProtractorOnPage on(Rect page, double pageWidth) => ProtractorOnPage(
    place: placeOn(page, pageWidth),
    radius: radius,
    strip: strip,
    arm: _arm,
  );
}
