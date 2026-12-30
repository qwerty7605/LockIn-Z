import 'dart:math' as math;

import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../domain/models/ruler_unit.dart';
import '../view_models/compass_view_model.dart';
import 'drawing_tool_cards.dart';
import 'drawing_tool_parts.dart';
import 'pen_watch.dart';

/// The compass over the pages: the circle it draws, its needle in the middle,
/// which moves it, and at the end of its arm a button that opens it further.
/// Lines near the circle run along it.
class CompassOverPages extends DrawingToolOverPages {
  const CompassOverPages({
    super.key,
    required this.compass,
    required super.around,
  });

  final CompassViewModel compass;

  @override
  CompassViewModel get tool => compass;

  @override
  State<CompassOverPages> createState() => _CompassOverPagesState();
}

class _CompassOverPagesState extends DrawingToolState<CompassOverPages> {
  /// How near its needle a finger or a pen moves it.
  static const _needle = 24.0;
  static const _needleForPen = 14.0;

  /// Between the circle and the buttons, and between those.
  static const _gap = 8.0;

  CompassViewModel get _tool => widget.compass;

  @override
  Set<Object> get felt => {
    if (_tool.opening % _tool.unit.parts == 0) _tool.opening,
  };

  /// How wide the button with its radius is: enough for the longest there is.
  double get _radiusWidth => _tool.unit == RulerUnit.inches ? 92 : 76;

  Size get _buttons =>
      Size(_radiusWidth + _gap + ToolButton.size, ToolButton.size);

  /// How big its circle is on the screen.
  double get _onScreen => _tool.radius * around.pointSize;

  /// How far the middle of the buttons is from the circle, [toward] there.
  double _clear(double toward) =>
      _gap +
      math.cos(toward).abs() * _buttons.width / 2 +
      math.sin(toward).abs() * _buttons.height / 2;

  /// The way its arm is shown: as it was put, or the nearest to that where
  /// its buttons leave the needle free, such as in a corner of the view.
  double get _toward {
    final needle = Rect.fromCircle(
      center: _tool.centerIn(around.view),
      radius: _needle,
    );
    for (var turn = 0; turn <= 12; turn++) {
      for (final side in const [1, -1]) {
        final toward = _tool.direction + side * turn * math.pi / 12;
        if (!_buttonsAt(toward).overlaps(needle)) return toward;
      }
    }
    return _tool.direction;
  }

  /// Where the buttons are with the arm that way: at its end, or as near to
  /// that as the view has room for.
  Rect _buttonsAt(double toward) {
    final view = around.view;
    final end = math.max(_onScreen, _needle - _gap);
    final at =
        _tool.centerIn(view) +
        Offset.fromDirection(toward, end + _clear(toward));
    double within(double at, double size, double room) {
      final least = size / 2 + 4;
      return at.clamp(least, math.max(least, room - least));
    }

    return Rect.fromCenter(
      center: Offset(
        within(at.dx, _buttons.width, view.width),
        within(at.dy, _buttons.height, view.height),
      ),
      width: _buttons.width,
      height: _buttons.height,
    );
  }

  void _toggleCard() {
    final buttons = _buttonsAt(_toward);
    final circle = Rect.fromCircle(
      center: _tool.centerIn(around.view),
      radius: _onScreen,
    );
    toggleCard(circle.expandToInclude(buttons), free: buttons);
  }

  /// Where the button was from the needle before it was dragged, how far the
  /// compass was open, and which way its arm was.
  Offset _from = Offset.zero;
  double _fromRadius = 0;
  double _fromDirection = 0;

  void _start() {
    _fromDirection = _toward;
    _fromRadius = _onScreen;
    _from = _buttonsAt(_fromDirection).center - _tool.centerIn(around.view);
  }

  void _drag(Offset by) {
    final to = _from + by;
    if (to == Offset.zero || _from == Offset.zero) return;
    final (was, now) = (_from.direction, to.direction);
    final further = to.distance - _clear(now) - (_from.distance - _clear(was));
    _tool.open(
      ((_fromRadius + further) / around.pointSize / _tool.unit.part).round(),
      direction: _fromDirection + now - was,
    );
  }

  void _onNeedle(PointerDownEvent event) {
    final isPen = PenWatch.isPen(event);
    if (isHand(event)) return;
    final at = inView(event);
    final away = (at - _tool.centerIn(around.view)).distance;
    if (away > (isPen ? _needleForPen : _needle)) return;
    _tool.down(event.pointer, at, event.timeStamp, isPen: isPen);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _tool,
    builder: (context, _) {
      _tool.pointSize = around.pointSize;
      final center = _tool.centerIn(around.view);
      final toward = _toward;
      return Stack(
        children: [
          card(
            high: 166,
            child: CompassOpening(compass: _tool, onUnit: around.onUnit),
          ),
          Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(
                painter: CompassPainter(
                  center: center,
                  radius: _onScreen,
                  direction: toward,
                  color: Theme.of(context).colorScheme.primary,
                ),
              ),
            ),
          ),
          Positioned.fromRect(
            rect: Rect.fromCircle(center: center, radius: _needle),
            child: body(onDown: _onNeedle, child: const SizedBox.expand()),
          ),
          Positioned.fromRect(
            rect: _buttonsAt(toward),
            child: Row(
              spacing: _gap,
              children: [
                SizedBox(
                  width: _radiusWidth,
                  height: ToolButton.size,
                  child: keepsCard(
                    child: ToolHandle(
                      tool: _tool,
                      isHand: isHand,
                      tooltip: 'Set the radius',
                      onPressed: _toggleCard,
                      onStart: _start,
                      onDragged: _drag,
                      child: Text(
                        _tool.unit.lengthOf(_tool.radius),
                        style: ToolButton.words,
                        textScaler: TextScaler.noScaling,
                        maxLines: 1,
                      ),
                    ),
                  ),
                ),
                SizedBox.square(
                  dimension: ToolButton.size,
                  child: keepsCard(
                    child: ToolButton(
                      tooltip: 'Put the compass away',
                      onPressed: around.onClose,
                      child: const Icon(
                        LucideIcons.x,
                        size: 18,
                        color: toolInk,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      );
    },
  );
}

/// Draws the compass: its circle, its arm and its needle, which stand out from
/// light and dark pages alike.
class CompassPainter extends CustomPainter {
  const CompassPainter({
    required this.center,
    required this.radius,
    required this.direction,
    required this.color,
  });

  final Offset center;
  final double radius;
  final double direction;
  final Color color;

  /// Round the needle, which is where the lines in it cross.
  static const _needle = 8.0;

  @override
  void paint(Canvas canvas, Size size) {
    final way = Offset.fromDirection(direction);
    final lines = Path();
    for (final round in [radius - toolGroove, radius + toolGroove, _needle]) {
      lines.addOval(
        Rect.fromCircle(center: center, radius: math.max(1, round)),
      );
    }
    for (final (from, to) in [
      (way * _needle, way * (radius - toolGroove)),
      (const Offset(-_needle, 0), const Offset(_needle, 0)),
      (const Offset(0, -_needle), const Offset(0, _needle)),
    ]) {
      final (start, end) = (center + from, center + to);
      lines
        ..moveTo(start.dx, start.dy)
        ..lineTo(end.dx, end.dy);
    }
    canvas
      ..drawPath(
        lines,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..color = const Color(0x80FFFFFF),
      )
      ..drawPath(
        lines,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = color,
      );
  }

  @override
  bool shouldRepaint(CompassPainter old) =>
      old.center != center ||
      old.radius != radius ||
      old.direction != direction ||
      old.color != color;
}
