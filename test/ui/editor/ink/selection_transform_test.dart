import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/domain/models/stroke.dart';
import 'package:lockin_z/ui/editor/ink/selection_transform.dart';

final _stroke = Stroke(
  id: 'stroke',
  pageId: 'page',
  tool: StrokeTool.pen,
  color: 0xFF000000,
  width: 2,
  points: const [
    StrokePoint(x: 10, y: 10, pressure: 0.3, time: 0),
    StrokePoint(x: 30, y: 20, pressure: 0.7, time: 40),
  ],
  startedAt: DateTime.utc(2026),
);

const _bounds = Rect.fromLTRB(10, 10, 30, 20);

void main() {
  test('moving shifts every point and keeps the rest', () {
    final moved = SelectionTransform.move(
      _bounds,
      const Offset(5, -3),
    ).applyToStroke(_stroke);

    expect(moved.id, _stroke.id);
    expect(moved.width, 2);
    expect(moved.points.map((p) => (p.x, p.y)), [(15, 7), (35, 17)]);
    expect(moved.points.map((p) => (p.pressure, p.time)), [
      (0.3, 0),
      (0.7, 40),
    ]);
  });

  test('resizing keeps the top-left corner and scales widths', () {
    final transform = SelectionTransform.resize(_bounds, const Offset(20, 10));

    expect(transform.scale, 2);
    final resized = transform.applyToStroke(_stroke);
    expect(resized.width, 4);
    expect(resized.points.map((p) => (p.x, p.y)), [(10, 10), (50, 30)]);
    expect(transform.applyToRect(_bounds), const Rect.fromLTRB(10, 10, 50, 30));
  });

  test('resizing follows the diagonal when dragged off it', () {
    final transform = SelectionTransform.resize(_bounds, const Offset(20, 0));

    // Dragging right by the width alone is 80% of the way to double size.
    expect(transform.scale, closeTo(1.8, 1e-9));
  });

  test("resizing can't shrink the selection to nothing", () {
    final transform = SelectionTransform.resize(
      _bounds,
      const Offset(-100, -100),
    );

    expect(transform.scale, closeTo(4 / 20, 1e-9));
  });

  test('a still transform changes nothing', () {
    expect(SelectionTransform.move(_bounds, Offset.zero).isIdentity, isTrue);
    expect(SelectionTransform.resize(_bounds, Offset.zero).isIdentity, isTrue);
  });
}
