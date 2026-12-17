import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/domain/models/page_image.dart';
import 'package:lockin_z/domain/models/stroke.dart';
import 'package:lockin_z/ui/editor/ink/page_image_frame.dart';
import 'package:lockin_z/ui/editor/ink/selection_transform.dart';

import '../../../helpers/geometry.dart';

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
    final top = _bounds.topCenter;
    expect(SelectionTransform.rotate(_bounds, top, top).isIdentity, isTrue);
    expect(
      const SelectionTransform(
        origin: Offset.zero,
        rotation: 2 * math.pi,
      ).isIdentity,
      isTrue,
    );
  });

  group('turning', () {
    final center = _bounds.center;

    /// Where a handle above the middle ends up dragged [degrees] clockwise
    /// around it.
    Offset around(double degrees) =>
        center + Offset.fromDirection((degrees - 90) * math.pi / 180, 30);

    test('turns points about the middle as far as the handle goes', () {
      final transform = SelectionTransform.rotate(
        _bounds,
        around(0),
        around(60),
      );

      expect(transform.origin, center);
      expect(transform.rotation, closeTo(math.pi / 3, 1e-9));
    });

    test('turns strokes, keeping their width', () {
      final transform = SelectionTransform.rotate(
        _bounds,
        around(0),
        around(90),
      );

      final turned = transform.applyToStroke(_stroke);
      expect(turned.width, 2);
      expect(
        [for (final p in turned.points) Offset(p.x, p.y)],
        [offsetNear(const Offset(25, 5)), offsetNear(const Offset(15, 25))],
      );
      expect(turned.points.map((p) => (p.pressure, p.time)), [
        (0.3, 0),
        (0.7, 40),
      ]);
    });

    test('snaps to quarter turns when near one', () {
      expect(
        SelectionTransform.rotate(_bounds, around(0), around(87)).rotation,
        math.pi / 2,
      );
      expect(
        SelectionTransform.rotate(_bounds, around(0), around(178)).rotation,
        math.pi,
      );
      expect(
        SelectionTransform.rotate(_bounds, around(0), around(80)).rotation,
        closeTo(80 * math.pi / 180, 1e-9),
      );
    });

    test('snaps what is turned already to stand straight', () {
      final transform = SelectionTransform.rotate(
        _bounds,
        around(0),
        around(-28),
        turned: math.pi / 6,
      );

      expect(transform.rotation, closeTo(-math.pi / 6, 1e-9));
    });

    test('turns images about the selection, adding to their turn', () {
      final image = PageImage(
        id: 'image',
        pageId: 'page',
        fileId: 'file',
        x: 0,
        y: 0,
        width: 40,
        height: 20,
        rotation: math.pi / 2,
        addedAt: DateTime.utc(2026),
      );
      // A quarter turn about the image's top-left corner.
      final turned = const SelectionTransform(
        origin: Offset.zero,
        rotation: math.pi / 2,
      ).applyToImage(image);

      expect(turned.frame.center, offsetNear(const Offset(-10, 20)));
      expect(turned.frame.size, const Size(40, 20));
      expect(turned.rotation, math.pi);

      // Turned the rest of the way round, it's as it was.
      final round = const SelectionTransform(
        origin: Offset.zero,
        rotation: 3 * math.pi / 2,
      ).applyToImage(turned);
      expect(round.rotation, math.pi / 2);
      expect(round.frame, rectNear(image.frame));
    });

    test('resizes turned images, keeping their turn', () {
      final image = PageImage(
        id: 'image',
        pageId: 'page',
        fileId: 'file',
        x: 10,
        y: 10,
        width: 40,
        height: 20,
        rotation: 1,
        addedAt: DateTime.utc(2026),
      );
      final resized = SelectionTransform.resize(
        image.bounds,
        image.bounds.bottomRight - image.bounds.topLeft,
      ).applyToImage(image);

      expect(resized.rotation, 1);
      expect(resized.frame.size, const Size(80, 40));
      expect(
        resized.bounds,
        rectNear(
          Rect.fromLTWH(
            image.bounds.left,
            image.bounds.top,
            image.bounds.width * 2,
            image.bounds.height * 2,
          ),
        ),
      );
    });
  });
}
