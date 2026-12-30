import 'dart:math' as math;

import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../ink/guide.dart';
import '../ink/protractor_on_page.dart';
import '../ink/rail.dart';
import '../view_models/protractor_view_model.dart';
import 'drawing_tool_cards.dart';
import 'drawing_tool_parts.dart';

const _degree = math.pi / 180;

/// The protractor over the pages. Fingers move it, and two turn it, or the
/// button on its left does. Its arm swings to any whole degree, to measure an
/// angle or to draw one: lines run along the arm and along the base line.
class ProtractorOverPages extends DrawingToolOverPages {
  const ProtractorOverPages({
    super.key,
    required this.protractor,
    required super.around,
  });

  final ProtractorViewModel protractor;

  @override
  ProtractorViewModel get tool => protractor;

  @override
  State<ProtractorOverPages> createState() => _ProtractorOverPagesState();
}

class _ProtractorOverPagesState extends DrawingToolState<ProtractorOverPages> {
  /// How near its lines a finger draws along them.
  static const _nearLine = 14.0;

  ProtractorViewModel get _tool => widget.protractor;

  /// Which card is open: the one of the arm, or of the whole protractor.
  bool _cardTurns = false;

  @override
  Set<Object> get felt => {
    if (_tool.degrees % 45 == 0) ('turned', _tool.degrees),
    if (_tool.arm % 15 == 0) ('arm', _tool.arm),
  };

  /// It as it is with its corner in the middle of nowhere, to ask about places
  /// on it.
  ProtractorOnPage get _shape => ProtractorOnPage(
    place: const ToolPlace(middle: Offset.zero, pixel: 1),
    radius: _tool.radius,
    strip: ProtractorViewModel.strip,
    arm: _tool.arm,
  );

  /// Where a place in its box is from its corner.
  Offset _fromCorner(Offset at) => at - Offset(_tool.radius, _tool.radius);

  @override
  bool drawsAt(Offset at) =>
      nearestRail(_shape, _fromCorner(at)).$2 <= _nearLine;

  void _onBody(PointerDownEvent event) {
    // Its box is bigger than it is.
    if (_shape.depthAt(_fromCorner(event.localPosition)) > 0) onBody(event);
  }

  /// Opens the card that its button at [button] is for, also when that takes
  /// the place of the other one, or closes it.
  void _toggleCard(Offset button, {required bool turns}) {
    final place = ToolPlace(
      middle: _tool.centerIn(around.view),
      pixel: 1,
      angle: _tool.angle,
    );
    final radius = _tool.radius;
    final free = Rect.fromCircle(center: button, radius: ToolButton.size / 2);
    var all = free;
    for (final at in [
      Offset(-radius, ProtractorViewModel.strip),
      Offset(radius, ProtractorViewModel.strip),
      for (var degrees = 0; degrees <= 180; degrees += 15)
        Offset.fromDirection(-degrees * _degree, radius),
    ]) {
      all = all.expandToInclude(place.onPage(at) & Size.zero);
    }
    final isOther = cardIsOpen && _cardTurns != turns;
    setState(() => _cardTurns = turns);
    isOther ? openCard(all, free: free) : toggleCard(all, free: free);
  }

  /// What the handles started from.
  Offset _from = Offset.zero;
  double _fromAngle = 0;

  /// A handle that's at [at] is dragged, whose way from the corner is at
  /// [degrees] now.
  void _start(Offset at, int degrees) {
    _from = at - _tool.centerIn(around.view);
    _fromAngle = -degrees * _degree;
  }

  /// To how many degrees a handle gets when it's dragged [by] so far.
  int _degreesAt(Offset by) {
    final to = _from + by;
    if (to == Offset.zero) return (-_fromAngle / _degree).round();
    final turned = to.direction - _from.direction;
    return (-(_fromAngle + turned) / _degree).round();
  }

  /// The arm stops at both ends, on the side it's nearest to.
  void _swing(Offset by) {
    final degrees = _degreesAt(by) % 360;
    _tool.moveArm(degrees <= 270 ? degrees : 0);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _tool,
    builder: (context, _) {
      final view = around.view;
      final corner = _tool.centerIn(view);
      final radius = _tool.radius;
      const strip = ProtractorViewModel.strip;
      final place = ToolPlace(middle: corner, pixel: 1, angle: _tool.angle);
      final armEnd = place.onPage(
        Offset.fromDirection(
          -_tool.arm * _degree,
          radius + ProtractorViewModel.armEnd - ToolButton.size / 2,
        ),
      );
      final aside = radius - ToolButton.size / 2 - 8;
      final turn = place.onPage(Offset(-aside, strip / 2));
      return Stack(
        children: [
          card(
            high: 166,
            child: _cardTurns
                ? ProtractorTurn(protractor: _tool)
                : ProtractorArm(protractor: _tool),
          ),
          Positioned.fromRect(
            rect: Rect.fromLTWH(
              corner.dx - radius,
              corner.dy - radius,
              2 * radius,
              radius + strip,
            ),
            child: Transform.rotate(
              angle: _tool.angle,
              // Round its corner.
              alignment: Alignment(0, 2 * radius / (radius + strip) - 1),
              child: body(
                onDown: _onBody,
                child: CustomPaint(
                  size: Size.infinite,
                  painter: ProtractorPainter(
                    radius: radius,
                    arm: _tool.arm,
                    angle: _tool.angle,
                    color: Theme.of(context).colorScheme.primary,
                    style: Theme.of(context).textTheme.labelMedium,
                  ),
                ),
              ),
            ),
          ),
          _handle(
            turn,
            tooltip: 'Turn the protractor',
            degrees: _tool.degrees,
            onPressed: () => _toggleCard(turn, turns: true),
            onStart: () => _start(turn, _tool.degrees),
            onDragged: (by) => _tool.turnTo(_degreesAt(by)),
            child: const Icon(LucideIcons.rotateCw, size: 18, color: toolInk),
          ),
          closeButton(
            place.onPage(Offset(aside, strip / 2)),
            tooltip: 'Put the protractor away',
          ),
          _handle(
            armEnd,
            tooltip: 'Set the angle',
            degrees: _tool.arm,
            onPressed: () => _toggleCard(armEnd, turns: false),
            onStart: () => _start(armEnd, _tool.arm),
            onDragged: _swing,
            // The ways it goes.
            child: Transform.rotate(
              angle: _tool.angle + (90 - _tool.arm) * _degree,
              child: const Icon(
                LucideIcons.moveHorizontal,
                size: 18,
                color: toolInk,
              ),
            ),
          ),
        ],
      );
    },
  );

  Widget _handle(
    Offset at, {
    required String tooltip,
    required int degrees,
    required VoidCallback onPressed,
    required VoidCallback onStart,
    required ValueChanged<Offset> onDragged,
    required Widget child,
  }) => Positioned.fromRect(
    rect: Rect.fromCircle(center: at, radius: ToolButton.size / 2),
    child: keepsCard(
      child: ToolHandle(
        tool: _tool,
        isHand: isHand,
        tooltip: tooltip,
        value: spokenDegrees(degrees),
        onPressed: onPressed,
        onStart: onStart,
        onDragged: onDragged,
        child: child,
      ),
    ),
  );
}

/// Draws the protractor in the box around it: its scale, what can be seen
/// through, its arm, and how many degrees there are on both sides of that.
class ProtractorPainter extends CustomPainter {
  const ProtractorPainter({
    required this.radius,
    required this.arm,
    required this.angle,
    required this.color,
    this.style,
  });

  final double radius;
  final int arm;

  /// How far it's turned, in radians: the numbers of the angles stay upright.
  final double angle;

  /// The arm's.
  final Color color;

  /// Of its numbers.
  final TextStyle? style;

  /// How wide its scale is.
  static const _scale = 40.0;

  /// In the middle, where what's on the page has to be seen.
  static const _clear = Color(0x66F4F4F6);

  /// The least angle that has room for its number.
  static const _roomy = 24;

  /// Round the corner, which stays free to see.
  static const _corner = 8.0;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.translate(radius, radius);
    final strip = size.height - radius;
    final outline = Path()
      ..moveTo(-radius, 0)
      ..arcToPoint(Offset(radius, 0), radius: Radius.circular(radius))
      ..lineTo(radius, strip)
      ..lineTo(-radius, strip)
      ..close();
    final inner = radius - _scale;
    final window = Path()
      ..moveTo(-inner, 0)
      ..arcToPoint(Offset(inner, 0), radius: Radius.circular(inner))
      ..close();
    canvas
      ..drawPath(
        Path.combine(PathOperation.difference, outline, window),
        Paint()..color = toolBody,
      )
      ..drawPath(window, Paint()..color = _clear)
      ..drawPath(
        outline,
        Paint()
          ..style = PaintingStyle.stroke
          ..color = toolLine,
      );
    _paintScale(canvas);
    final line = Paint()..color = toolInk;
    _paintGroove(canvas, 0, radius, line);
    _paintGroove(canvas, math.pi, radius, line);
    _paintAngle(canvas, arm, from: 0);
    _paintAngle(canvas, 180 - arm, from: arm);
    line
      ..color = color
      ..strokeWidth = 1.5;
    _paintGroove(canvas, -arm * _degree, radius + 4, line);
    canvas.drawCircle(Offset.zero, _corner, line..style = PaintingStyle.stroke);
  }

  /// Two lines with room between them, from the corner in [direction].
  static void _paintGroove(
    Canvas canvas,
    double direction,
    double length,
    Paint line,
  ) {
    canvas
      ..save()
      ..rotate(direction);
    for (final side in const [-toolGroove, toolGroove]) {
      canvas.drawLine(Offset(_corner, side), Offset(length, side), line);
    }
    canvas.restore();
  }

  void _paintScale(Canvas canvas) {
    final lines = Path();
    // Each degree, where they can be told apart.
    final step = radius * _degree >= 3 ? 1 : 5;
    // Its first and last are the base line.
    for (var degrees = step; degrees < 180; degrees += step) {
      final way = Offset.fromDirection(-degrees * _degree);
      final length = degrees % 10 == 0
          ? 14
          : degrees % 5 == 0
          ? 10
          : 6;
      final (from, to) = (way * radius, way * (radius - length));
      lines
        ..moveTo(from.dx, from.dy)
        ..lineTo(to.dx, to.dy);
    }
    canvas.drawPath(
      lines,
      Paint()
        ..style = PaintingStyle.stroke
        ..color = toolInk,
    );
    final at = radius - 24;
    final every = at * 10 * _degree >= 26 ? 10 : 30;
    for (var degrees = 0; degrees <= 180; degrees += every) {
      final number = toolWords('$degrees', style, size: 10);
      // The first and last stand on the base line.
      final room = (number.width / 2 + toolGroove + 2) / at;
      canvas
        ..save()
        ..rotate(
          math.pi / 2 -
              (degrees * _degree).clamp(room, math.pi - room).toDouble(),
        );
      number
        ..paint(canvas, Offset(-number.width / 2, -at - number.height / 2))
        ..dispose();
      canvas.restore();
    }
  }

  /// How many [degrees] there are on one side of the arm, counted [from]
  /// there: in the angle, or under the base line if that's too narrow.
  void _paintAngle(Canvas canvas, int degrees, {required int from}) {
    final far = ((radius - _scale) * 0.6).clamp(30.0, 72.0);
    final at = degrees >= _roomy
        ? Offset.fromDirection(-(from + degrees / 2) * _degree, far)
        : Offset(from == 0 ? far : -far, 14);
    final number = toolWords(
      '$degrees°',
      style,
      size: 14,
      weight: FontWeight.w600,
    );
    canvas
      ..save()
      ..translate(at.dx, at.dy)
      ..rotate(-angle)
      ..drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset.zero,
            width: number.width + 10,
            height: number.height + 2,
          ),
          const Radius.circular(8),
        ),
        Paint()..color = const Color(0xD9FFFFFF),
      );
    number
      ..paint(canvas, Offset(-number.width / 2, -number.height / 2))
      ..dispose();
    canvas.restore();
  }

  @override
  bool shouldRepaint(ProtractorPainter old) =>
      old.radius != radius ||
      old.arm != arm ||
      old.angle != angle ||
      old.color != color ||
      old.style != style;
}
