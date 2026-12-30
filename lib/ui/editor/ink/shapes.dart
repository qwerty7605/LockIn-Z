import 'dart:math' as math;
import 'dart:ui';

import '../../../domain/models/shape_kind.dart';
import '../../../domain/models/stroke.dart';

/// The points of a [kind] shape dragged from [from] to [to], in page
/// coordinates. Lines, arrows and the like run from [from] to [to]; other
/// shapes fill the box between them, which becomes a square when it nearly
/// is one. [width], the ink's, sizes arrows' heads.
///
/// A shape is a single line, so it's selected, moved and erased as one. Where
/// a shape has branches, like an arrow's head, the line goes back over
/// itself, which doesn't show.
List<StrokePoint> shapePoints(
  ShapeKind kind,
  Offset from,
  Offset to, {
  required double width,
}) {
  final points = _along(kind, from, to, width) ?? _inBox(kind, from, to, width);
  return [for (final point in points) StrokePoint(x: point.dx, y: point.dy)];
}

/// Whether [kind] runs from one point to another, such as an arrow, rather
/// than filling the box between them.
bool runsAlong(ShapeKind kind) =>
    _along(kind, Offset.zero, const Offset(100, 0), 1) != null;

/// A box whose sides differ by less than this share is meant to be a square.
const _nearlySquare = 0.08;

/// The points of the shapes that run from [from] to [to], or null for the
/// others.
List<Offset>? _along(ShapeKind kind, Offset from, Offset to, double width) {
  final run = to - from;
  final length = run.distance;
  final head = _headSize(length, width);

  /// Turns [points], drawn rightwards from zero, to run from [from] to [to].
  List<Offset> turned(Iterable<Offset> points) {
    final along = length == 0 ? Offset.zero : run / length;
    final across = Offset(-along.dy, along.dx);
    return [
      for (final point in points) from + along * point.dx + across * point.dy,
    ];
  }

  /// As many whole [size]s as fit, at least [least].
  int fitting(double size, {int least = 1}) =>
      math.max(least, (length / size).round());
  final ripple = math.max(14.0, width * 6);

  return switch (kind) {
    ShapeKind.line => [from, to],
    ShapeKind.arrow => [from, ..._head(to, run.direction, head)],
    ShapeKind.doubleArrow => [
      ..._head(from, run.direction + math.pi, head).reversed,
      ..._head(to, run.direction, head),
    ],
    ShapeKind.curvedArrow => () {
      final control = (from + to) / 2 + Offset(run.dy, -run.dx) * 0.45;
      return [
        for (var i = 0; i < _curveSteps; i++)
          _quadratic(from, control, to, i / _curveSteps),
        ..._head(to, (to - control).direction, head),
      ];
    }(),
    ShapeKind.elbowArrow => () {
      final corner = Offset(to.dx, from.dy);
      final last = corner == to ? run : to - corner;
      return [
        from,
        corner,
        ..._head(to, last.direction, _headSize(last.distance, width)),
      ];
    }(),
    ShapeKind.wave => () {
      final waves = fitting(ripple * 1.5);
      final steps = waves * 16;
      return turned([
        for (var i = 0; i <= steps; i++)
          Offset(
            length * i / steps,
            -math.sin(i / 16 * 2 * math.pi) * length / waves / 5,
          ),
      ]);
    }(),
    ShapeKind.zigzag => () {
      final peaks = fitting(ripple / 1.5, least: 2);
      return turned([
        const Offset(0, 0),
        for (var i = 0; i < peaks; i++)
          Offset(
            length * (i + 0.5) / peaks,
            (i.isEven ? -1 : 1) * length / peaks / 2,
          ),
        Offset(length, 0),
      ]);
    }(),
    ShapeKind.resistor => turned([
      const Offset(0, 0),
      Offset(length * 0.25, 0),
      for (var i = 0; i < 6; i++)
        Offset(
          length * (0.25 + (i + 0.5) / 12),
          (i.isEven ? -1 : 1) * length * 0.08,
        ),
      Offset(length * 0.75, 0),
      Offset(length, 0),
    ]),
    ShapeKind.spring => () {
      final coils = fitting(ripple, least: 3);
      final lead = length * 0.12;
      final pitch = (length - 2 * lead) / coils;
      final steps = coils * 24;
      return turned([
        const Offset(0, 0),
        for (var i = 0; i <= steps; i++)
          Offset(
            lead +
                (length - 2 * lead) * i / steps -
                math.sin(i / 24 * 2 * math.pi) * pitch * 0.45,
            (math.cos(i / 24 * 2 * math.pi) - 1) * pitch * 0.7,
          ),
        Offset(length, 0),
      ]);
    }(),
    ShapeKind.numberLine => () {
      final ticks = (length / 30).round().clamp(4, 10);
      final reach = math.min(head * 0.7, length / ticks);
      return [
        ..._head(from, run.direction + math.pi, head).reversed,
        ...turned([
          for (var i = 1; i < ticks; i++)
            for (final across in [0.0, -reach, reach, 0.0])
              Offset(length * i / ticks, across),
        ]),
        ..._head(to, run.direction, head),
      ];
    }(),
    _ => null,
  };
}

double _headSize(double length, double width) =>
    math.min(length * 0.4, math.max(10.0, width * 5));

/// An arrow's head, as two lines from [tip], which points in [direction].
List<Offset> _head(Offset tip, double direction, double size) {
  Offset wing(double turn) =>
      tip - Offset.fromDirection(direction + turn, size);
  return [tip, wing(0.5), tip, wing(-0.5)];
}

/// Shapes that face the way they're dragged. The rest stay upright.
const _facing = {
  ShapeKind.rectangle,
  ShapeKind.rightTriangle,
  ShapeKind.parallelogram,
  ShapeKind.quarterCircle,
  ShapeKind.bracket,
  ShapeKind.brace,
  ShapeKind.crescent,
  ShapeKind.blockArrow,
  ShapeKind.chevron,
  ShapeKind.parabola,
};

/// The points of the shapes that fill the box between [from] and [to].
List<Offset> _inBox(ShapeKind kind, Offset from, Offset to, double width) {
  var w = (to.dx - from.dx).abs();
  var h = (to.dy - from.dy).abs();
  final longest = math.max(w, h);
  if ((w - h).abs() < longest * _nearlySquare) w = h = longest;
  final left = to.dx < from.dx;
  final up = to.dy < from.dy;
  final faces = _facing.contains(kind);
  return [
    for (final point in _joined(_parts(kind, w, h, width)))
      Offset(
        left ? from.dx - (faces ? point.dx : w - point.dx) : from.dx + point.dx,
        up ? from.dy - (faces ? point.dy : h - point.dy) : from.dy + point.dy,
      ),
  ];
}

/// The lines that make up [kind], in a box [w] wide and [h] high. Each one
/// after the first starts at a point of those before it.
List<List<Offset>> _parts(ShapeKind kind, double w, double h, double width) {
  /// Points given as shares of the box: x, y, x, y and so on.
  List<Offset> at(List<double> shares) => [
    for (var i = 0; i < shares.length; i += 2)
      Offset(shares[i] * w, shares[i + 1] * h),
  ];

  /// Those, back to the first.
  List<Offset> closed(List<double> shares) {
    final points = at(shares);
    return [...points, points.first];
  }

  /// Part of an ellipse, as shares of the box and angles in quarter turns
  /// clockwise from the right.
  List<Offset> arc(
    double x,
    double y,
    double radiusX,
    double radiusY,
    double start,
    double end,
  ) => _arc(Offset(x * w, y * h), Size(radiusX * w, radiusY * h), start, end);

  /// Points in any scale, stretched to fill the box.
  List<Offset> filling(List<Offset> points) => _filling(points, w, h);

  final head = _headSize(math.min(w, h), width);
  return switch (kind) {
    ShapeKind.rectangle => [
      closed([0, 0, 1, 0, 1, 1, 0, 1]),
    ],
    ShapeKind.roundedRectangle => [_rounded(w, h, math.min(w, h) * 0.2)],
    ShapeKind.pill => [_rounded(w, h, math.min(w, h) / 2)],
    ShapeKind.ellipse => [arc(0.5, 0.5, 0.5, 0.5, 0, 4)],
    ShapeKind.triangle => [
      closed([0.5, 0, 1, 1, 0, 1]),
    ],
    ShapeKind.rightTriangle => [
      closed([0, 0, 1, 1, 0, 1]),
    ],
    ShapeKind.diamond => [
      closed([0.5, 0, 1, 0.5, 0.5, 1, 0, 0.5]),
    ],
    ShapeKind.parallelogram => [
      closed([0.25, 0, 1, 0, 0.75, 1, 0, 1]),
    ],
    ShapeKind.trapezoid => [
      closed([0.22, 0, 0.78, 0, 1, 1, 0, 1]),
    ],
    ShapeKind.pentagon => [filling(_star(5))],
    ShapeKind.hexagon => [
      closed([0.25, 0, 0.75, 0, 1, 0.5, 0.75, 1, 0.25, 1, 0, 0.5]),
    ],
    ShapeKind.octagon => [
      closed([
        ...[0.293, 0, 0.707, 0, 1, 0.293, 1, 0.707],
        ...[0.707, 1, 0.293, 1, 0, 0.707, 0, 0.293],
      ]),
    ],
    ShapeKind.semicircle => [
      [
        ...arc(0.5, 1, 0.5, 1, 2, 4),
        ...at([0, 1]),
      ],
    ],
    ShapeKind.quarterCircle => [
      [
        ...at([0, 1]),
        ...arc(0, 1, 1, 1, 3, 4),
        ...at([0, 1]),
      ],
    ],
    ShapeKind.cube => () {
      final depth = math.min(w, h) * 0.28;
      final front = Rect.fromLTRB(0, depth, w - depth, h);
      return [
        [
          front.topLeft,
          front.topRight,
          front.bottomRight,
          front.bottomLeft,
          front.topLeft,
        ],
        [
          front.topLeft,
          Offset(depth, 0),
          Offset(w, 0),
          Offset(w, h - depth),
          front.bottomRight,
        ],
        [front.topRight, Offset(w, 0)],
      ];
    }(),
    ShapeKind.cylinder => [
      arc(0.5, 0.13, 0.5, 0.13, 2, 6),
      [
        ...at([0, 0.13]),
        ...arc(0.5, 0.87, 0.5, 0.13, 2, 0),
        ...at([1, 0.13]),
      ],
    ],
    ShapeKind.cone => [
      arc(0.5, 0.87, 0.5, 0.13, 2, 6),
      at([0, 0.87, 0.5, 0, 1, 0.87]),
    ],
    ShapeKind.pyramid => [
      closed([0.5, 0, 1, 0.72, 0.6, 1, 0, 0.82]),
      at([0.5, 0, 0.6, 1]),
    ],
    ShapeKind.prism => [
      closed([0.33, 0.25, 0.66, 1, 0, 1]),
      at([0.33, 0.25, 0.67, 0, 1, 0.75, 0.66, 1]),
    ],
    ShapeKind.sphere => [
      arc(0.5, 0.5, 0.5, 0.5, 2, 6),
      arc(0.5, 0.5, 0.5, 0.16, 2, 0),
    ],
    ShapeKind.axes => [
      [
        ..._head(Offset.zero, -math.pi / 2, head).reversed,
        Offset(0, h),
        ..._head(Offset(w, h), 0, head),
      ],
    ],
    ShapeKind.crossAxes => [
      for (final (tip, direction) in [
        (Offset(w, h / 2), 0.0),
        (Offset(w / 2, 0), -math.pi / 2),
        (Offset(0, h / 2), math.pi),
        (Offset(w / 2, h), math.pi / 2),
      ])
        [Offset(w / 2, h / 2), ..._head(tip, direction, head)],
    ],
    ShapeKind.spaceAxes => () {
      final origin = Offset(w * 0.36, h * 0.64);
      final near = Offset(0, h);
      return [
        for (final (tip, direction) in [
          (Offset(w, origin.dy), 0.0),
          (Offset(origin.dx, 0), -math.pi / 2),
          (near, (near - origin).direction),
        ])
          [origin, ..._head(tip, direction, head)],
      ];
    }(),
    ShapeKind.parabola => [
      [
        for (var i = -_curveSteps; i <= _curveSteps; i++)
          Offset(
            (i / _curveSteps + 1) / 2 * w,
            (1 - math.pow(i / _curveSteps, 2)) * h,
          ),
      ],
    ],
    ShapeKind.sineCurve => [
      [
        for (var i = 0; i <= 64; i++)
          Offset(i / 64 * w, (1 - math.sin(i / 64 * 2 * math.pi)) / 2 * h),
      ],
    ],
    ShapeKind.bellCurve => [
      filling([
        for (var i = -32; i <= 32; i++)
          Offset(i / 32, -math.exp(-math.pow(i / 32 * 3, 2) / 2)),
      ]),
    ],
    ShapeKind.bracket => [
      at([1, 0, 0, 0, 0, 1, 1, 1]),
    ],
    ShapeKind.brace => () {
      final bend = math.min(w / 2, h / 4);
      List<Offset> corner(double x, double y, double start, double end) =>
          _arc(Offset(x, y), Size(w / 2, bend), start, end);
      return [
        [
          ...corner(w, bend, 3, 2),
          ...corner(0, h / 2 - bend, 0, 1),
          ...corner(0, h / 2 + bend, 3, 4),
          ...corner(w, h - bend, 2, 1),
        ],
      ];
    }(),
    ShapeKind.table => [
      closed([
        ...[0, 0, 1 / 3, 0, 2 / 3, 0, 1, 0],
        ...[1, 1, 0, 1, 0, 2 / 3, 0, 1 / 3],
      ]),
      for (final share in [1 / 3, 2 / 3]) ...[
        at([share, 0, share, 1]),
        at([0, share, 1, share]),
      ],
    ],
    ShapeKind.venn => () {
      const radius = 1 / 3.2;
      // The circles cross above the middle.
      final turn = math.acos((0.5 - radius) / radius) / (math.pi / 2);
      return [
        arc(radius, 0.5, radius, 0.5, -turn, 4 - turn),
        arc(1 - radius, 0.5, radius, 0.5, 2 + turn, 6 + turn),
      ];
    }(),
    ShapeKind.star => [filling(_star(5, inner: 0.382))],
    ShapeKind.fourPointStar => [filling(_star(4, inner: 0.38))],
    ShapeKind.sixPointStar => [filling(_star(6, inner: 0.577))],
    ShapeKind.burst => [filling(_star(12, inner: 0.72))],
    ShapeKind.heart => [
      filling([
        for (var i = 0; i <= 64; i++)
          if (i / 64 * 2 * math.pi case final t)
            Offset(
              16 * math.pow(math.sin(t), 3).toDouble(),
              -13 * math.cos(t) +
                  5 * math.cos(2 * t) +
                  2 * math.cos(3 * t) +
                  math.cos(4 * t),
            ),
      ]),
    ],
    ShapeKind.crescent => [
      filling([
        ..._arc(Offset.zero, const Size(1, 1), 0.6, 3.4),
        // Back along a circle that's nearer the opening.
        ...() {
          final tip = Offset.fromDirection(0.6 * math.pi / 2);
          const center = Offset(0.62, 0);
          final reach = tip - center;
          final angle = reach.direction / (math.pi / 2);
          return _arc(
            center,
            Size(reach.distance, reach.distance),
            4 - angle,
            angle,
          ).skip(1);
        }(),
      ]),
    ],
    ShapeKind.cloud => [filling(_cloud())],
    ShapeKind.speechBubble => () {
      final body = h * 0.78;
      final around = _rounded(w, body, math.min(w, body) * 0.2);
      // The bottom edge, drawn leftwards, is after the second corner.
      final bottom = around.indexWhere((point) => point.dy == body) + 1;
      return [
        [
          ...around.take(bottom),
          Offset(w * 0.42, body),
          Offset(w * 0.18, h),
          Offset(w * 0.26, body),
          ...around.skip(bottom),
        ],
      ];
    }(),
    ShapeKind.lightning => [
      closed([0.6, 0, 0, 0.56, 0.43, 0.56, 0.26, 1, 1, 0.38, 0.55, 0.38]),
    ],
    ShapeKind.drop => [
      filling([
        const Offset(0, -2.2),
        ..._arc(Offset.zero, const Size(1, 1), -0.3, 2.3),
        const Offset(0, -2.2),
      ]),
    ],
    ShapeKind.plus => [
      closed([
        ...[0.33, 0, 0.67, 0, 0.67, 0.33, 1, 0.33, 1, 0.67, 0.67, 0.67],
        ...[0.67, 1, 0.33, 1, 0.33, 0.67, 0, 0.67, 0, 0.33, 0.33, 0.33],
      ]),
    ],
    ShapeKind.checkMark => [
      at([0, 0.55, 0.36, 1, 1, 0]),
    ],
    ShapeKind.blockArrow => () {
      final tip = w - math.min(w * 0.6, h * 0.6);
      return [
        [
          Offset(0, h * 0.28),
          Offset(tip, h * 0.28),
          Offset(tip, 0),
          Offset(w, h / 2),
          Offset(tip, h),
          Offset(tip, h * 0.72),
          Offset(0, h * 0.72),
          Offset(0, h * 0.28),
        ],
      ];
    }(),
    ShapeKind.doubleBlockArrow => () {
      final tip = math.min(w * 0.35, h * 0.6);
      return [
        [
          Offset(0, h / 2),
          Offset(tip, 0),
          Offset(tip, h * 0.28),
          Offset(w - tip, h * 0.28),
          Offset(w - tip, 0),
          Offset(w, h / 2),
          Offset(w - tip, h),
          Offset(w - tip, h * 0.72),
          Offset(tip, h * 0.72),
          Offset(tip, h),
          Offset(0, h / 2),
        ],
      ];
    }(),
    ShapeKind.chevron => [
      closed([0, 0, 0.65, 0, 1, 0.5, 0.65, 1, 0, 1, 0.35, 0.5]),
    ],
    ShapeKind.gear => [
      filling([
        for (var tooth = 0; tooth < 8; tooth++)
          for (final (turn, reach) in [
            (-0.30, 0.76),
            (-0.19, 1.0),
            (0.19, 1.0),
            (0.30, 0.76),
          ])
            Offset.fromDirection((tooth + turn) / 8 * 2 * math.pi, reach),
        Offset.fromDirection(-0.30 / 8 * 2 * math.pi, 0.76),
      ]),
    ],
    ShapeKind.infinity => [
      filling([
        for (var i = 0; i <= 72; i++)
          if (i / 72 * 2 * math.pi case final t)
            Offset(math.cos(t), math.sin(t) * math.cos(t)) /
                (1 + math.pow(math.sin(t), 2).toDouble()),
      ]),
    ],
    ShapeKind.spiral => [
      filling([
        for (var i = 0; i <= 108; i++)
          Offset.fromDirection(i / 36 * 2 * math.pi, i / 108),
      ]),
    ],
    ShapeKind.document => [
      [
        ...at([0, 0.88, 0, 0, 1, 0]),
        for (var i = 32; i >= 0; i--)
          Offset(
            i / 32 * w,
            (0.88 - math.sin(i / 32 * 2 * math.pi) * 0.12) * h,
          ),
      ],
    ],
    ShapeKind.note => () {
      final fold = math.min(w, h) * 0.25;
      return [
        [
          Offset(w - fold, 0),
          Offset(w, fold),
          Offset(w, h),
          Offset(0, h),
          Offset.zero,
          Offset(w - fold, 0),
        ],
        [Offset(w - fold, 0), Offset(w - fold, fold), Offset(w, fold)],
      ];
    }(),
    ShapeKind.flask => [
      closed([
        ...[0.34, 0, 0.66, 0, 0.62, 0.05, 0.62, 0.36, 1, 0.92, 0.94, 1],
        ...[0.06, 1, 0, 0.92, 0.17, 0.67, 0.38, 0.36, 0.38, 0.05],
      ]),
      // What's in it.
      at([0.17, 0.67, 0.83, 0.67]),
    ],
    ShapeKind.testTube => () {
      final lip = w * 0.1;
      final round = math.min((w - 2 * lip) / 2, h / 2);
      return [
        [
          Offset.zero,
          Offset(w, 0),
          Offset(w - lip, 0),
          Offset(w - lip, h * 0.45),
          ..._arc(Offset(w / 2, h - round), Size(w / 2 - lip, round), 0, 2),
          Offset(lip, h * 0.45),
          Offset(lip, 0),
        ],
        [Offset(lip, h * 0.45), Offset(w - lip, h * 0.45)],
      ];
    }(),
    ShapeKind.atom => () {
      final orbits = _orbits();
      // Filled together, to keep them crossing where they should.
      final all = filling([for (final orbit in orbits) ...orbit]);
      final each = orbits.first.length;
      return [
        for (var i = 0; i < orbits.length; i++)
          all.sublist(i * each, (i + 1) * each),
      ];
    }(),
    ShapeKind.lens => [
      filling([
        ..._arc(const Offset(0.75, 0), const Size(1, 1), 1.54, 2.46),
        ..._arc(const Offset(-0.75, 0), const Size(1, 1), -0.46, 0.46),
      ]),
    ],
    // These run along the drag instead.
    ShapeKind.line ||
    ShapeKind.arrow ||
    ShapeKind.doubleArrow ||
    ShapeKind.curvedArrow ||
    ShapeKind.elbowArrow ||
    ShapeKind.wave ||
    ShapeKind.zigzag ||
    ShapeKind.numberLine ||
    ShapeKind.resistor ||
    ShapeKind.spring => throw ArgumentError.value(kind),
  };
}

/// Joins [parts] into one line: at the point where a part starts, the line
/// takes the part and comes back.
List<Offset> _joined(List<List<Offset>> parts) {
  var line = parts.first;
  for (final part in parts.skip(1)) {
    var nearest = 0;
    for (final (index, point) in line.indexed) {
      if ((point - part.first).distanceSquared <
          (line[nearest] - part.first).distanceSquared) {
        nearest = index;
      }
    }
    final loops = (part.first - part.last).distance < 1e-6;
    line = [
      ...line.take(nearest + 1),
      ...part.skip(1),
      if (!loops) ...part.reversed.skip(1),
      ...line.skip(nearest + 1),
    ];
  }
  return line;
}

/// How many points make a quarter of an ellipse, and a simple curve.
const _quarterSteps = 16;
const _curveSteps = 24;

/// Part of an ellipse around [center], with angles in quarter turns
/// clockwise from the right.
List<Offset> _arc(Offset center, Size radius, double start, double end) {
  final steps = math.max(2, ((end - start).abs() * _quarterSteps).round());
  return [
    for (var i = 0; i <= steps; i++)
      if ((start + (end - start) * i / steps) * math.pi / 2 case final angle)
        center +
            Offset(
              math.cos(angle) * radius.width,
              math.sin(angle) * radius.height,
            ),
  ];
}

Offset _quadratic(Offset from, Offset control, Offset to, double t) =>
    from * ((1 - t) * (1 - t)) + control * (2 * t * (1 - t)) + to * (t * t);

/// A box with round corners, clockwise from the top left.
List<Offset> _rounded(double w, double h, double radius) {
  final size = Size(radius, radius);
  final around = [
    ..._arc(Offset(radius, radius), size, 2, 3),
    ..._arc(Offset(w - radius, radius), size, 3, 4),
    ..._arc(Offset(w - radius, h - radius), size, 0, 1),
    ..._arc(Offset(radius, h - radius), size, 1, 2),
  ];
  return [...around, around.first];
}

/// A star with [points] points, the first on top, whose inner corners are
/// [inner] as far out. Without [inner], a polygon with that many corners.
List<Offset> _star(int points, {double? inner}) => [
  for (var i = 0; i <= points; i++) ...[
    Offset.fromDirection((i / points - 0.25) * 2 * math.pi),
    if (inner != null && i < points)
      Offset.fromDirection(((i + 0.5) / points - 0.25) * 2 * math.pi, inner),
  ],
];

/// A ring of round bumps.
List<Offset> _cloud() {
  const bumps = 8;
  Offset corner(int i) {
    final angle = i / bumps * 2 * math.pi;
    return Offset(math.cos(angle) * 1.5, math.sin(angle));
  }

  return [
    for (var i = 0; i < bumps; i++)
      ...() {
        final from = corner(i);
        final to = corner(i + 1);
        final across = to - from;
        final radius = across.distance / 2;
        final start = (-across).direction / (math.pi / 2);
        return _arc((from + to) / 2, Size(radius, radius), start, start + 2);
      }(),
  ];
}

/// An atom's three orbits, each starting where the one before crosses it.
List<List<Offset>> _orbits() {
  const long = 1.0;
  const short = 0.36;
  Offset at(int degrees, int tilt) {
    final angle = degrees * math.pi / 180;
    final reach =
        long *
        short /
        math.sqrt(
          math.pow(short * math.cos(angle), 2) +
              math.pow(long * math.sin(angle), 2),
        );
    return Offset.fromDirection(angle + tilt * math.pi / 180, reach);
  }

  return [
    for (final tilt in [0, 60, 120])
      // Orbits 60 degrees apart cross halfway between.
      [for (var i = 0; i <= 360; i += 5) at(i - 30, tilt)],
  ];
}

/// [points] stretched to fill a box [w] wide and [h] high.
List<Offset> _filling(List<Offset> points, double w, double h) {
  var box = Rect.fromPoints(points.first, points.first);
  for (final point in points) {
    box = box.expandToInclude(Rect.fromPoints(point, point));
  }
  return [
    for (final point in points)
      Offset(
        (point.dx - box.left) / box.width * w,
        (point.dy - box.top) / box.height * h,
      ),
  ];
}
