import 'package:material_ui/material_ui.dart';

import '../../../domain/models/ruler_unit.dart';
import '../view_models/ruler_view_model.dart';
import 'drawing_tool_cards.dart';
import 'drawing_tool_parts.dart';

/// The ruler over the pages. Fingers move it, and two turn it, or its number
/// does. Pens on it draw along its nearest edge, and so do fingers near one.
class RulerOverPages extends DrawingToolOverPages {
  const RulerOverPages({super.key, required this.ruler, required super.around});

  final RulerViewModel ruler;

  @override
  RulerViewModel get tool => ruler;

  @override
  State<RulerOverPages> createState() => _RulerOverPagesState();
}

class _RulerOverPagesState extends DrawingToolState<RulerOverPages> {
  static const _half = RulerViewModel.halfThickness;

  @override
  Set<Object> get felt => {
    if (widget.ruler.degrees % 45 == 0) widget.ruler.degrees,
  };

  /// On its marks.
  @override
  bool drawsAt(Offset at) =>
      _half - (at.dy - _half).abs() < RulerViewModel.marks;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.ruler,
    builder: (context, _) {
      final ruler = widget.ruler;
      final view = around.view;
      final center = ruler.centerIn(view);
      final angle = ruler.angle;
      // Past the view's edges, wherever it is.
      final length = 2 * (view.width + view.height);
      final along = Offset.fromDirection(angle, ToolButton.size / 2 + 4);
      return Stack(
        children: [
          card(
            high: 222,
            child: RulerAngle(
              ruler: ruler,
              unit: around.unit,
              onUnit: around.onUnit,
            ),
          ),
          Positioned.fromRect(
            rect: Rect.fromCenter(
              center: center,
              width: length,
              height: 2 * _half,
            ),
            child: Transform.rotate(
              angle: angle,
              child: body(
                child: CustomPaint(
                  size: Size.infinite,
                  painter: RulerPainter(
                    unit: around.unit,
                    pointSize: around.pointSize,
                    shown: view.width + view.height,
                    style: Theme.of(context).textTheme.labelMedium,
                  ),
                ),
              ),
            ),
          ),
          button(
            center - along,
            tooltip: 'Set the angle',
            // Its middle stays where it is while it turns.
            onPressed: () =>
                toggleCard(Rect.fromCircle(center: center, radius: _half)),
            child: Text(
              '${ruler.degrees}°',
              style: ToolButton.words,
              textScaler: TextScaler.noScaling,
            ),
          ),
          closeButton(center + along, tooltip: 'Put the ruler away'),
        ],
      );
    },
  );
}

/// Draws the ruler, with the page's own centimeters or inches along both
/// edges, counted from its middle.
class RulerPainter extends CustomPainter {
  const RulerPainter({
    required this.unit,
    required this.pointSize,
    required this.shown,
    this.style,
  });

  final RulerUnit unit;

  /// How big a point of the page is, in logical pixels.
  final double pointSize;

  /// How far from its middle it can be seen.
  final double shown;

  /// Of its numbers.
  final TextStyle? style;

  @override
  void paint(Canvas canvas, Size size) {
    final body = Offset.zero & size;
    canvas
      ..drawRect(body, Paint()..color = toolBody)
      ..drawRect(
        body.deflate(0.5),
        Paint()
          ..style = PaintingStyle.stroke
          ..color = toolLine,
      );
    final marks = LengthMarks(unit, pointSize);
    if (!marks.canBeSeen) return;
    final lines = Path();
    for (final mark in marks.upTo(shown)) {
      for (final side in mark.at == 0 ? const [1] : const [1, -1]) {
        final x = size.width / 2 + side * mark.at;
        lines
          ..moveTo(x, 0)
          ..lineTo(x, mark.height)
          ..moveTo(x, size.height)
          ..lineTo(x, size.height - mark.height);
      }
      if (mark.number case final value? when mark.at > 0) {
        final number = toolWords('$value', style, size: 10);
        for (final side in const [1, -1]) {
          final x = size.width / 2 + side * mark.at - number.width / 2;
          number
            ..paint(canvas, Offset(x, 15))
            ..paint(canvas, Offset(x, size.height - 15 - number.height));
        }
        number.dispose();
      }
    }
    canvas.drawPath(
      lines,
      Paint()
        ..style = PaintingStyle.stroke
        ..color = toolInk,
    );
  }

  @override
  bool shouldRepaint(RulerPainter oldDelegate) =>
      oldDelegate.unit != unit ||
      oldDelegate.pointSize != pointSize ||
      oldDelegate.shown != shown ||
      oldDelegate.style != style;
}

/// A mark along the edge of a ruler: how far it is from the first and how far
/// it reaches from the edge, in logical pixels, and the number at it, if any.
typedef LengthMark = ({double at, double height, int? number});

/// The marks of a ruler that measures in [unit], on a page whose points are
/// [pointSize] big: millimeters or sixteenths of an inch, or only as many as
/// can be told apart.
class LengthMarks {
  LengthMarks(RulerUnit unit, double pointSize)
    : _parts = unit.parts,
      _part = pointSize * unit.part;

  /// How many of the smallest marks make a whole one, and how far apart two
  /// are.
  final int _parts;
  final double _part;

  /// How near each other marks can be, and numbers.
  static const _nearest = 4.0;
  static const _nearestNumbers = 26.0;

  bool get canBeSeen => _part > 1e-6 && _part.isFinite;

  Iterable<LengthMark> upTo(double length) sync* {
    // Every whole one, every 5, 10, 50, 100 and so on.
    int wholesFor(double nearest) {
      var (step, times) = (_parts, 5);
      while (step * _part < nearest) {
        step *= times;
        times = times == 5 ? 2 : 5;
      }
      return step;
    }

    final shares = _parts == 16 ? const [1, 2, 4, 8] : const [1, 5];
    final step = shares.firstWhere(
      (step) => step * _part >= _nearest,
      orElse: () => wholesFor(_nearest),
    );
    final numbers = wholesFor(_nearestNumbers);
    for (var at = 0; at * _part <= length; at += step) {
      yield (
        at: at * _part,
        height: _height(at),
        number: at % numbers == 0 ? at ~/ _parts : null,
      );
    }
  }

  double _height(int at) => switch (at.gcd(_parts)) {
    10 || 16 => 14,
    8 => 12,
    5 || 4 => 10,
    2 when _parts == 16 => 8,
    _ => 6,
  };
}
