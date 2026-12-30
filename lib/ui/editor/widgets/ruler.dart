import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../domain/models/ruler_unit.dart';
import '../view_models/ruler_view_model.dart';
import 'options_card.dart';
import 'pen_watch.dart';
import 'ruler_angle.dart';

/// The ruler over the pages. Fingers move it, and two turn it, or its number
/// does. Pens on it draw along its nearest edge, and so do fingers near one.
class RulerOverPages extends StatefulWidget {
  const RulerOverPages({
    super.key,
    required this.ruler,
    required this.view,
    required this.pointSize,
    required this.pens,
    required this.fingersDraw,
    required this.isDrawnAlong,
    required this.stopFinger,
    required this.unit,
    required this.onUnit,
    required this.onAngleOpen,
    required this.onClose,
  });

  final RulerViewModel ruler;

  /// How big the view of the pages is.
  final Size view;

  /// How big a point of the page is now, in logical pixels.
  final double pointSize;
  final PenWatch pens;
  final bool fingersDraw;

  /// Whether something is drawn beside it now.
  final ValueGetter<bool> isDrawnAlong;

  /// Stops what a finger draws.
  final VoidCallback stopFinger;

  /// What it measures in, which the card that sets its angle changes too.
  final RulerUnit unit;
  final ValueChanged<RulerUnit> onUnit;

  /// Called as the card that sets its angle opens and closes.
  final ValueChanged<bool> onAngleOpen;
  final VoidCallback onClose;

  @override
  State<RulerOverPages> createState() => _RulerOverPagesState();
}

class _RulerOverPagesState extends State<RulerOverPages> {
  static const _button = 44.0;

  final _angle = MenuController();
  bool _angleOpen = false;
  late int _degrees = widget.ruler.degrees;

  @override
  void initState() {
    super.initState();
    widget.ruler.addListener(_feel);
  }

  @override
  void didUpdateWidget(RulerOverPages oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.ruler == widget.ruler) return;
    oldWidget.ruler.removeListener(_feel);
    widget.ruler.addListener(_feel);
  }

  @override
  void dispose() {
    widget.ruler.removeListener(_feel);
    if (_angleOpen) widget.onAngleOpen(false);
    super.dispose();
  }

  /// Level, upright and halfway can be felt, so they're found without
  /// looking.
  void _feel() {
    final degrees = widget.ruler.degrees;
    if (degrees == _degrees) return;
    _degrees = degrees;
    if (degrees % 45 == 0) unawaited(HapticFeedback.selectionClick());
  }

  void _angleOpened(bool open) {
    _angleOpen = open;
    widget.onAngleOpen(open);
  }

  /// Where the card with its angle goes, for a ruler with its middle at
  /// [center]: beside it where there's no room over or under it, as on a
  /// phone held sideways.
  ToolOptionsSide _angleSide(Offset center) {
    // What the card needs, from the ruler's middle.
    const high = 296;
    const wide = 320;
    final Size(:width, :height) = widget.view;
    final (toLeft, toRight) = (center.dx, width - center.dx);
    if (math.max(center.dy, height - center.dy) >= high ||
        math.max(toLeft, toRight) < wide) {
      return ToolOptionsSide.below;
    }
    return toLeft <= toRight ? ToolOptionsSide.right : ToolOptionsSide.left;
  }

  Offset _inView(PointerEvent event) => switch (context.findRenderObject()) {
    final RenderBox view => view.globalToLocal(event.position),
    _ => event.position,
  };

  void _onDown(PointerDownEvent event) {
    // A hand that rests by its pen doesn't move it.
    if (PenWatch.isPen(event) || widget.pens.restsAt(event.timeStamp)) return;
    widget.ruler.down(event.pointer, _inView(event), event.timeStamp);
  }

  /// The finger that came down on its marks, to draw along them.
  PointerDownEvent? _onMarks;

  /// How soon after each other two fingers come down to turn it.
  static const _together = Duration(milliseconds: 300);

  /// A touch on the ruler itself, whose buttons take theirs.
  void _onBodyDown(PointerDownEvent event) {
    if (PenWatch.isPen(event)) return;
    final first = _onMarks;
    _onMarks = null;
    if (first != null && event.timeStamp - first.timeStamp < _together) {
      widget.stopFinger();
      _onDown(first);
    }
    final fromEdge =
        RulerViewModel.halfThickness -
        (event.localPosition.dy - RulerViewModel.halfThickness).abs();
    if (widget.fingersDraw &&
        !widget.ruler.isHeld &&
        fromEdge < RulerViewModel.marks) {
      _onMarks = event;
      return;
    }
    _onDown(event);
  }

  void _onMove(PointerMoveEvent event) => widget.ruler.move(
    event.pointer,
    _inView(event),
    event.timeStamp,
    still: widget.isDrawnAlong(),
  );

  void _onGone(PointerEvent event) {
    if (event.pointer == _onMarks?.pointer) _onMarks = null;
    widget.ruler.up(event.pointer, event.timeStamp);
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
          // The card that sets its angle opens beside its middle, which stays
          // where it is while it turns.
          Positioned.fromRect(
            rect: Rect.fromCircle(
              center: center,
              radius: RulerViewModel.halfThickness,
            ),
            child: RawMenuAnchor(
              controller: _angle,
              onOpen: () => _angleOpened(true),
              onClose: () => _angleOpened(false),
              overlayBuilder: (context, menu) => OptionsCard(
                menu: menu,
                side: _angleSide(center),
                onClose: _angle.close,
                child: RulerAngle(
                  ruler: ruler,
                  unit: widget.unit,
                  onUnit: widget.onUnit,
                ),
              ),
            ),
          ),
          Positioned(
            left: center.dx - length / 2,
            top: center.dy - RulerViewModel.halfThickness,
            width: length,
            height: 2 * RulerViewModel.halfThickness,
            child: Transform.rotate(
              angle: angle,
              // It can be moved while the card is open.
              child: TapRegion(
                groupId: _angle,
                behavior: HitTestBehavior.translucent,
                child: Listener(
                  // Pens reach the page under it too.
                  behavior: HitTestBehavior.translucent,
                  onPointerDown: _onBodyDown,
                  onPointerMove: _onMove,
                  onPointerUp: _onGone,
                  onPointerCancel: _onGone,
                  child: IgnorePointer(
                    child: RepaintBoundary(
                      child: CustomPaint(
                        size: Size.infinite,
                        painter: RulerPainter(
                          unit: widget.unit,
                          pointSize: widget.pointSize,
                          shown: view.width + view.height,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          _roundButton(
            center - along,
            tooltip: 'Set the angle',
            onPressed: () => _angle.isOpen ? _angle.close() : _angle.open(),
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
    child: TapRegion(
      groupId: _angle,
      child: Listener(
        onPointerDown: _onDown,
        onPointerMove: _onMove,
        onPointerUp: _onGone,
        onPointerCancel: _onGone,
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
    ),
  );
}

// A ruler is a ruler, in the dark look too.
const _ink = Color(0xFF2B2B30);
const _line = Color(0xFF8A8A92);

/// Draws the ruler, with the page's own centimeters or inches along both
/// edges, counted from its middle.
class RulerPainter extends CustomPainter {
  const RulerPainter({
    required this.unit,
    required this.pointSize,
    required this.shown,
  });

  final RulerUnit unit;

  /// How big a point of the page is, in logical pixels.
  final double pointSize;

  /// How far from its middle it can be seen.
  final double shown;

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
        final number = TextPainter(
          text: TextSpan(
            text: '$value',
            style: const TextStyle(color: _ink, fontSize: 10, height: 1),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        for (final side in const [1, -1]) {
          final x = size.width / 2 + side * mark.at - number.width / 2;
          number
            ..paint(canvas, Offset(x, 16))
            ..paint(canvas, Offset(x, size.height - 16 - number.height));
        }
        number.dispose();
      }
    }
    canvas.drawPath(
      lines,
      Paint()
        ..style = PaintingStyle.stroke
        ..color = _ink,
    );
  }

  @override
  bool shouldRepaint(RulerPainter oldDelegate) =>
      oldDelegate.unit != unit ||
      oldDelegate.pointSize != pointSize ||
      oldDelegate.shown != shown;
}

/// A mark along the edge of a ruler: how far it is from the first and how far
/// it reaches from the edge, in logical pixels, and the number at it, if any.
typedef LengthMark = ({double at, double height, int? number});

/// The marks of a ruler that measures in [unit], on a page whose points are
/// [pointSize] big: millimeters or sixteenths of an inch, or only as many as
/// can be told apart.
class LengthMarks {
  LengthMarks(RulerUnit unit, double pointSize)
    : _parts = unit == RulerUnit.inches ? 16 : 10,
      _part =
          pointSize *
          (unit == RulerUnit.inches
              ? RulerUnit.pointsPerInch / 16
              : RulerUnit.pointsPerCentimeter / 10);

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
