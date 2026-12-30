import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../../domain/models/class_schedule.dart';
import '../../core/readable_color.dart';
import 'schedule_pen.dart';
import 'schedule_shapes.dart';

/// Draws what's behind everything: a color, a pattern or the user's photo.
/// Patterns' bigger pieces keep clear of the words [pen] has placed.
void paintBackdrop(Canvas canvas, SchedulePen pen) {
  final page = Offset.zero & pen.size;
  canvas.drawRect(page, Paint()..color = pen.paper);
  switch (pen.design.backdrop) {
    case ScheduleBackdrop.plain:
      break;
    case ScheduleBackdrop.blend:
      _blend(canvas, pen);
    case ScheduleBackdrop.glow:
      _glow(canvas, pen);
    case ScheduleBackdrop.squares:
      _squares(canvas, pen, 4);
    case ScheduleBackdrop.notebook:
      _squares(canvas, pen, 3);
      _margin(canvas, pen);
    case ScheduleBackdrop.lines:
      _rows(canvas, pen, 4);
      _margin(canvas, pen);
    case ScheduleBackdrop.dots:
      _dots(canvas, pen);
    case ScheduleBackdrop.stripes:
      _stripes(canvas, pen);
    case ScheduleBackdrop.checks:
      _checks(canvas, pen);
    case ScheduleBackdrop.waves:
      _waves(canvas, pen);
    case ScheduleBackdrop.rays:
      _rays(canvas, pen);
    case ScheduleBackdrop.confetti:
      _confetti(canvas, pen);
    case ScheduleBackdrop.hearts:
      _scattered(canvas, pen, step: 15, (canvas, size, random) {
        canvas.drawPath(heart(size), Paint()..color = pen.paper2);
      });
    case ScheduleBackdrop.petals:
      _petals(canvas, pen);
    case ScheduleBackdrop.stars:
      _stars(canvas, pen);
    case ScheduleBackdrop.clouds:
      _clouds(canvas, pen);
    case ScheduleBackdrop.leaves:
      _leaves(canvas, pen);
    case ScheduleBackdrop.photo:
      pen.hasPhoto ? paintPhoto(canvas, pen) : _blend(canvas, pen);
  }
}

/// Draws the user's photo over the whole picture, the part of it the user
/// picked, as blurred and as covered as the design says, and covered more
/// where words couldn't be read.
void paintPhoto(Canvas canvas, SchedulePen pen, {double moreBlur = 0}) {
  final page = Offset.zero & pen.size;
  final blur = (pen.design.blur * 3 + moreBlur) * pen.unit;
  final paint = Paint()..filterQuality = FilterQuality.medium;
  if (blur > 0) {
    paint.imageFilter = ui.ImageFilter.blur(
      sigmaX: blur,
      sigmaY: blur,
      tileMode: TileMode.clamp,
    );
  }
  canvas.drawImageRect(pen.photo!.image, pen.photoPart, page, paint);
  for (final cover in [
    if (pen.design.dim > 0) pen.paper.withValues(alpha: pen.design.dim),
    ?pen.veil,
  ]) {
    canvas.drawRect(page, Paint()..color = cover);
  }
}

void _blend(Canvas canvas, SchedulePen pen) {
  final page = Offset.zero & pen.size;
  canvas.drawRect(
    page,
    Paint()
      ..shader = LinearGradient(
        begin: SchedulePen.blendFrom,
        end: SchedulePen.blendTo,
        colors: [pen.paper, pen.paper2],
      ).createShader(page),
  );
}

void _glow(Canvas canvas, SchedulePen pen) {
  final Size(:width, :height) = pen.size;
  final longest = pen.size.longestSide;
  // Where, how big, and which color.
  final glows = [
    (const Offset(0.9, 0.12), 0.55, pen.paper2),
    (const Offset(0.05, 0.42), 0.5, Color.lerp(pen.paper2, pen.accent, 0.35)!),
    (const Offset(0.85, 0.78), 0.6, Color.lerp(pen.paper2, pen.accent, 0.15)!),
    (const Offset(0.15, 1), 0.45, pen.paper2),
  ];
  for (final (place, size, color) in glows) {
    final rect = Rect.fromCircle(
      center: Offset(place.dx * width, place.dy * height),
      radius: size * longest,
    );
    canvas.drawRect(
      Offset.zero & pen.size,
      Paint()
        ..shader = RadialGradient(
          colors: [
            color.withValues(alpha: 0.75),
            color.withValues(alpha: 0.3),
            color.withValues(alpha: 0),
          ],
          stops: const [0, 0.5, 1],
        ).createShader(rect),
    );
  }
}

void _squares(Canvas canvas, SchedulePen pen, double step) {
  _rows(canvas, pen, step);
  final paint = _thin(pen);
  for (var x = step * pen.unit; x < pen.size.width; x += step * pen.unit) {
    canvas.drawLine(Offset(x, 0), Offset(x, pen.size.height), paint);
  }
}

void _rows(Canvas canvas, SchedulePen pen, double step) {
  final paint = _thin(pen);
  for (var y = step * pen.unit; y < pen.size.height; y += step * pen.unit) {
    canvas.drawLine(Offset(0, y), Offset(pen.size.width, y), paint);
  }
}

Paint _thin(SchedulePen pen) => Paint()
  ..color = pen.pattern
  ..strokeWidth = math.max(1, 0.14 * pen.unit);

/// The line down a notebook page.
void _margin(Canvas canvas, SchedulePen pen) => canvas.drawLine(
  Offset(2.2 * pen.unit, 0),
  Offset(2.2 * pen.unit, pen.size.height),
  Paint()
    ..color = pen.accent
    ..strokeWidth = math.max(1, 0.25 * pen.unit),
);

void _dots(Canvas canvas, SchedulePen pen) {
  final step = 3.6 * pen.unit;
  canvas.drawPoints(
    ui.PointMode.points,
    [
      for (var y = step / 2; y < pen.size.height; y += step)
        for (var x = step / 2; x < pen.size.width; x += step) Offset(x, y),
    ],
    Paint()
      ..color = pen.pattern
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 0.62 * pen.unit,
  );
}

void _stripes(Canvas canvas, SchedulePen pen) {
  final paint = Paint()..color = pen.pattern;
  final step = pen.size.width / (pen.size.width / (7 * pen.unit)).round();
  for (var x = 0.0; x < pen.size.width; x += step) {
    canvas.drawRect(Rect.fromLTWH(x, 0, step / 2, pen.size.height), paint);
  }
}

void _checks(Canvas canvas, SchedulePen pen) {
  final across = (pen.size.width / (10 * pen.unit)).round();
  final step = pen.size.width / across;
  final paint = Paint()..color = pen.pattern.withValues(alpha: 0.55);
  for (var x = 0.0; x < pen.size.width; x += step) {
    canvas.drawRect(Rect.fromLTWH(x, 0, step / 2, pen.size.height), paint);
  }
  for (var y = 0.0; y < pen.size.height; y += step) {
    canvas.drawRect(Rect.fromLTWH(0, y, pen.size.width, step / 2), paint);
  }
}

void _waves(Canvas canvas, SchedulePen pen) {
  final Size(:width, :height) = pen.size;
  final unit = pen.unit;
  for (final (i, share) in const [0.3, 0.62, 1.0].indexed) {
    final color = Color.lerp(pen.paper, pen.pattern, share)!;
    final top = height - (26 - 8.5 * i) * unit;
    final tall = (3.2 - 0.5 * i) * unit;
    final long = width / (1.5 + 0.35 * i);
    final path = Path()..moveTo(0, height);
    for (var x = 0.0; x <= width + unit; x += 1.5 * unit) {
      final at = (x / long + 0.23 * i) * 2 * math.pi;
      path.lineTo(x, top + math.sin(at) * tall);
    }
    path
      ..lineTo(width, height)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }
}

void _rays(Canvas canvas, SchedulePen pen) {
  final Size(:width, :height) = pen.size;
  final from = Offset(width / 2, height * 0.36);
  final far = width + height;
  const rays = 18;
  final paint = Paint()..color = Color.lerp(pen.paper, pen.pattern, 0.75)!;
  for (var i = 0; i < rays; i++) {
    final angle = (i + 0.25) * 2 * math.pi / rays;
    final next = angle + math.pi / rays;
    canvas.drawPath(
      Path()
        ..moveTo(from.dx, from.dy)
        ..lineTo(
          from.dx + far * math.cos(angle),
          from.dy + far * math.sin(angle),
        )
        ..lineTo(from.dx + far * math.cos(next), from.dy + far * math.sin(next))
        ..close(),
      paint,
    );
  }
}

/// Calls [draw] for places spread over the picture, a little off a grid
/// [step] units wide, away from words outside of boxes. The canvas is moved
/// and turned to each.
void _scattered(
  Canvas canvas,
  SchedulePen pen,
  void Function(Canvas canvas, double size, math.Random random) draw, {
  required double step,
  double size = 3.4,
  double turn = 0.5,
}) {
  final random = math.Random(7);
  final gap = step * pen.unit;
  final keepOff = [for (final rect in pen.placed) rect.inflate(1.2 * pen.unit)];
  var row = 0;
  for (var y = gap / 2; y < pen.size.height + gap / 2; y += gap * 0.86) {
    row++;
    for (
      var x = row.isEven ? 0.0 : gap / 2;
      x < pen.size.width + gap;
      x += gap
    ) {
      final at = Offset(
        x + (random.nextDouble() - 0.5) * gap * 0.5,
        y + (random.nextDouble() - 0.5) * gap * 0.5,
      );
      final big = size * pen.unit * (0.65 + random.nextDouble() * 0.7);
      final angle = (random.nextDouble() - 0.5) * 2 * turn;
      final reach = Rect.fromCircle(center: at, radius: big / 2);
      if (keepOff.any((rect) => rect.overlaps(reach))) continue;
      canvas
        ..save()
        ..translate(at.dx, at.dy)
        ..rotate(angle);
      draw(canvas, big, random);
      canvas.restore();
    }
  }
}

void _confetti(Canvas canvas, SchedulePen pen) {
  final colors = [
    for (final color in [
      pen.paper2,
      pen.accent,
      for (final each in pen.colors.classes) Color(each),
    ])
      Color.lerp(pen.paper, color, 0.7)!,
  ];
  _scattered(canvas, pen, step: 9, size: 1.9, turn: math.pi, (
    canvas,
    size,
    random,
  ) {
    final paint = Paint()..color = colors[random.nextInt(colors.length)];
    switch (random.nextInt(4)) {
      case 0:
        canvas.drawCircle(Offset.zero, size * 0.4, paint);
      case 1:
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: Offset.zero,
              width: size * 1.3,
              height: size * 0.5,
            ),
            Radius.circular(size * 0.2),
          ),
          paint,
        );
      case 2:
        canvas.drawPath(
          Path()
            ..moveTo(0, -size * 0.55)
            ..lineTo(size * 0.55, size * 0.4)
            ..lineTo(-size * 0.55, size * 0.4)
            ..close(),
          paint,
        );
      case _:
        canvas.drawPath(
          Path()
            ..moveTo(-size * 0.8, 0)
            ..quadraticBezierTo(-size * 0.4, -size * 0.8, 0, 0)
            ..quadraticBezierTo(size * 0.4, size * 0.8, size * 0.8, 0),
          paint
            ..style = PaintingStyle.stroke
            ..strokeCap = StrokeCap.round
            ..strokeWidth = size * 0.26,
        );
    }
  });
}

void _petals(Canvas canvas, SchedulePen pen) {
  final petal = Paint()..color = pen.paper2;
  final heartOf = Paint()..color = Color.lerp(pen.paper2, pen.accent, 0.45)!;
  _scattered(canvas, pen, step: 16, size: 4.6, turn: math.pi, (
    canvas,
    size,
    random,
  ) {
    if (random.nextInt(3) == 0) {
      // One petal, on its way down.
      canvas.drawPath(
        Path()
          ..moveTo(0, -size * 0.35)
          ..quadraticBezierTo(size * 0.4, 0, 0, size * 0.35)
          ..quadraticBezierTo(-size * 0.4, 0, 0, -size * 0.35),
        petal,
      );
      return;
    }
    canvas.drawPath(blossom(size), petal);
    canvas.drawCircle(Offset.zero, size * 0.09, heartOf);
  });
}

void _stars(Canvas canvas, SchedulePen pen) {
  final random = math.Random(11);
  final Size(:width, :height) = pen.size;
  final count = (width * height / (pen.unit * pen.unit) / 130).round();
  final keepOff = [for (final rect in pen.placed) rect.inflate(0.3 * pen.unit)];
  for (var i = 0; i < count; i++) {
    final at = Offset(
      random.nextDouble() * width,
      random.nextDouble() * height,
    );
    final radius = (0.1 + random.nextDouble() * 0.18) * pen.unit;
    final alpha = 0.3 + random.nextDouble() * 0.6;
    if (keepOff.any((rect) => rect.contains(at))) continue;
    canvas.drawCircle(
      at,
      radius,
      Paint()..color = pen.paper2.withValues(alpha: alpha),
    );
  }
  _scattered(canvas, pen, step: 24, size: 2.6, turn: 0, (canvas, size, _) {
    canvas.drawPath(
      sparkle(size),
      Paint()..color = pen.paper2.withValues(alpha: 0.85),
    );
  });
}

void _clouds(Canvas canvas, SchedulePen pen) {
  final random = math.Random(5);
  final Size(:width, :height) = pen.size;
  final unit = pen.unit;
  var left = true;
  for (var y = 8 * unit; y < height; y += 17 * unit) {
    final wide = (22 + random.nextDouble() * 16) * unit;
    final x = left
        ? (random.nextDouble() * 0.3 - 0.1) * width
        : width - wide * (0.9 - random.nextDouble() * 0.3);
    left = !left;
    canvas
      ..save()
      ..translate(x, y)
      ..drawPath(
        cloud(wide),
        Paint()
          ..color = pen.pattern.withValues(
            alpha: 0.55 + random.nextDouble() * 0.45,
          ),
      )
      ..restore();
  }
}

void _leaves(Canvas canvas, SchedulePen pen) {
  final Size(:width, :height) = pen.size;
  final long = math.min(46 * pen.unit, height * 0.42);
  final light = Color.lerp(pen.paper, pen.pattern, 0.6)!;
  // A branch in from each of two corners, with a lighter one behind.
  for (final (place, angle, color, size) in [
    (Offset(width * 1.02, height * 0.02), 2.75, light, 1.1),
    (Offset(width * 1.02, -height * 0.01), 2.25, pen.pattern, 1.0),
    (Offset(-width * 0.02, height * 0.98), -0.4, light, 1.1),
    (Offset(-width * 0.02, height * 1.01), -0.9, pen.pattern, 1.0),
  ]) {
    canvas
      ..save()
      ..translate(place.dx, place.dy)
      ..rotate(angle);
    paintBranch(canvas, long * size, color);
    canvas.restore();
  }
}

/// Draws the sheet between the background and the classes in [rect].
void paintPanel(Canvas canvas, SchedulePen pen, Rect rect) {
  final unit = pen.unit;
  final Path shape;
  switch (pen.design.panel) {
    case SchedulePanel.none:
      return;
    case SchedulePanel.paper:
      shape = Path()
        ..addRRect(
          RRect.fromRectAndRadius(
            rect,
            Radius.circular(pen.design.corners * 4 * unit),
          ),
        );
    case SchedulePanel.receipt:
      shape = _receipt(rect, unit);
    case SchedulePanel.glass:
      shape = Path()
        ..addRRect(
          RRect.fromRectAndRadius(
            rect,
            Radius.circular((1.5 + pen.design.corners * 5) * unit),
          ),
        );
  }
  if (pen.design.panel == SchedulePanel.glass) {
    if (pen.hasPhoto) {
      canvas
        ..save()
        ..clipPath(shape);
      // The photo behind glass doesn't turn with it.
      if (pen.turned case final turned?) {
        canvas.transform(Matrix4.inverted(turned).storage);
      }
      paintPhoto(canvas, pen, moreBlur: 2.2);
      canvas.restore();
    }
    canvas
      ..drawPath(shape, Paint()..color = pen.panel!)
      ..drawPath(
        shape,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.22 * unit
          ..color = Colors.white.withValues(alpha: pen.isDark ? 0.32 : 0.85),
      );
    return;
  }
  canvas
    ..drawPath(
      shape.shift(Offset(0, 0.7 * unit)),
      Paint()
        ..color = Colors.black.withValues(alpha: 0.22)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, 1.6 * unit),
    )
    ..drawPath(shape, Paint()..color = pen.panel!);
  if (pen.design.panel == SchedulePanel.paper && pen.design.tilt != 0) {
    _tape(canvas, pen, rect.topCenter);
  }
}

/// A strip of paper torn off along its short sides.
Path _receipt(Rect rect, double unit) {
  final teeth = (rect.width / (2.6 * unit)).round();
  final step = rect.width / teeth;
  final deep = 1.1 * unit;
  final path = Path()..moveTo(rect.left, rect.top + deep);
  for (var i = 0; i < teeth; i++) {
    path
      ..lineTo(rect.left + (i + 0.5) * step, rect.top)
      ..lineTo(rect.left + (i + 1) * step, rect.top + deep);
  }
  path.lineTo(rect.right, rect.bottom - deep);
  for (var i = teeth - 1; i >= 0; i--) {
    path
      ..lineTo(rect.left + (i + 0.5) * step, rect.bottom)
      ..lineTo(rect.left + i * step, rect.bottom - deep);
  }
  return path..close();
}

/// A bit of see-through tape holding the paper, over [at].
void _tape(Canvas canvas, SchedulePen pen, Offset at) {
  final rect = Rect.fromCenter(
    center: at,
    width: 17 * pen.unit,
    height: 4.6 * pen.unit,
  );
  pen.keepOff(rect);
  canvas.drawRect(
    rect,
    Paint()
      ..color = Color.lerp(
        pen.accent,
        Colors.white,
        pen.accent.computeLuminance() < 0.3 ? 0.45 : 0.2,
      )!.withValues(alpha: 0.72),
  );
}

/// Draws a bar code [height] high in [rect]'s middle, as receipts have, the
/// same each time for the same schedule. It says nothing.
void paintBars(Canvas canvas, SchedulePen pen, Rect rect) {
  final random = math.Random(pen.schedule.title.length * 31 + 7);
  final paint = Paint()..color = legible(pen.ink, pen.ground);
  var x = rect.left;
  while (x < rect.right) {
    final wide = (0.18 + random.nextInt(4) * 0.16) * pen.unit;
    if (x + wide > rect.right) break;
    canvas.drawRect(Rect.fromLTWH(x, rect.top, wide, rect.height), paint);
    x += wide + (0.25 + random.nextInt(3) * 0.18) * pen.unit;
  }
}
