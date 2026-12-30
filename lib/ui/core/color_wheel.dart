import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

/// A disc of hues around its center, from white in the middle to full color
/// at the edge, shown at [color]'s brightness. Touching or dragging on it
/// picks the hue and saturation there and keeps the brightness.
class ColorWheel extends StatelessWidget {
  const ColorWheel({
    super.key,
    required this.color,
    required this.onChanged,
    this.diameter = 200,
  });

  final HSVColor color;
  final ValueChanged<HSVColor> onChanged;
  final double diameter;

  /// Where [color] sits on a wheel of [radius], from its center. Hue 0 is to
  /// the right and hues go clockwise.
  static Offset offsetOf(HSVColor color, double radius) {
    final angle = color.hue * math.pi / 180;
    return Offset(math.cos(angle), math.sin(angle)) *
        (color.saturation * radius);
  }

  /// [base] with the hue and saturation at [offset] from the center of a
  /// wheel of [radius]. Points past the edge give full saturation.
  static HSVColor colorAt(Offset offset, double radius, HSVColor base) {
    final angle = math.atan2(offset.dy, offset.dx) * 180 / math.pi;
    return base
        .withHue((angle + 360) % 360)
        .withSaturation((offset.distance / radius).clamp(0.0, 1.0));
  }

  @override
  Widget build(BuildContext context) {
    final radius = diameter / 2;
    void pick(Offset position) =>
        onChanged(colorAt(position - Offset(radius, radius), radius, color));
    return Semantics(
      label: 'Color wheel',
      child: RawGestureDetector(
        // Claims touches at once, so dragging on the wheel never scrolls a
        // sheet it's in.
        gestures: {
          EagerGestureRecognizer:
              GestureRecognizerFactoryWithHandlers<EagerGestureRecognizer>(
                EagerGestureRecognizer.new,
                (_) {},
              ),
        },
        child: Listener(
          onPointerDown: (event) => pick(event.localPosition),
          onPointerMove: (event) => pick(event.localPosition),
          child: CustomPaint(
            size: Size.square(diameter),
            painter: _WheelPainter(color),
          ),
        ),
      ),
    );
  }
}

class _WheelPainter extends CustomPainter {
  _WheelPainter(this.color);

  final HSVColor color;

  @override
  void paint(Canvas canvas, Size size) {
    final radius = size.shortestSide / 2;
    final center = size.center(Offset.zero);
    final disc = Rect.fromCircle(center: center, radius: radius);
    canvas
      ..drawCircle(
        center,
        radius,
        Paint()
          ..shader = SweepGradient(
            colors: [
              for (var hue = 0; hue <= 360; hue += 60)
                HSVColor.fromAHSV(1, hue % 360, 1, 1).toColor(),
            ],
          ).createShader(disc),
      )
      // White fading out toward the edge lowers saturation evenly.
      ..drawCircle(
        center,
        radius,
        Paint()
          ..shader = const RadialGradient(
            colors: [Colors.white, Color(0x00FFFFFF)],
          ).createShader(disc),
      );
    if (color.value < 1) {
      canvas.drawCircle(
        center,
        radius,
        Paint()..color = Colors.black.withValues(alpha: 1 - color.value),
      );
    }
    final marker = center + ColorWheel.offsetOf(color, radius);
    canvas
      ..drawCircle(marker, 9, Paint()..color = color.toColor())
      ..drawCircle(
        marker,
        9,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..color = Colors.white,
      )
      ..drawCircle(
        marker,
        10.5,
        Paint()
          ..style = PaintingStyle.stroke
          ..color = Colors.black54,
      );
  }

  @override
  bool shouldRepaint(_WheelPainter oldDelegate) => oldDelegate.color != color;
}
