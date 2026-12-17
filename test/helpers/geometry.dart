import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';

/// Matches an [Offset] within [tolerance] of [expected], for points that
/// went through sines and cosines.
Matcher offsetNear(Offset expected, {double tolerance = 1e-6}) =>
    predicate<Offset>(
      (actual) => (actual - expected).distance <= tolerance,
      'near $expected',
    );

/// Matches a [Rect] whose sides are each within [tolerance] of
/// [expected]'s.
Matcher rectNear(Rect expected, {double tolerance = 1e-6}) => predicate<Rect>(
  (actual) =>
      (actual.left - expected.left).abs() <= tolerance &&
      (actual.top - expected.top).abs() <= tolerance &&
      (actual.right - expected.right).abs() <= tolerance &&
      (actual.bottom - expected.bottom).abs() <= tolerance,
  'near $expected',
);
