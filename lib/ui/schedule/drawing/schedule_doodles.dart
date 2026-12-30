import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../domain/models/class_schedule.dart';
import '../../core/readable_color.dart';
import 'schedule_pen.dart';
import 'schedule_shapes.dart';

/// Draws the design's small drawings where there's room [within] the
/// picture: the biggest where there's most, and none over words or boxes.
void paintDoodles(Canvas canvas, SchedulePen pen, {required Rect within}) {
  final kind = pen.design.doodles;
  final amount = pen.design.doodleAmount;
  if (kind == ScheduleDoodles.none || amount == 0) return;
  final unit = pen.unit;
  final spots = _freeSpots(
    pen,
    within,
    count: (4 + 20 * amount).round(),
    biggest: (4.2 + 2.6 * amount) * unit,
    smallest: 1.5 * unit,
  );
  final random = math.Random(3);
  final colors = _colorsFor(pen);
  for (final (i, (center, radius)) in spots.indexed) {
    // The small ones are simple shapes, as details wouldn't show.
    final small = radius < 2.7 * unit;
    _drawOne(
      canvas,
      pen,
      colors,
      i,
      small: small,
      center: center,
      size: 2 * radius * (small ? 0.8 : 0.94),
      angle: (random.nextDouble() - 0.5) * 0.42,
    );
  }
}

/// Draws a few of the design's drawings side by side on [size], to show
/// what they are.
void paintDoodleSample(Canvas canvas, Size size, SchedulePen pen) {
  final colors = _colorsFor(pen);
  final side = size.shortestSide;
  for (final (i, small, x, y, share, angle) in const [
    (0, false, 0.29, 0.3, 0.46, -0.1),
    (1, false, 0.7, 0.34, 0.44, 0.12),
    (0, true, 0.24, 0.76, 0.2, 0.1),
    (2, false, 0.6, 0.76, 0.4, -0.06),
  ]) {
    _drawOne(
      canvas,
      pen,
      colors,
      i,
      small: small,
      center: Offset(size.width * x, size.height * y),
      size: side * share,
      angle: angle,
    );
  }
}

typedef _DoodleColors = ({Color ink, Color light, List<Color> fills});

/// Draws the [i]th of the design's drawings, or of its [small] ones, [size]
/// big around [center].
void _drawOne(
  Canvas canvas,
  SchedulePen pen,
  _DoodleColors colors,
  int i, {
  required bool small,
  required Offset center,
  required double size,
  required double angle,
}) {
  final drawings = _drawings[pen.design.doodles]!;
  final set = small ? drawings.small : drawings.big;
  final sketch = _Sketch(
    canvas,
    ink: colors.ink,
    main: colors.fills[i % colors.fills.length],
    other: colors.fills[(i + 1) % colors.fills.length],
    light: colors.light,
    outlined: pen.design.doodleLines,
  );
  canvas
    ..save()
    ..translate(center.dx, center.dy)
    ..rotate(angle)
    ..scale(size / 100)
    ..translate(-50, -50);
  set[i % set.length](sketch);
  canvas.restore();
}

_DoodleColors _colorsFor(SchedulePen pen) {
  final under = pen.ground.first;
  final fills = [
    for (final color in [
      if (pen.colors.classes.isEmpty || !pen.isDark) pen.accent,
      for (final each in pen.colors.classes) Color(each),
    ])
      // A drawing the background's color wouldn't show.
      if (contrastOf(color, under) >= 1.18) color,
  ];
  return (
    ink: legible(pen.ink, pen.ground, ratio: 3),
    light: Color.lerp(under, Colors.white, 0.85)!,
    fills: fills.isEmpty
        ? [
            legible(pen.accent, [under], ratio: 1.5),
          ]
        : fills,
  );
}

/// The middles and radiuses of up to [count] circles in [within] that touch
/// nothing drawn, the biggest first.
List<(Offset, double)> _freeSpots(
  SchedulePen pen,
  Rect within, {
  required int count,
  required double biggest,
  required double smallest,
}) {
  final unit = pen.unit;
  final step = 1.5 * unit;
  final gap = 0.8 * unit;
  final taken = [...pen.placed, ...pen.boxes];
  // The places with room, and how much. There are thousands, looked at
  // again and again while a slider moves, so in plain lists of numbers.
  final xs = <double>[];
  final ys = <double>[];
  final rooms = <double>[];
  final near = <(double, double, double)>[];
  for (
    var y = within.top + smallest;
    y <= within.bottom - smallest;
    y += step
  ) {
    // What's too far above or below makes no difference in this row.
    near.clear();
    for (final rect in taken) {
      final dy = math.max(0.0, math.max(rect.top - y, y - rect.bottom));
      if (dy - gap < biggest) near.add((rect.left, rect.right, dy));
    }
    final open = math.min(biggest, math.min(y - within.top, within.bottom - y));
    for (
      var x = within.left + smallest;
      x <= within.right - smallest;
      x += step
    ) {
      var room = math.min(open, math.min(x - within.left, within.right - x));
      for (final (left, right, dy) in near) {
        if (room < smallest) break;
        final dx = x < left
            ? left - x
            : x > right
            ? x - right
            : 0.0;
        if (dx - gap < room) {
          room = math.min(room, math.sqrt(dx * dx + dy * dy) - gap);
        }
      }
      if (room < smallest) continue;
      xs.add(x);
      ys.add(y);
      rooms.add(room);
    }
  }
  final spots = <(Offset, double)>[];
  var length = rooms.length;
  while (spots.length < count && length > 0) {
    var best = 0;
    for (var i = 1; i < length; i++) {
      if (rooms[i] > rooms[best] + 0.01) best = i;
    }
    final (x, y) = (xs[best], ys[best]);
    // Not all as big as they can be, for a livelier look.
    final radius = spots.length % 3 == 2 ? rooms[best] * 0.72 : rooms[best];
    spots.add((Offset(x, y), radius));
    final edge = radius + 0.9 * unit;
    var kept = 0;
    for (var i = 0; i < length; i++) {
      final (dx, dy) = (xs[i] - x, ys[i] - y);
      final room = math.min(rooms[i], math.sqrt(dx * dx + dy * dy) - edge);
      if (room < smallest) continue;
      xs[kept] = xs[i];
      ys[kept] = ys[i];
      rooms[kept] = room;
      kept++;
    }
    length = kept;
  }
  return spots;
}

typedef _Drawing = void Function(_Sketch sketch);

const _drawings =
    <ScheduleDoodles, ({List<_Drawing> big, List<_Drawing> small})>{
      ScheduleDoodles.school: (
        big: [_pencil, _book, _ruler, _plane, _bulb, _pencil, _apple],
        small: [_star, _sparkle, _ring],
      ),
      ScheduleDoodles.flowers: (
        big: [_tulip, _daisy, _tulip, _sprig, _daisy],
        small: [_blossomSmall, _heart, _leafSmall],
      ),
      ScheduleDoodles.sky: (
        big: [_moon, _cloud, _planet, _star, _cloud],
        small: [_sparkle, _star, _ring],
      ),
      ScheduleDoodles.hearts: (
        big: [_heartShine, _letter, _heart, _heartShine],
        small: [_heart, _heart, _sparkle],
      ),
      ScheduleDoodles.cats: (
        big: [_cat, _paw, _fish, _cat, _yarn],
        small: [_pawSmall, _heart, _star],
      ),
      ScheduleDoodles.cafe: (
        big: [_cup, _milkTea, _donut, _cookie, _cup],
        small: [_bean, _heart, _sparkle],
      ),
      ScheduleDoodles.leaves: (
        big: [_pottedPlant, _sprig, _cactus, _sprig],
        small: [_leafSmall, _leafSmall, _ring],
      ),
      ScheduleDoodles.fruit: (
        big: [_strawberry, _citrus, _cherries, _watermelon, _strawberry],
        small: [_leafSmall, _heart, _ring],
      ),
      ScheduleDoodles.sparkles: (
        big: [_sparkle, _star, _sparkle],
        small: [_sparkle, _ring, _sparkle],
      ),
    };

/// One drawing's canvas, 100 across, and its colors. Filled shapes, or with
/// [outlined] only their lines, as drawn with a pen.
class _Sketch {
  _Sketch(
    this.canvas, {
    required this.ink,
    required this.main,
    required this.other,
    required this.light,
    required this.outlined,
  });

  final Canvas canvas;
  final Color ink;
  final Color main;
  final Color other;
  final Color light;
  final bool outlined;

  late final Color deep = Color.lerp(main, Colors.black, 0.28)!;

  void fill(Path path, [Color? color]) {
    if (outlined) {
      line(path, width: 3.2);
      return;
    }
    canvas.drawPath(path, Paint()..color = color ?? main);
  }

  /// A detail that a pen drawing leaves out.
  void detail(Path path, Color color) {
    if (!outlined) canvas.drawPath(path, Paint()..color = color);
  }

  void line(Path path, {Color? color, double width = 3}) => canvas.drawPath(
    path,
    Paint()
      ..color = outlined ? ink : color ?? deep
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = outlined ? 3.2 : width,
  );

  void circle(double x, double y, double radius, [Color? color]) =>
      fill(_oval(x, y, radius, radius), color);

  void dot(double x, double y, double radius, Color color) => canvas.drawCircle(
    Offset(x, y),
    radius,
    Paint()..color = outlined ? ink : color,
  );

  void turned(
    double angle,
    void Function() draw, [
    Offset at = const Offset(50, 50),
  ]) {
    canvas
      ..save()
      ..translate(at.dx, at.dy)
      ..rotate(angle)
      ..translate(-at.dx, -at.dy);
    draw();
    canvas.restore();
  }
}

Path _oval(double x, double y, double rx, double ry) =>
    Path()..addOval(Rect.fromLTRB(x - rx, y - ry, x + rx, y + ry));

Path _box(double l, double t, double r, double b, [double radius = 0]) =>
    Path()..addRRect(RRect.fromLTRBR(l, t, r, b, Radius.circular(radius)));

Path _at(Path path, double x, double y) => path.shift(Offset(x, y));

const _cream = Color(0xFFFFE7C7);
const _green = Color(0xFF6FA86B);
const _deepGreen = Color(0xFF4C8250);
const _brown = Color(0xFF8A5A3C);

// School --------------------------------------------------------------------

void _pencil(_Sketch s) => s.turned(-0.8, () {
  s
    ..fill(_box(4, 41, 17, 59, 4), const Color(0xFFF09CA5))
    ..fill(_box(16, 41, 25, 59), const Color(0xFFB9BEC6))
    ..fill(_box(25, 41, 74, 59))
    ..detail(_box(25, 47, 74, 53), Color.lerp(s.main, Colors.white, 0.35)!)
    ..fill(
      Path()
        ..moveTo(74, 41)
        ..lineTo(97, 50)
        ..lineTo(74, 59)
        ..close(),
      _cream,
    )
    ..detail(
      Path()
        ..moveTo(89, 46.9)
        ..lineTo(97, 50)
        ..lineTo(89, 53.1)
        ..close(),
      const Color(0xFF3A3A3A),
    );
});

void _book(_Sketch s) {
  Path page(double side) => Path()
    ..moveTo(50, 31)
    ..cubicTo(50 + side * 12, 21, 50 + side * 32, 21, 50 + side * 43, 27)
    ..lineTo(50 + side * 43, 73)
    ..cubicTo(50 + side * 32, 67, 50 + side * 12, 67, 50, 78)
    ..close();
  s
    ..detail(_box(4, 30, 96, 82, 5), s.main)
    ..fill(page(-1), s.light)
    ..fill(page(1), s.light);
  for (final side in const [-1.0, 1.0]) {
    for (final y in const [37.0, 46.0, 55.0]) {
      s.line(
        Path()
          ..moveTo(50 + side * 9, y)
          ..quadraticBezierTo(50 + side * 22, y - 7, 50 + side * 35, y - 5),
        color: s.main,
        width: 2.4,
      );
    }
  }
}

void _ruler(_Sketch s) => s.turned(-0.55, () {
  s.fill(_box(3, 37, 97, 63, 4));
  for (var i = 1; i < 12; i++) {
    final x = 3 + i * 7.8;
    s.line(
      Path()
        ..moveTo(x, 37)
        ..lineTo(x, i.isEven ? 50 : 45),
      width: 2.2,
    );
  }
});

void _plane(_Sketch s) {
  s
    ..fill(
      Path()
        ..moveTo(5, 48)
        ..lineTo(95, 12)
        ..lineTo(62, 86)
        ..lineTo(45, 60)
        ..close(),
      s.outlined ? null : s.main,
    )
    ..detail(
      Path()
        ..moveTo(45, 60)
        ..lineTo(95, 12)
        ..lineTo(40, 82)
        ..close(),
      s.deep,
    )
    ..line(
      Path()
        ..moveTo(45, 60)
        ..lineTo(95, 12),
      width: 2,
    );
}

void _bulb(_Sketch s) {
  s
    ..fill(
      Path()
        ..moveTo(38, 68)
        ..cubicTo(38, 58, 22, 54, 22, 36)
        ..cubicTo(22, 18, 35, 8, 50, 8)
        ..cubicTo(65, 8, 78, 18, 78, 36)
        ..cubicTo(78, 54, 62, 58, 62, 68)
        ..close(),
      const Color(0xFFFFD465),
    )
    ..fill(_box(38, 71, 62, 79, 3), const Color(0xFF9AA1AC))
    ..fill(_box(41, 82, 59, 89, 3), const Color(0xFF9AA1AC))
    ..line(
      Path()
        ..moveTo(42, 66)
        ..lineTo(42, 46)
        ..lineTo(50, 53)
        ..lineTo(58, 46)
        ..lineTo(58, 66),
      color: const Color(0xFFE59B2F),
      width: 2.6,
    );
}

void _apple(_Sketch s) {
  s
    ..fill(
      Path()
        ..moveTo(50, 32)
        ..cubicTo(36, 20, 10, 26, 14, 54)
        ..cubicTo(17, 78, 34, 94, 50, 86)
        ..cubicTo(66, 94, 83, 78, 86, 54)
        ..cubicTo(90, 26, 64, 20, 50, 32)
        ..close(),
      const Color(0xFFE4605E),
    )
    ..line(
      Path()
        ..moveTo(50, 32)
        ..quadraticBezierTo(49, 18, 56, 10),
      color: _brown,
      width: 4,
    )
    ..turned(
      -0.35,
      () => s.fill(_at(leaf(26, width: 0.6), 54, 21), _green),
      const Offset(54, 21),
    );
}

void _star(_Sketch s) =>
    s.fill(_at(star(92, inner: 0.5), 50, 52), s.outlined ? null : s.main);

void _sparkle(_Sketch s) => s.fill(_at(sparkle(98), 50, 50));

void _ring(_Sketch s) =>
    s.line(_oval(50, 50, 26, 26), color: s.main, width: 13);

// Flowers -------------------------------------------------------------------

void _tulip(_Sketch s) {
  s
    ..line(
      Path()
        ..moveTo(50, 97)
        ..quadraticBezierTo(48, 72, 50, 46),
      color: _green,
      width: 4.4,
    )
    ..fill(
      Path()
        ..moveTo(50, 95)
        ..cubicTo(28, 86, 24, 66, 27, 54)
        ..cubicTo(39, 62, 48, 74, 50, 95)
        ..close(),
      _green,
    )
    ..fill(
      Path()
        ..moveTo(50, 95)
        ..cubicTo(72, 88, 76, 72, 74, 61)
        ..cubicTo(62, 67, 53, 78, 50, 95)
        ..close(),
      _deepGreen,
    )
    ..fill(
      Path()
        ..moveTo(28, 12)
        ..cubicTo(38, 16, 42, 20, 43, 24)
        ..cubicTo(44, 14, 47, 7, 50, 3)
        ..cubicTo(53, 7, 56, 14, 57, 24)
        ..cubicTo(58, 20, 62, 16, 72, 12)
        ..cubicTo(77, 34, 68, 50, 50, 50)
        ..cubicTo(32, 50, 23, 34, 28, 12)
        ..close(),
    )
    ..detail(
      Path()
        ..moveTo(50, 3)
        ..cubicTo(40, 16, 40, 38, 50, 50)
        ..cubicTo(60, 38, 60, 16, 50, 3)
        ..close(),
      Color.lerp(s.main, Colors.white, 0.28)!,
    );
}

void _daisy(_Sketch s) {
  for (var i = 0; i < 9; i++) {
    s.turned(
      i * 2 * math.pi / 9,
      () => s.fill(_oval(50, 23, 10.5, 20), s.outlined ? null : s.main),
    );
  }
  s
    ..detail(_oval(50, 50, 15, 15), const Color(0xFFFFC94D))
    ..detail(_oval(46, 46, 5, 5), const Color(0xFFFFE08A));
  if (s.outlined) s.dot(50, 50, 9, s.ink);
}

void _blossomSmall(_Sketch s) {
  s
    ..fill(_at(blossom(100), 50, 50))
    ..dot(50, 50, 9, const Color(0xFFFFC94D));
}

void _sprig(_Sketch s) {
  s.line(
    Path()
      ..moveTo(18, 92)
      ..quadraticBezierTo(42, 62, 78, 12),
    color: _deepGreen,
    width: 3.2,
  );
  for (final (x, y, angle, size) in const [
    (26.0, 82.0, -1.9, 30.0),
    (34.0, 72.0, -0.05, 32.0),
    (42.0, 61.0, -2.0, 30.0),
    (51.0, 50.0, -0.1, 30.0),
    (59.0, 38.0, -2.1, 26.0),
    (67.0, 28.0, -0.15, 25.0),
    (76.0, 15.0, -1.0, 18.0),
  ]) {
    s.turned(
      angle,
      () => s.fill(_at(leaf(size, width: 0.6), x, y), _green),
      Offset(x, y),
    );
  }
}

void _leafSmall(_Sketch s) => s.turned(-0.7, () {
  s
    ..fill(_at(leaf(96, width: 0.62), 2, 50), _green)
    ..line(
      Path()
        ..moveTo(8, 50)
        ..lineTo(76, 50),
      color: _deepGreen,
      width: 4,
    );
});

// Sky -----------------------------------------------------------------------

void _moon(_Sketch s) => s.fill(
  Path.combine(
    PathOperation.difference,
    _oval(48, 50, 42, 42),
    _oval(66, 40, 36, 36),
  ),
  const Color(0xFFFFD98A),
);

void _cloud(_Sketch s) => s.fill(_at(cloud(94), 3, 72), s.light);

void _planet(_Sketch s) {
  s
    ..circle(50, 50, 27)
    ..detail(
      Path.combine(
        PathOperation.intersect,
        _oval(50, 50, 27, 27),
        _box(20, 52, 80, 62),
      ),
      s.deep,
    )
    ..turned(
      -0.35,
      () => s.line(
        Path()
          ..addArc(const Rect.fromLTRB(3, 38, 97, 62), -0.35, math.pi + 0.7),
        color: s.other,
        width: 5,
      ),
    );
}

// Hearts --------------------------------------------------------------------

void _heart(_Sketch s) => s.fill(_at(heart(94), 50, 50));

void _heartShine(_Sketch s) {
  s
    ..fill(_at(heart(94), 50, 50))
    ..line(
      Path()
        ..moveTo(21, 40)
        ..quadraticBezierTo(21, 27, 32, 23),
      color: Color.lerp(s.main, Colors.white, 0.65),
      width: 5.5,
    );
}

void _letter(_Sketch s) {
  s
    ..fill(_box(6, 22, 94, 80, 6), s.light)
    ..line(_box(6, 22, 94, 80, 6), color: s.main, width: 3.4)
    ..line(
      Path()
        ..moveTo(9, 26)
        ..lineTo(50, 56)
        ..lineTo(91, 26),
      color: s.main,
      width: 3.4,
    )
    ..fill(_at(heart(26), 50, 56));
}

// Cats ----------------------------------------------------------------------

void _cat(_Sketch s) {
  s.fill(
    Path()
      ..moveTo(17, 40)
      ..lineTo(18, 13)
      ..quadraticBezierTo(20, 9, 24, 12)
      ..lineTo(41, 26)
      ..quadraticBezierTo(50, 24, 59, 26)
      ..lineTo(76, 12)
      ..quadraticBezierTo(80, 9, 82, 13)
      ..lineTo(83, 40)
      ..cubicTo(96, 66, 78, 88, 50, 88)
      ..cubicTo(22, 88, 4, 66, 17, 40)
      ..close(),
  );
  final dark = s.outlined ? s.ink : textOn(s.main);
  final pink = Color.lerp(s.main, const Color(0xFFF08A98), 0.75)!;
  s
    ..detail(
      Path()
        ..moveTo(23, 31)
        ..lineTo(24, 20)
        ..lineTo(33, 27)
        ..close(),
      pink,
    )
    ..detail(
      Path()
        ..moveTo(77, 31)
        ..lineTo(76, 20)
        ..lineTo(67, 27)
        ..close(),
      pink,
    )
    ..dot(33, 52, 4.6, dark)
    ..dot(67, 52, 4.6, dark)
    ..detail(_oval(23, 63, 6, 4), pink)
    ..detail(_oval(77, 63, 6, 4), pink);
  s.canvas.drawPath(
    Path()
      ..moveTo(40, 63)
      ..quadraticBezierTo(45, 70, 50, 63)
      ..quadraticBezierTo(55, 70, 60, 63),
    Paint()
      ..color = dark
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 3,
  );
}

void _paw(_Sketch s) {
  s.fill(
    Path()
      ..moveTo(50, 46)
      ..cubicTo(66, 46, 80, 66, 76, 80)
      ..cubicTo(72, 92, 60, 86, 50, 86)
      ..cubicTo(40, 86, 28, 92, 24, 80)
      ..cubicTo(20, 66, 34, 46, 50, 46)
      ..close(),
  );
  for (final (x, y) in const [
    (15.0, 46.0), (37.0, 25.0), (63.0, 25.0), (85.0, 46.0), //
  ]) {
    s.fill(_oval(x, y, 10, 13));
  }
}

void _pawSmall(_Sketch s) => _paw(s);

void _fish(_Sketch s) {
  s
    ..fill(
      Path()
        ..moveTo(6, 50)
        ..cubicTo(20, 20, 54, 20, 70, 48)
        ..lineTo(94, 28)
        ..quadraticBezierTo(86, 50, 94, 72)
        ..lineTo(70, 52)
        ..cubicTo(54, 80, 20, 80, 6, 50)
        ..close(),
    )
    ..dot(24, 46, 4, s.outlined ? s.ink : textOn(s.main))
    ..line(
      Path()
        ..moveTo(40, 36)
        ..quadraticBezierTo(48, 50, 40, 64),
      width: 3,
    );
}

void _yarn(_Sketch s) {
  s.circle(50, 50, 38);
  for (final d in const [-16.0, 0.0, 16.0]) {
    s.line(
      Path()
        ..moveTo(20 + d.abs() * 0.3, 42 + d)
        ..quadraticBezierTo(50, 22 + d, 80 - d.abs() * 0.3, 42 + d),
      width: 2.6,
    );
  }
  s.line(
    Path()
      ..moveTo(76, 78)
      ..quadraticBezierTo(90, 92, 97, 82),
    color: s.main,
    width: 4,
  );
}

// Café ----------------------------------------------------------------------

void _steam(_Sketch s, double x, double top, double bottom) {
  final middle = (top + bottom) / 2;
  s.line(
    Path()
      ..moveTo(x, bottom)
      ..quadraticBezierTo(x - 7, (bottom + middle) / 2, x, middle)
      ..quadraticBezierTo(x + 7, (top + middle) / 2, x, top),
    color: s.main,
    width: 3.4,
  );
}

void _cup(_Sketch s) {
  _steam(s, 36, 6, 28);
  _steam(s, 54, 4, 28);
  s
    ..line(
      Path()
        ..moveTo(73, 46)
        ..cubicTo(98, 42, 98, 72, 67, 70),
      color: s.main,
      width: 6,
    )
    ..fill(
      Path()
        ..moveTo(14, 36)
        ..lineTo(76, 36)
        ..cubicTo(76, 62, 70, 84, 58, 84)
        ..lineTo(32, 84)
        ..cubicTo(20, 84, 14, 62, 14, 36)
        ..close(),
    )
    ..detail(_oval(45, 37, 29, 5), _brown)
    ..fill(_box(12, 88, 78, 94, 3), s.outlined ? null : s.deep);
}

void _milkTea(_Sketch s) {
  s
    ..line(
      Path()
        ..moveTo(56, 26)
        ..lineTo(64, 2),
      color: s.other,
      width: 6,
    )
    ..fill(
      Path()
        ..moveTo(23, 30)
        ..lineTo(77, 30)
        ..lineTo(69, 90)
        ..quadraticBezierTo(68, 96, 62, 96)
        ..lineTo(38, 96)
        ..quadraticBezierTo(32, 96, 31, 90)
        ..close(),
      const Color(0xFFDDB892),
    )
    ..fill(
      Path()
        ..moveTo(20, 30)
        ..quadraticBezierTo(22, 18, 50, 18)
        ..quadraticBezierTo(78, 18, 80, 30)
        ..close(),
    );
  for (final (x, y) in const [
    (39.0, 87.0), (50.0, 89.0), (61.0, 87.0), (44.0, 78.0), (56.0, 79.0), //
    (36.0, 73.0), (64.0, 72.0),
  ]) {
    s.dot(x, y, 4.4, const Color(0xFF4A2F24));
  }
}

void _donut(_Sketch s) {
  Path withHole(double radius, double hole) => Path()
    ..fillType = PathFillType.evenOdd
    ..addOval(Rect.fromCircle(center: const Offset(50, 50), radius: radius))
    ..addOval(Rect.fromCircle(center: const Offset(50, 50), radius: hole));
  s
    ..fill(withHole(45, 13), const Color(0xFFD9A066))
    ..detail(withHole(38, 16), s.main);
  for (var i = 0; i < 10; i++) {
    final angle = i * 2 * math.pi / 10 + 0.2;
    final from = Offset(
      50 + 27 * math.cos(angle) + (i.isEven ? 3 : -3),
      50 + 27 * math.sin(angle),
    );
    s.line(
      Path()
        ..moveTo(from.dx, from.dy)
        ..relativeLineTo(5 * math.cos(angle * 2.3), 5 * math.sin(angle * 2.3)),
      color: i.isEven ? s.light : s.other,
      width: 3,
    );
  }
}

void _cookie(_Sketch s) {
  s.circle(50, 50, 42, const Color(0xFFD9A066));
  for (final (x, y, r) in const [
    (34.0, 34.0, 6.0), (62.0, 30.0, 5.0), (70.0, 54.0, 6.0), //
    (46.0, 54.0, 5.0), (30.0, 62.0, 5.0), (56.0, 74.0, 6.0),
  ]) {
    s.dot(x, y, r, _brown);
  }
}

void _bean(_Sketch s) => s.turned(0.6, () {
  s
    ..fill(_oval(50, 50, 30, 44), _brown)
    ..line(
      Path()
        ..moveTo(50, 8)
        ..cubicTo(34, 36, 66, 62, 50, 92),
      color: _cream,
      width: 5,
    );
});

// Plants --------------------------------------------------------------------

void _pot(_Sketch s) => s
  ..fill(
    Path()
      ..moveTo(29, 68)
      ..lineTo(71, 68)
      ..lineTo(65, 96)
      ..lineTo(35, 96)
      ..close(),
    const Color(0xFFD08B62),
  )
  ..fill(_box(25, 60, 75, 70, 3), const Color(0xFFDE9B71));

void _pottedPlant(_Sketch s) {
  for (final (angle, size) in const [
    (-1.57, 56.0), (-2.2, 46.0), (-0.94, 46.0), (-2.75, 34.0), (-0.4, 34.0), //
  ]) {
    s.turned(
      angle,
      () => s.fill(
        _at(leaf(size, width: 0.5), 50, 60),
        size > 50 ? _deepGreen : _green,
      ),
      const Offset(50, 60),
    );
  }
  _pot(s);
}

void _cactus(_Sketch s) {
  s
    ..line(
      Path()
        ..moveTo(50, 46)
        ..lineTo(28, 46)
        ..lineTo(28, 30),
      color: _green,
      width: 11,
    )
    ..line(
      Path()
        ..moveTo(50, 40)
        ..lineTo(72, 40)
        ..lineTo(72, 24),
      color: _green,
      width: 11,
    )
    ..fill(_box(39, 8, 61, 64, 11), _green);
  for (final (x, y) in const [
    (46.0, 20.0), (54.0, 28.0), (46.0, 36.0), (54.0, 45.0), //
  ]) {
    s.line(
      Path()
        ..moveTo(x, y)
        ..relativeLineTo(0, 4),
      color: s.light,
      width: 2.2,
    );
  }
  _pot(s);
}

// Fruit ---------------------------------------------------------------------

void _strawberry(_Sketch s) {
  s.fill(
    Path()
      ..moveTo(50, 96)
      ..cubicTo(26, 84, 8, 54, 15, 36)
      ..cubicTo(22, 20, 40, 22, 50, 27)
      ..cubicTo(60, 22, 78, 20, 85, 36)
      ..cubicTo(92, 54, 74, 84, 50, 96)
      ..close(),
    const Color(0xFFE8505B),
  );
  for (final (x, y) in const [
    (32.0, 44.0), (50.0, 42.0), (68.0, 44.0), (40.0, 58.0), (60.0, 58.0), //
    (50.0, 73.0),
  ]) {
    s.dot(x, y, 2.4, const Color(0xFFFFE08A));
  }
  s
    ..fill(
      Path()
        ..moveTo(50, 30)
        ..quadraticBezierTo(36, 38, 24, 28)
        ..quadraticBezierTo(36, 24, 38, 18)
        ..quadraticBezierTo(46, 20, 50, 12)
        ..quadraticBezierTo(54, 20, 62, 18)
        ..quadraticBezierTo(64, 24, 76, 28)
        ..quadraticBezierTo(64, 38, 50, 30)
        ..close(),
      _green,
    )
    ..line(
      Path()
        ..moveTo(50, 16)
        ..lineTo(54, 5),
      color: _deepGreen,
      width: 4,
    );
}

void _citrus(_Sketch s) {
  s
    ..circle(50, 50, 45, const Color(0xFFF7A93B))
    ..detail(_oval(50, 50, 38, 38), const Color(0xFFFFF0CF));
  for (var i = 0; i < 8; i++) {
    final angle = i * math.pi / 4;
    s.turned(angle, () {
      final wedge = Path()
        ..moveTo(50, 46)
        ..lineTo(38.5, 20)
        ..quadraticBezierTo(50, 12, 61.5, 20)
        ..close();
      s.outlined
          ? s.line(
              Path()
                ..moveTo(50, 50)
                ..lineTo(50, 14),
              width: 2.4,
            )
          : s.detail(wedge, const Color(0xFFFFC163));
    });
  }
}

void _cherries(_Sketch s) {
  s
    ..line(
      Path()
        ..moveTo(28, 62)
        ..quadraticBezierTo(38, 28, 62, 8),
      color: _deepGreen,
      width: 3.4,
    )
    ..line(
      Path()
        ..moveTo(70, 66)
        ..quadraticBezierTo(72, 34, 62, 8),
      color: _deepGreen,
      width: 3.4,
    )
    ..turned(
      0.25,
      () => s.fill(_at(leaf(34, width: 0.55), 62, 10), _green),
      const Offset(62, 10),
    )
    ..circle(27, 74, 20, const Color(0xFFD9434E))
    ..circle(71, 78, 19, const Color(0xFFE4555F))
    ..detail(_oval(20, 67, 5, 4), const Color(0xFFF5A3A8))
    ..detail(_oval(64, 71, 5, 4), const Color(0xFFF5A3A8));
}

void _watermelon(_Sketch s) => s.turned(0.15, () {
  Path slice(double inset) => Path()
    ..moveTo(4 + inset, 34)
    ..lineTo(96 - inset, 34)
    ..arcToPoint(Offset(4 + inset, 34), radius: Radius.circular(46 - inset))
    ..close();
  s
    ..fill(slice(0), _deepGreen)
    ..detail(slice(6), const Color(0xFFEAF6DC))
    ..detail(slice(10), const Color(0xFFEF5F67));
  for (final (x, y) in const [
    (34.0, 46.0), (50.0, 44.0), (66.0, 46.0), (42.0, 58.0), (58.0, 58.0), //
  ]) {
    s.dot(x, y, 2.8, const Color(0xFF3A2326));
  }
});
