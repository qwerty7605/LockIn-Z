import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart' show kMinFlingVelocity;
import 'package:flutter/physics.dart';
import 'package:material_ui/material_ui.dart';

/// A button that goes on for as long as it's held.
class StepButton extends StatefulWidget {
  const StepButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onStep,
  });

  final IconData icon;
  final String label;
  final VoidCallback onStep;

  @override
  State<StepButton> createState() => _StepButtonState();
}

class _StepButtonState extends State<StepButton> {
  static const _every = Duration(milliseconds: 90);

  Timer? _held;

  void _stop() {
    _held?.cancel();
    _held = null;
  }

  @override
  void dispose() {
    _stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
    excludeFromSemantics: true,
    onLongPressStart: (_) =>
        _held = Timer.periodic(_every, (_) => widget.onStep()),
    onLongPressEnd: (_) => _stop(),
    onLongPressCancel: _stop,
    // Without a tooltip, which would show when it's held.
    child: IconButton(
      icon: Icon(widget.icon, semanticLabel: widget.label),
      onPressed: widget.onStep,
    ),
  );
}

/// A strip of marks that's dragged past a line in its middle, as photo editors
/// have to straighten a picture.
class StripDial extends StatefulWidget {
  /// With ends, at [least] and [most].
  const StripDial({
    super.key,
    required this.at,
    required int this.least,
    required int this.most,
    this.whole = 10,
    required this.number,
    required this.label,
    required this.words,
    required this.onMoved,
  }) : turnsIn = null;

  /// Without ends: after [turnsIn] marks it comes round to 0.
  const StripDial.round({
    super.key,
    required this.at,
    required int this.turnsIn,
    this.whole = 10,
    required this.number,
    required this.label,
    required this.words,
    required this.onMoved,
  }) : least = null,
       most = null;

  /// The mark in its middle.
  final int at;
  final int? least;
  final int? most;
  final int? turnsIn;

  /// Every so many marks, there's a long one, with a number.
  final int whole;
  final String Function(int mark) number;

  /// What's set, and what it is at a mark, for a screen reader.
  final String label;
  final String Function(int mark) words;

  final ValueChanged<int> onMoved;

  /// How far apart two marks are, in logical pixels: enough for a finger to
  /// stop at each.
  static const step = 9.0;

  /// [mark] as one it has.
  int _own(int mark) => switch (turnsIn) {
    final turnsIn? => mark % turnsIn,
    null => mark.clamp(least!, most!),
  };

  @override
  State<StripDial> createState() => _StripDialState();
}

class _StripDialState extends State<StripDial>
    with SingleTickerProviderStateMixin {
  static const _height = 56.0;

  /// The share of its speed a flick has left after a second.
  static const _friction = 0.02;

  /// Where the strip is while it's dragged and until it has come to rest.
  late final AnimationController _strip = AnimationController.unbounded(
    vsync: this,
  )..addListener(_move);
  bool _moving = false;

  /// [_strip], no further than its ends.
  double get _place => widget.turnsIn == null
      ? _strip.value.clamp(widget.least!.toDouble(), widget.most!.toDouble())
      : _strip.value;

  void _move() {
    setState(() {});
    if (_moving) widget.onMoved(widget._own(_strip.value.round()));
  }

  void _start(DragStartDetails details) {
    if (!_moving) _strip.value = widget.at.toDouble();
    _moving = true;
    _strip.stop();
  }

  void _drag(DragUpdateDetails details) =>
      _strip.value = _place - details.delta.dx / StripDial.step;

  Future<void> _end([double speed = 0]) async {
    if (!_moving) return;
    try {
      if (speed.abs() > kMinFlingVelocity) {
        await _strip
            .animateWith(
              FrictionSimulation(
                _friction,
                _strip.value,
                -speed / StripDial.step,
                // Slower than this it's at rest.
                tolerance: const Tolerance(velocity: 4),
              ),
            )
            .orCancel;
      }
      // Never between two marks.
      await _strip
          .animateTo(
            _place.roundToDouble(),
            duration: const Duration(milliseconds: 100),
          )
          .orCancel;
    } on TickerCanceled {
      // Dragged again, or gone.
      return;
    }
    if (mounted) setState(() => _moving = false);
  }

  @override
  void didUpdateWidget(StripDial oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Moved some other way, such as with a button.
    if (_moving && widget.at != widget._own(_strip.value.round())) {
      _strip.stop();
      _moving = false;
    }
  }

  @override
  void dispose() {
    _strip.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final (more, less) = (
      widget._own(widget.at + 1),
      widget._own(widget.at - 1),
    );
    return Semantics(
      container: true,
      slider: true,
      label: widget.label,
      value: widget.words(widget.at),
      increasedValue: widget.words(more),
      decreasedValue: widget.words(less),
      onIncrease: () => widget.onMoved(more),
      onDecrease: () => widget.onMoved(less),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        onHorizontalDragStart: _start,
        onHorizontalDragUpdate: _drag,
        onHorizontalDragEnd: (details) => _end(details.primaryVelocity ?? 0),
        onHorizontalDragCancel: _end,
        child: CustomPaint(
          size: const Size(double.infinity, _height),
          painter: _StripPainter(
            dial: widget,
            at: _moving ? _place : widget.at.toDouble(),
            lines: theme.colorScheme.onSurfaceVariant,
            mark: theme.colorScheme.primary,
            style: theme.textTheme.labelMedium!,
          ),
        ),
      ),
    );
  }
}

class _StripPainter extends CustomPainter {
  const _StripPainter({
    required this.dial,
    required this.at,
    required this.lines,
    required this.mark,
    required this.style,
  });

  final StripDial dial;

  /// The place in the middle, which can be between two marks.
  final double at;
  final Color lines;
  final Color mark;
  final TextStyle style;

  @override
  void paint(Canvas canvas, Size size) {
    final middle = size.width / 2;
    final shown = (middle / StripDial.step).ceil();
    final (first, last) = (at.round() - shown, at.round() + shown);
    canvas.clipRect(Offset.zero & size);
    final line = Paint()..strokeWidth = 1.5;
    for (
      var i = math.max(first, dial.least ?? first);
      i <= math.min(last, dial.most ?? last);
      i++
    ) {
      final x = middle + (i - at) * StripDial.step;
      // They fade out toward the sides, so that none is cut.
      final away = math.min(1.0, (x - middle).abs() / middle);
      final clear = 1 - away * away;
      final height = i % dial.whole == 0
          ? 24.0
          : i % (dial.whole ~/ 2) == 0
          ? 18.0
          : 12.0;
      canvas.drawLine(
        Offset(x, 4),
        Offset(x, 4 + height),
        line..color = lines.withValues(alpha: clear),
      );
      if (i % dial.whole != 0) continue;
      final number = TextPainter(
        text: TextSpan(
          text: dial.number(dial._own(i)),
          style: style.copyWith(color: style.color?.withValues(alpha: clear)),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      number
        ..paint(canvas, Offset(x - number.width / 2, 34))
        ..dispose();
    }
    canvas.drawLine(
      Offset(middle, 0),
      Offset(middle, 32),
      Paint()
        ..color = mark
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_StripPainter old) =>
      old.at != at ||
      old.dial.whole != dial.whole ||
      old.lines != lines ||
      old.mark != mark ||
      old.style != style;
}
