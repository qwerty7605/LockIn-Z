import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/database/stroke_points_converter.dart';
import 'package:lockin_z/domain/models/stroke.dart';

void main() {
  const converter = StrokePointsConverter();

  test('stores every field of every point', () {
    // Values that 32-bit floats hold exactly, so they compare equal.
    const points = [
      StrokePoint(x: 10.5, y: 20.25, pressure: 0.75, tilt: 0.5, time: 0),
      StrokePoint(x: 11, y: 22, orientation: -1.5, time: 16),
    ];

    final bytes = converter.toSql(points);
    final restored = converter.fromSql(bytes);

    expect(bytes.length, 1 + 2 * 24);
    expect(restored, hasLength(2));
    for (var i = 0; i < points.length; i++) {
      expect(restored[i].x, points[i].x);
      expect(restored[i].y, points[i].y);
      expect(restored[i].pressure, points[i].pressure);
      expect(restored[i].tilt, points[i].tilt);
      expect(restored[i].orientation, points[i].orientation);
      expect(restored[i].time, points[i].time);
    }
  });

  test('rejects data in an unknown format, and none at all', () {
    expect(() => converter.fromSql(Uint8List(0)), throwsFormatException);
    expect(
      () => converter.fromSql(Uint8List.fromList([99])),
      throwsFormatException,
    );
  });
}
