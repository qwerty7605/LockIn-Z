import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

/// Something on a screen that the guide explains.
class GuideStep {
  const GuideStep(this.spot, this.text, {this.onTap});

  /// The name of the [GuideSpot] it's about.
  final Object spot;

  /// What it's for, in a sentence or two.
  final String text;

  /// What a tap on the thing itself does, once the guide is gone. Without
  /// this it goes on with the next one.
  final VoidCallback? onTap;
}

/// Where the things are that the guide can light, on one screen. The screen
/// gives it to them with a [GuideScope].
class GuideSpots {
  final _places = <Object, BuildContext>{};

  /// Where the thing that each of [steps] is about is on the [screen]; null
  /// for what isn't there, or is mostly out of sight.
  List<Rect?> _of(List<GuideStep> steps, Size screen) => [
    for (final step in steps) _rectOf(step.spot, screen),
  ];

  Rect? _rectOf(Object name, Size screen) {
    final box = _places[name]?.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize) return null;
    final all = box.localToGlobal(Offset.zero) & box.size;
    final seen = all.intersect(Offset.zero & screen);
    if (all.isEmpty || seen.isEmpty) return null;
    final share = seen.width * seen.height / (all.width * all.height);
    return share < 0.5 ? null : seen;
  }
}

/// Gives the [GuideSpot]s in [child] the [spots] of their screen.
class GuideScope extends InheritedWidget {
  const GuideScope({super.key, required this.spots, required super.child});

  final GuideSpots spots;

  static GuideSpots? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<GuideScope>()?.spots;

  @override
  bool updateShouldNotify(GuideScope oldWidget) => spots != oldWidget.spots;
}

/// Marks [child] as something the guide can light, called [name].
class GuideSpot extends StatefulWidget {
  const GuideSpot(this.name, {super.key, required this.child});

  final Object name;
  final Widget child;

  @override
  State<GuideSpot> createState() => _GuideSpotState();
}

class _GuideSpotState extends State<GuideSpot> {
  GuideSpots? _spots;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _leave(widget.name);
    _spots = GuideScope.maybeOf(context);
    _spots?._places[widget.name] = context;
  }

  @override
  void didUpdateWidget(GuideSpot old) {
    super.didUpdateWidget(old);
    if (old.name == widget.name) return;
    _leave(old.name);
    _spots?._places[widget.name] = context;
  }

  void _leave(Object name) {
    final places = _spots?._places;
    // Another one may have taken its place.
    if (places?[name] == context) places?.remove(name);
  }

  @override
  void dispose() {
    _leave(widget.name);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Explains [steps] one by one: the screen goes dark but for the thing that a
/// card beside it is about. What isn't on the screen is left out.
///
/// It waits until the screen that [context] is on has slid into place, and
/// asks [take] right before it shows. Null if it didn't show, as when
/// something else is in front by then; else whether the user saw all of it,
/// rather than skip the rest.
Future<bool?> showGuide(
  BuildContext context, {
  required GuideSpots spots,
  required List<GuideStep> steps,
  required Future<bool> Function() take,
}) async {
  final route = ModalRoute.of(context);
  if (route == null) return null;
  final navigator = Navigator.of(context);
  bool isMoving() =>
      !(route.animation?.isCompleted ?? true) ||
      !(route.secondaryAnimation?.isDismissed ?? true);
  // What just loaded is laid out in the next frame.
  do {
    await WidgetsBinding.instance.endOfFrame;
  } while (route.isCurrent && isMoving());
  if (!navigator.mounted || !context.mounted) return null;
  // In all of the window: the page has less room where the menu is beside it.
  final places = spots._of(steps, MediaQuery.sizeOf(navigator.context));
  if (places.nonNulls.isEmpty || !route.isCurrent) return null;
  if (!await take() || !context.mounted || !route.isCurrent) return null;
  final sawAll = await showGeneralDialog<bool>(
    context: context,
    // The guide draws its own, with a hole in it.
    barrierColor: Colors.transparent,
    transitionDuration: _Guide._pace,
    transitionBuilder: (context, animation, _, child) =>
        FadeTransition(opacity: animation, child: child),
    pageBuilder: (context, _, _) =>
        _Guide(spots: spots, steps: steps, places: places),
  );
  return sawAll ?? false;
}

class _Guide extends StatefulWidget {
  const _Guide({
    required this.spots,
    required this.steps,
    required this.places,
  });

  final GuideSpots spots;
  final List<GuideStep> steps;

  /// Where each of them is as the guide opens.
  final List<Rect?> places;

  static const _pace = Duration(milliseconds: 250);

  @override
  State<_Guide> createState() => _GuideState();
}

class _GuideState extends State<_Guide> with SingleTickerProviderStateMixin {
  /// Brings in the words of the next one.
  late final _words = AnimationController(
    vsync: this,
    duration: _Guide._pace,
    value: 1,
  );

  /// Where each of the steps is; null for what isn't on the screen.
  late List<Rect?> _places = widget.places;

  /// The one of them that shows.
  late int _at = _nextOf(0) ?? 0;
  bool _isLeaving = false;

  @override
  void initState() {
    super.initState();
    _follow();
  }

  /// Keeps up with the screen below, as when the phone is turned. Only once
  /// it's drawn: until then, what's on it may be on its way to another place.
  void _follow() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (!mounted) return;
    final places = widget.spots._of(widget.steps, MediaQuery.sizeOf(context));
    if (!listEquals(places, _places)) setState(() => _places = places);
    _follow();
  });

  /// The first one from [index] on that's on the screen.
  int? _nextOf(int index) {
    final next = _places.indexWhere((place) => place != null, index);
    return next < 0 ? null : next;
  }

  void _next() {
    final next = _nextOf(_at + 1);
    if (next == null) {
      _leave(sawAll: true);
      return;
    }
    setState(() => _at = next);
    if (!MediaQuery.disableAnimationsOf(context)) _words.forward(from: 0);
  }

  void _tapped() {
    final onTap = widget.steps[_at].onTap;
    if (onTap == null) return _next();
    if (_leave(sawAll: true)) onTap();
  }

  /// Closes the guide, once: a second tap would close the screen below it.
  bool _leave({required bool sawAll}) {
    if (_isLeaving) return false;
    _isLeaving = true;
    Navigator.pop(context, sawAll);
    return true;
  }

  @override
  void dispose() {
    _words.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.sizeOf(context);
    // A little more than the thing itself, but not over the screen's edge.
    var lit = _places[_at]
        ?.inflate(4)
        .intersect((Offset.zero & screen).deflate(2));
    // It's still where it was before the phone was turned.
    if (lit != null && lit.isEmpty) lit = null;
    final shown = [
      for (final (i, place) in _places.indexed)
        if (place != null || i == _at) i,
    ];
    return Stack(
      children: [
        Positioned.fill(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            excludeFromSemantics: true,
            onTapUp: (tap) {
              if (lit?.contains(tap.localPosition) ?? false) _tapped();
            },
            child: lit == null
                ? const CustomPaint(painter: _Dark(null))
                : TweenAnimationBuilder(
                    tween: RectTween(end: lit),
                    duration: MediaQuery.disableAnimationsOf(context)
                        ? Duration.zero
                        : _Guide._pace,
                    curve: Curves.easeInOut,
                    builder: (context, lit, _) =>
                        CustomPaint(painter: _Dark(lit)),
                  ),
          ),
        ),
        Positioned.fill(
          child: CustomSingleChildLayout(
            delegate: _BesideLit(
              lit: lit,
              margin:
                  MediaQuery.viewPaddingOf(context) + const EdgeInsets.all(16),
            ),
            child: _Card(
              text: widget.steps[_at].text,
              fade: _words,
              number: shown.indexOf(_at) + 1,
              total: shown.length,
              onNext: _next,
              onSkip: () => _leave(sawAll: false),
            ),
          ),
        ),
      ],
    );
  }
}

/// The dark over the screen, but for [lit].
class _Dark extends CustomPainter {
  const _Dark(this.lit);

  final Rect? lit;

  @override
  void paint(Canvas canvas, Size size) {
    final dark = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(Offset.zero & size);
    final hole = lit == null
        ? null
        : RRect.fromRectAndRadius(lit!, const Radius.circular(12));
    if (hole != null) dark.addRRect(hole);
    canvas.drawPath(dark, Paint()..color = const Color(0xB3000000));
    if (hole == null) return;
    // Seen in the dark look too.
    canvas.drawRRect(
      hole,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = Colors.white,
    );
  }

  @override
  bool shouldRepaint(_Dark oldDelegate) => lit != oldDelegate.lit;
}

/// Puts the card under what's [lit], or over it, or beside it: wherever it
/// hides nothing of it, and inside the [margin] of the screen.
class _BesideLit extends SingleChildLayoutDelegate {
  const _BesideLit({required this.lit, required this.margin});

  final Rect? lit;
  final EdgeInsets margin;

  static const _gap = 12.0;

  /// Room for the buttons.
  static const _leastWidth = 220.0;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) {
    final room = margin.deflateRect(Offset.zero & constraints.biggest);
    var width = room.width;
    // Something as tall as a toolbar along a side only leaves room beside it.
    if (lit case final lit? when lit.height > room.height / 2) {
      width = math.max(room.right - lit.right, lit.left - room.left) - _gap;
      if (width < _leastWidth) width = room.width;
    }
    return BoxConstraints(
      maxWidth: math.min(width, 360),
      maxHeight: room.height,
    );
  }

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final room = margin.deflateRect(Offset.zero & size);
    final lit =
        this.lit ?? Rect.fromCenter(center: room.center, width: 0, height: 0);
    // As near the middle of what's lit as the margins let it be.
    double within(double middle, double length, double start, double end) =>
        math.max(start, math.min(middle - length / 2, end - length));
    final x = within(lit.center.dx, childSize.width, room.left, room.right);
    final y = within(lit.center.dy, childSize.height, room.top, room.bottom);
    if (this.lit == null) return Offset(x, y);
    final below = lit.bottom + _gap;
    if (below + childSize.height <= room.bottom) return Offset(x, below);
    final above = lit.top - _gap - childSize.height;
    if (above >= room.top) return Offset(x, above);
    final after = lit.right + _gap;
    if (after + childSize.width <= room.right) return Offset(after, y);
    final before = lit.left - _gap - childSize.width;
    if (before >= room.left) return Offset(before, y);
    return Offset(x, room.bottom - childSize.height);
  }

  @override
  bool shouldRelayout(_BesideLit oldDelegate) =>
      lit != oldDelegate.lit || margin != oldDelegate.margin;
}

/// What the lit thing is for, and the way to the next one or out.
class _Card extends StatelessWidget {
  const _Card({
    required this.text,
    required this.fade,
    required this.number,
    required this.total,
    required this.onNext,
    required this.onSkip,
  });

  final String text;
  final Animation<double> fade;
  final int number;
  final int total;
  final VoidCallback onNext;
  final VoidCallback onSkip;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isLast = number == total;
    return Material(
      color: theme.colorScheme.surfaceContainerHigh,
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Flexible(
              child: SingleChildScrollView(
                child: FadeTransition(
                  opacity: fade,
                  // Said aloud when it's another.
                  child: Semantics(
                    liveRegion: true,
                    child: Text(text, style: theme.textTheme.bodyLarge),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: Text(
                    // One thing needs no counting.
                    total == 1 ? '' : '$number of $total',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
                if (!isLast) ...[
                  TextButton(onPressed: onSkip, child: const Text('Skip')),
                  const SizedBox(width: 8),
                ],
                FilledButton(
                  autofocus: true,
                  onPressed: onNext,
                  child: Text(isLast ? 'Done' : 'Next'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
