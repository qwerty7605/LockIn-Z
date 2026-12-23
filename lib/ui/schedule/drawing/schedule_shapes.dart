import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

// Shapes for backgrounds and small drawings, each [size] across with its
// middle at the origin unless it says otherwise.

Path heart(double size) {
  final s = size / 2;
  return Path()
    ..moveTo(0, s * 0.92)
    ..cubicTo(-s * 1.5, -s * 0.1, -s * 0.9, -s * 1.15, 0, -s * 0.42)
    ..cubicTo(s * 0.9, -s * 1.15, s * 1.5, -s * 0.1, 0, s * 0.92)
    ..close();
}

/// A star with [points] points, the inner corners at [inner] of its radius.
Path star(double size, {int points = 5, double inner = 0.45}) {
  final path = Path();
  for (var i = 0; i < points * 2; i++) {
    final angle = -math.pi / 2 + i * math.pi / points;
    final radius = size / 2 * (i.isEven ? 1 : inner);
    final at = Offset(math.cos(angle) * radius, math.sin(angle) * radius);
    i == 0 ? path.moveTo(at.dx, at.dy) : path.lineTo(at.dx, at.dy);
  }
  return path..close();
}

/// A star of light, with four thin points.
Path sparkle(double size) {
  final s = size / 2;
  final w = s * 0.12;
  return Path()
    ..moveTo(0, -s)
    ..quadraticBezierTo(w, -w, s, 0)
    ..quadraticBezierTo(w, w, 0, s)
    ..quadraticBezierTo(-w, w, -s, 0)
    ..quadraticBezierTo(-w, -w, 0, -s)
    ..close();
}

/// A flower of five notched petals, as cherry trees have.
Path blossom(double size) {
  final r = size / 2;
  var path = Path();
  for (var i = 0; i < 5; i++) {
    final petal = Path()
      ..moveTo(0, 0)
      ..cubicTo(-r * 0.62, -r * 0.4, -r * 0.42, -r * 0.98, -r * 0.14, -r)
      ..lineTo(0, -r * 0.84)
      ..lineTo(r * 0.14, -r)
      ..cubicTo(r * 0.42, -r * 0.98, r * 0.62, -r * 0.4, 0, 0)
      ..close();
    path.addPath(
      petal,
      Offset.zero,
      matrix4: Matrix4.rotationZ(i * 2 * math.pi / 5).storage,
    );
  }
  return path;
}

/// A cloud [width] wide, its flat bottom's left end at the origin.
Path cloud(double width) {
  final w = width;
  return Path()
    ..addRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(0, -w * 0.2, w, w * 0.2),
        Radius.circular(w * 0.1),
      ),
    )
    ..addOval(
      Rect.fromCircle(center: Offset(w * 0.3, -w * 0.21), radius: w * 0.15),
    )
    ..addOval(
      Rect.fromCircle(center: Offset(w * 0.53, -w * 0.27), radius: w * 0.2),
    )
    ..addOval(
      Rect.fromCircle(center: Offset(w * 0.76, -w * 0.18), radius: w * 0.13),
    );
}

/// A leaf from the origin to [length] along the x-axis.
Path leaf(double length, {double width = 0.42}) => Path()
  ..quadraticBezierTo(length * 0.4, -length * width, length, 0)
  ..quadraticBezierTo(length * 0.4, length * width, 0, 0)
  ..close();

/// Draws a branch with leaves on both sides, from the origin to [length]
/// along the x-axis.
void paintBranch(Canvas canvas, double length, Color color) {
  final fill = Paint()..color = color;
  canvas.drawPath(
    Path()..quadraticBezierTo(length * 0.5, -length * 0.08, length, 0),
    Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = length * 0.014,
  );
  const pairs = 6;
  for (var i = 1; i <= pairs; i++) {
    final along = i / (pairs + 0.6);
    final at = Offset(length * along, -length * 0.16 * along * (1 - along));
    final size = length * (0.34 - 0.2 * along);
    for (final side in const [-1, 1]) {
      canvas
        ..save()
        ..translate(at.dx, at.dy)
        ..rotate(side * (0.95 - 0.25 * along))
        ..drawPath(leaf(size), fill)
        ..restore();
    }
  }
  canvas
    ..save()
    ..translate(length * 0.97, 0)
    ..drawPath(leaf(length * 0.16), fill)
    ..restore();
}
