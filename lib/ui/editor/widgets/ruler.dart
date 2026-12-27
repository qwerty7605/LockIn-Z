import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../view_models/ruler_view_model.dart';
import 'pen_watch.dart';

/// The ruler over the pages. Fingers move it, and two turn it; pens draw
/// through it, along its nearest edge.
class RulerOverPages extends StatefulWidget {
  const RulerOverPages({
    super.key,
    required this.ruler,
    required this.view,
    required this.pointSize,
    required this.onClose,
  });

  final RulerViewModel ruler;

  /// How big the view of the pages is.
  final Size view;

  /// How big a point of the page is now, in logical pixels.
  final double pointSize;
  final VoidCallback onClose;

  @override
  State<RulerOverPages> createState() => _RulerOverPagesState();
}

class _RulerOverPagesState extends State<RulerOverPages> {
  static const _button = 44.0;

  Offset _inView(PointerEvent event) => switch (context.findRenderObject()) {
    final RenderBox view => view.globalToLocal(event.position),
    _ => event.position,
  };

  void _onDown(PointerDownEvent event) {
    if (PenWatch.isPen(event)) return;
    widget.ruler.down(event.pointer, _inView(event));
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.ruler,
    builder: (context, _) {
      final ruler = widget.ruler;
      final view = widget.view;
      final center = ruler.centerIn(view);
      final angle = ruler.angle;
      // Past the view's edges, wherever it is.
      final length = 2 * (view.width + view.height);
      final along = Offset.fromDirection(angle, _button / 2 + 4);
      return Stack(
        children: [
          Positioned(
            left: center.dx - length / 2,
            top: center.dy - RulerViewModel.halfThickness,
            width: length,
            height: 2 * RulerViewModel.halfThickness,
            child: Transform.rotate(
              angle: angle,
              child: Listener(
                // Pens reach the page under it too.
                behavior: HitTestBehavior.translucent,
                onPointerDown: _onDown,
                onPointerMove: (event) =>
                    ruler.move(event.pointer, _inView(event)),
                onPointerUp: (event) => ruler.up(event.pointer),
                onPointerCancel: (event) => ruler.up(event.pointer),
                child: IgnorePointer(
                  child: RepaintBoundary(
                    child: CustomPaint(
                      size: Size.infinite,
                      painter: RulerPainter(
                        pointSize: widget.pointSize,
                        shown: view.width + view.height,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          _roundButton(
            center - along,
            tooltip: 'Turn the ruler',
            onPressed: ruler.turnOn,
            child: Text(
              '${ruler.degrees}°',
              style: const TextStyle(
                color: _ink,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
              textScaler: TextScaler.noScaling,
            ),
          ),
          _roundButton(
            center + along,
            tooltip: 'Put the ruler away',
            onPressed: widget.onClose,
            child: const Icon(LucideIcons.x, size: 18, color: _ink),
          ),
        ],
      );
    },
  );

  Widget _roundButton(
    Offset at, {
    required String tooltip,
    required VoidCallback onPressed,
    required Widget child,
  }) => Positioned(
    left: at.dx - _button / 2,
    top: at.dy - _button / 2,
    width: _button,
    height: _button,
    // Dragging by a button moves the ruler too.
    child: Listener(
      onPointerDown: _onDown,
      onPointerMove: (event) =>
          widget.ruler.move(event.pointer, _inView(event)),
      onPointerUp: (event) => widget.ruler.up(event.pointer),
      onPointerCancel: (event) => widget.ruler.up(event.pointer),
      child: Tooltip(
        message: tooltip,
        child: Material(
          color: Colors.white,
          shape: const CircleBorder(side: BorderSide(color: _line)),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onPressed,
            child: Center(child: child),
          ),
        ),
      ),
    ),
  );
}

// A ruler is a ruler, in the dark look too.
const _ink = Color(0xFF2B2B30);
const _line = Color(0xFF8A8A92);

/// Draws the ruler, with the page's own centimeters along both edges,
/// counted from its middle.
class RulerPainter extends CustomPainter {
  const RulerPainter({required this.pointSize, required this.shown});

  /// How big a point of the page is, in logical pixels.
  final double pointSize;

  /// How far from its middle it can be seen.
  final double shown;

  static const _pointsPerMillimeter = 72 / 25.4;

  @override
  void paint(Canvas canvas, Size size) {
    final body = Offset.zero & size;
    canvas
      ..drawRect(body, Paint()..color = const Color(0xD9F4F4F6))
      ..drawRect(
        body.deflate(0.5),
        Paint()
          ..style = PaintingStyle.stroke
          ..color = _line,
      );
    final millimeter = pointSize * _pointsPerMillimeter;
    if (millimeter <= 0 || !millimeter.isFinite) return;
    // Only as many marks as can be told apart.
    final step = [
      1,
      5,
      10,
      50,
      100,
    ].firstWhere((step) => step * millimeter >= 4, orElse: () => 500);
    final numbers = [
      10,
      50,
      100,
    ].firstWhere((step) => step * millimeter >= 26, orElse: () => 500);
    final marks = Path();
    final last = (shown / millimeter).ceil();
    for (var at = 0; at <= last; at += step) {
      final height = at % 10 == 0 ? 14.0 : (at % 5 == 0 ? 10.0 : 6.0);
      for (final side in at == 0 ? const [1] : const [1, -1]) {
        final x = size.width / 2 + side * at * millimeter;
        marks
          ..moveTo(x, 0)
          ..lineTo(x, height)
          ..moveTo(x, size.height)
          ..lineTo(x, size.height - height);
      }
      if (at % numbers == 0 && at > 0) {
        final number = TextPainter(
          text: TextSpan(
            text: '${at ~/ 10}',
            style: const TextStyle(color: _ink, fontSize: 10, height: 1),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        for (final side in const [1, -1]) {
          final x = size.width / 2 + side * at * millimeter - number.width / 2;
          number
            ..paint(canvas, Offset(x, 16))
            ..paint(canvas, Offset(x, size.height - 16 - number.height));
        }
        number.dispose();
      }
    }
    canvas.drawPath(
      marks,
      Paint()
        ..style = PaintingStyle.stroke
        ..color = _ink,
    );
  }

  @override
  bool shouldRepaint(RulerPainter oldDelegate) =>
      oldDelegate.pointSize != pointSize || oldDelegate.shown != shown;
}
