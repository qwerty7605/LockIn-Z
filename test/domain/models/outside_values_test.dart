import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/domain/models/notebook_page.dart';
import 'package:lockin_z/domain/models/outside_values.dart';
import 'package:lockin_z/domain/models/page_size.dart';
import 'package:lockin_z/domain/models/stroke.dart';

void main() {
  const forever = double.infinity;
  const nothing = double.nan;

  test('knows its own IDs, which are also file names', () {
    expect(isId('0197c0de-0000-7000-8000-00000000000a'), isTrue);
    for (final id in [
      '',
      '../../databases/lockin_z.sqlite',
      '0197c0de-0000-7000-8000-00000000000a/../x',
      '0197C0DE-0000-7000-8000-00000000000A',
      '0197c0de-0000-7000-8000-00000000000a\n',
    ]) {
      expect(isId(id), isFalse, reason: id);
    }
  });

  test('leaves the pages people use as they are', () {
    for (final size in PageSize.values) {
      expect(safePageSize(size.width, size.height), (
        width: size.width,
        height: size.height,
      ));
    }
    // The biggest a PDF can have.
    expect(safePageSize(14400, 200), (width: 14400.0, height: 200.0));
  });

  test('makes absurd pages ones that can be shown, in the same shape', () {
    expect(safePageSize(1e9, 5e8), (width: 14400.0, height: 7200.0));
    expect(safePageSize(1e300, 1e300), (width: 14400.0, height: 14400.0));
    expect(safePageSize(1e9, 1e-9), (width: 14400.0, height: 1.0));
    expect(safePageSize(0.001, 0.002), (width: 1.0, height: 1.0));
    for (final bad in [0.0, -5.0, forever, nothing]) {
      expect(safePageSize(bad, 100), (
        width: NotebookPage.a4Width,
        height: NotebookPage.a4Height,
      ));
      expect(safePageSize(100, bad), (
        width: NotebookPage.a4Width,
        height: NotebookPage.a4Height,
      ));
    }
  });

  test('keeps places and sizes within reach', () {
    expect(safePlace(12.5), 12.5);
    expect(safePlace(-forever), -farthestPlace);
    expect(safePlace(nothing), 0);
    expect(safeSize(12.5), 12.5);
    expect(safeSize(1e300), farthestPlace);
    expect(safeSize(1e-300), smallestSize);
    expect(safeSize(5000, thickestInk), thickestInk);
    expect(safeSize(nothing), smallestSize);
  });

  test('keeps times in years people use', () {
    final now = DateTime.utc(2026, 12, 23, 9);
    expect(safeTime(now), now);
    expect(safeTime(DateTime.utc(-271821, 4, 20)), DateTime.utc(1900));
    expect(safeTime(DateTime.utc(275760, 9, 13)), DateTime.utc(2200));
  });

  test('keeps only points that are somewhere', () {
    final good = [const StrokePoint(x: 1, y: 2, pressure: 1, tilt: 1.5)];
    expect(safePoints(good), same(good));

    final points = safePoints([
      const StrokePoint(x: nothing, y: 1),
      const StrokePoint(x: 1, y: nothing),
      const StrokePoint(x: forever, y: -3e38, pressure: 1e30, tilt: nothing),
      const StrokePoint(x: 5, y: 6, pressure: nothing, orientation: 1e9),
    ]);

    expect(
      [for (final point in points) (point.x, point.y, point.pressure)],
      [(farthestPlace, -farthestPlace, 1.0), (5.0, 6.0, 0.5)],
    );
    expect(points.first.tilt, 0);
    expect(points.last.orientation, closeTo(6.28, 0.01));
  });

  group('JSON from elsewhere', () {
    test('stays as it is when nothing is wrong', () {
      final json = jsonDecode(
        '{"a": [1, 2.5, "Mitosis 😀", null, true], "b": {"c": "d"}}',
      );
      expect(safeJson(json), json);
    });

    test('loses half an emoji, and numbers without end', () {
      final json = jsonDecode(r'{"a\ud83d": ["b\ude00", 1e999, -1e999]}');
      expect(safeJson(json), {
        'a\uFFFD': ['b\uFFFD', null, null],
      });
    });

    test('ends where lists go on inside lists', () {
      // Written out again as it was, this runs out of room.
      final deep = jsonDecode('${'[' * 200000}${']' * 200000}');
      final safe = safeJson({'deep': deep});
      expect(jsonEncode(safe), hasLength(lessThan(200)));

      Object? nested = jsonDecode('${'{"a":' * 200000}1${'}' * 200000}');
      nested = safeJson(nested);
      expect(jsonEncode(nested), hasLength(lessThan(500)));
    });
  });
}
