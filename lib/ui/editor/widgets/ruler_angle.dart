import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart' show kMinFlingVelocity;
import 'package:flutter/physics.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../domain/models/ruler_unit.dart';
import '../../core/choice_bar.dart';
import '../view_models/ruler_view_model.dart';

/// Turns the ruler to any whole degree: with a dial, one at a time, or to
/// one of the angles used most. Also has what it measures in.
class RulerAngle extends StatelessWidget {
  const RulerAngle({
    super.key,
    required this.ruler,
    required this.unit,
    required this.onUnit,
  });

  final RulerViewModel ruler;
  final RulerUnit unit;
  final ValueChanged<RulerUnit> onUnit;

  /// The room around it in its card.
  static const _margin = 16.0;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: ruler,
    builder: (context, _) {
      final degrees = ruler.degrees;
      void turnBy(int by) => ruler.turnTo(ruler.degrees + by);
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: _margin),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ExcludeSemantics(
              child: Text(
                '$degrees°',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
            ),
            Padding(
              // The buttons have 12 of their own around what's seen of them.
              padding: const EdgeInsets.symmetric(horizontal: _margin - 12),
              child: Row(
                children: [
                  _Step(
                    icon: LucideIcons.minus,
                    label: 'One degree less',
                    onStep: () => turnBy(-1),
                  ),
                  Expanded(
                    child: AngleDial(degrees: degrees, onTurned: ruler.turnTo),
                  ),
                  _Step(
                    icon: LucideIcons.plus,
                    label: 'One degree more',
                    onStep: () => turnBy(1),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: _margin),
              child: ChoiceBar(
                choices: const {0: '0°', 45: '45°', 90: '90°', 135: '135°'},
                picked: degrees,
                onPicked: ruler.turnTo,
              ),
            ),
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: _margin),
              child: ChoiceBar(
                choices: const {
                  RulerUnit.centimeters: 'Centimeters',
                  RulerUnit.inches: 'Inches',
                },
                picked: unit,
                onPicked: onUnit,
              ),
            ),
          ],
        ),
      );
    },
  );
}

/// A button that goes on for as long as it's held.
class _Step extends StatefulWidget {
  const _Step({required this.icon, required this.label, required this.onStep});

  final IconData icon;
  final String label;
  final VoidCallback onStep;

  @override
  State<_Step> createState() => _StepState();
}

class _StepState extends State<_Step> {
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

/// A strip of degrees that's dragged past a mark in its middle, as photo
/// editors have to straighten a picture. It has no ends: after 179 comes 0.
class AngleDial extends StatefulWidget {
  const AngleDial({super.key, required this.degrees, required this.onTurned});

  /// From 0 to 179.
  final int degrees;

  /// Gets the degree it's turned to, which can be past either end.
  final ValueChanged<int> onTurned;

  /// How far apart two degrees are, in logical pixels: enough for a finger
  /// to stop at each.
  static const step = 9.0;

  @override
  State<AngleDial> createState() => _AngleDialState();
}

class _AngleDialState extends State<AngleDial>
    with SingleTickerProviderStateMixin {
  static const _height = 56.0;

  /// The share of its speed a flick has left after a second.
  static const _friction = 0.02;

  /// Where the strip is while it's dragged and until it has come to rest.
  late final AnimationController _strip = AnimationController.unbounded(
    vsync: this,
  )..addListener(_turn);
  bool _moving = false;

  void _turn() {
    setState(() {});
    if (_moving) widget.onTurned(_strip.value.round());
  }

  void _start(DragStartDetails details) {
    if (!_moving) _strip.value = widget.degrees.toDouble();
    _moving = true;
    _strip.stop();
  }

  void _drag(DragUpdateDetails details) =>
      _strip.value -= details.delta.dx / AngleDial.step;

  Future<void> _end([double speed = 0]) async {
    if (!_moving) return;
    try {
      if (speed.abs() > kMinFlingVelocity) {
        await _strip
            .animateWith(
              FrictionSimulation(
                _friction,
                _strip.value,
                -speed / AngleDial.step,
                // Slower than this it's at rest.
                tolerance: const Tolerance(velocity: 4),
              ),
            )
            .orCancel;
      }
      // Never between two degrees.
      await _strip
          .animateTo(
            _strip.value.roundToDouble(),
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
  void didUpdateWidget(AngleDial oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Turned some other way, such as with a button.
    if (_moving && widget.degrees != _strip.value.round() % 180) {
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
    final degrees = widget.degrees;
    String words(int degrees) =>
        degrees == 1 ? '1 degree' : '${degrees % 180} degrees';
    return Semantics(
      container: true,
      slider: true,
      label: 'Angle',
      value: words(degrees),
      increasedValue: words(degrees + 1),
      decreasedValue: words(degrees - 1),
      onIncrease: () => widget.onTurned(degrees + 1),
      onDecrease: () => widget.onTurned(degrees - 1),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        onHorizontalDragStart: _start,
        onHorizontalDragUpdate: _drag,
        onHorizontalDragEnd: (details) => _end(details.primaryVelocity ?? 0),
        onHorizontalDragCancel: _end,
        child: CustomPaint(
          size: const Size(double.infinity, _height),
          painter: _DialPainter(
            at: _moving ? _strip.value : degrees.toDouble(),
            lines: theme.colorScheme.onSurfaceVariant,
            mark: theme.colorScheme.primary,
            style: theme.textTheme.labelMedium!,
          ),
        ),
      ),
    );
  }
}

class _DialPainter extends CustomPainter {
  const _DialPainter({
    required this.at,
    required this.lines,
    required this.mark,
    required this.style,
  });

  /// The degree in the middle.
  final double at;
  final Color lines;
  final Color mark;
  final TextStyle style;

  @override
  void paint(Canvas canvas, Size size) {
    final middle = size.width / 2;
    final shown = (middle / AngleDial.step).ceil();
    canvas.clipRect(Offset.zero & size);
    final line = Paint()..strokeWidth = 1.5;
    for (
      var degree = at.round() - shown;
      degree <= at.round() + shown;
      degree++
    ) {
      final x = middle + (degree - at) * AngleDial.step;
      // They fade out toward the sides, so that none is cut.
      final away = math.min(1.0, (x - middle).abs() / middle);
      final clear = 1 - away * away;
      final height = degree % 10 == 0
          ? 24.0
          : degree % 5 == 0
          ? 18.0
          : 12.0;
      canvas.drawLine(
        Offset(x, 4),
        Offset(x, 4 + height),
        line..color = lines.withValues(alpha: clear),
      );
      if (degree % 10 != 0) continue;
      final number = TextPainter(
        text: TextSpan(
          text: '${degree % 180}',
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
  bool shouldRepaint(_DialPainter old) =>
      old.at != at ||
      old.lines != lines ||
      old.mark != mark ||
      old.style != style;
}
