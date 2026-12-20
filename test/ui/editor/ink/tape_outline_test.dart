import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/ui/editor/ink/tape_outline.dart';

Rect _boundsOf(List<Offset> points) => points.skip(1).fold(
  Rect.fromPoints(points.first, points.first),
  (box, point) {
    return box.expandToInclude(Rect.fromPoints(point, point));
  },
);

void main() {
  const strip = [Offset(0, 50), Offset(100, 50)];

  test('square ends make a plain strip', () {
    final outline = tapeOutline(strip, 20, 0);

    expect(_boundsOf(outline), const Rect.fromLTRB(0, 40, 100, 60));
    expect(outline, containsAll(const [Offset(0, 40), Offset(100, 60)]));
  });

  test('round ends make a stadium, as long as the strip', () {
    final outline = tapeOutline(strip, 20, 1);
    final box = _boundsOf(outline);

    expect(box.left, closeTo(0, 1e-9));
    expect(box.right, closeTo(100, 1e-9));
    expect(box.top, closeTo(40, 1e-9));
    expect(box.bottom, closeTo(60, 1e-9));
    // The very ends are only at the middle; the corners are cut away.
    for (final point in outline) {
      expect(
        (point - const Offset(10, 50)).distance <= 10 + 1e-9 ||
            (point - const Offset(90, 50)).distance <= 10 + 1e-9 ||
            (point.dx >= 10 - 1e-9 && point.dx <= 90 + 1e-9),
        isTrue,
        reason: '$point',
      );
    }
  });

  test('rounded corners sit between the two', () {
    final outline = tapeOutline(strip, 20, 0.5);

    expect(outline, isNot(contains(const Offset(0, 40))));
    expect(
      outline.any((point) => (point - const Offset(0, 50)).distance < 1e-9),
      isFalse,
    );
    expect(
      outline.where((point) => point.dx.abs() < 1e-9),
      everyElement(
        predicate<Offset>((point) => (point.dy - 50).abs() <= 5 + 1e-9),
      ),
    );
  });

  test('a strip shorter than its rounding still makes a shape', () {
    expect(tapeOutline(const [Offset(0, 0), Offset(4, 0)], 20, 1), isNotEmpty);
    expect(tapeOutline(const [Offset(5, 5), Offset(5, 5)], 20, 1), isEmpty);
  });
}
