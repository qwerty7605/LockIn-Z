import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../domain/models/ruler_unit.dart';
import '../view_models/drawing_tool_view_model.dart';
import 'options_card.dart';
import 'pen_watch.dart';

// These tools look the same on every page, in the dark look too.
const toolInk = Color(0xFF2B2B30);
const toolLine = Color(0xFF8A8A92);
const toolBody = Color(0xD9F4F4F6);

/// Beside what's drawn along a line of a tool, to both sides: that line is a
/// groove, so that it never hides what's under it.
const toolGroove = 3.0;

/// The words and numbers on tools: [style], as on the rest of the screen, in
/// their ink.
TextPainter toolWords(
  String words,
  TextStyle? style, {
  required double size,
  FontWeight weight = FontWeight.w400,
}) => TextPainter(
  text: TextSpan(
    text: words,
    style: TextStyle(
      fontFamily: style?.fontFamily,
      color: toolInk,
      fontSize: size,
      fontWeight: weight,
      height: 1.2,
    ),
  ),
  textDirection: TextDirection.ltr,
)..layout();

/// What a tool over the pages has around it.
class ToolSurroundings {
  const ToolSurroundings({
    required this.view,
    required this.pointSize,
    required this.pens,
    required this.fingersDraw,
    required this.isDrawnAlong,
    required this.stopFinger,
    required this.unit,
    required this.onUnit,
    required this.onCardOpen,
    required this.onClose,
  });

  /// How big the view of the pages is.
  final Size view;

  /// How big a point of the page is now, in logical pixels.
  final double pointSize;
  final PenWatch pens;
  final bool fingersDraw;

  /// Whether something is drawn along it now.
  final ValueGetter<bool> isDrawnAlong;

  /// Stops what a finger draws.
  final VoidCallback stopFinger;

  /// What tools measure in, which their cards change too.
  final RulerUnit unit;
  final ValueChanged<RulerUnit> onUnit;

  /// Called as a card that sets something of it opens and closes.
  final ValueChanged<bool> onCardOpen;
  final VoidCallback onClose;
}

/// A tool over the pages to draw along, such as the ruler. Fingers move it,
/// and pens draw on it.
abstract class DrawingToolOverPages extends StatefulWidget {
  const DrawingToolOverPages({super.key, required this.around});

  final ToolSurroundings around;

  DrawingToolViewModel get tool;
}

abstract class DrawingToolState<T extends DrawingToolOverPages>
    extends State<T> {
  ToolSurroundings get around => widget.around;

  /// The marks it's at that can be felt when it gets there, so that they're
  /// found without looking.
  Set<Object> get felt;
  late Set<Object> _felt;

  /// Whether a finger there draws along the tool, when fingers draw, rather
  /// than moving it. The place is in the part of it that [onBody] is told of.
  bool drawsAt(Offset at) => false;

  final _card = MenuController();
  bool _cardOpen = false;

  @override
  void initState() {
    super.initState();
    _felt = felt;
    widget.tool.addListener(_feel);
  }

  @override
  void didUpdateWidget(T oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.tool == widget.tool) return;
    oldWidget.tool.removeListener(_feel);
    _felt = felt;
    widget.tool.addListener(_feel);
  }

  @override
  void dispose() {
    widget.tool.removeListener(_feel);
    if (_cardOpen) around.onCardOpen(false);
    super.dispose();
  }

  void _feel() {
    final now = felt;
    if (setEquals(now, _felt)) return;
    final arrived = now.difference(_felt).isNotEmpty;
    _felt = now;
    if (arrived) unawaited(HapticFeedback.selectionClick());
  }

  /// Where [event] is in the view of the pages, which the tool fills.
  Offset inView(PointerEvent event) => switch (context.findRenderObject()) {
    final RenderBox view => view.globalToLocal(event.position),
    _ => event.position,
  };

  /// A hand that rests by its pen doesn't move anything.
  bool isHand(PointerEvent event) =>
      !PenWatch.isPen(event) && around.pens.restsAt(event.timeStamp);

  void onDown(PointerDownEvent event) {
    if (PenWatch.isPen(event) || isHand(event)) return;
    widget.tool.down(event.pointer, inView(event), event.timeStamp);
  }

  void onMove(PointerMoveEvent event) => widget.tool.move(
    event.pointer,
    inView(event),
    event.timeStamp,
    still: around.isDrawnAlong(),
  );

  void onGone(PointerEvent event) {
    if (event.pointer == _drawing?.pointer) _drawing = null;
    widget.tool.up(event.pointer, event.timeStamp);
  }

  /// The finger that came down on it to draw along it.
  PointerDownEvent? _drawing;

  /// How soon after each other two fingers come down to turn it.
  static const _together = Duration(milliseconds: 300);

  /// A touch on the tool itself, whose buttons take theirs.
  void onBody(PointerDownEvent event) {
    if (PenWatch.isPen(event)) return;
    final first = _drawing;
    _drawing = null;
    if (first != null && event.timeStamp - first.timeStamp < _together) {
      around.stopFinger();
      onDown(first);
    }
    if (around.fingersDraw &&
        !widget.tool.isHeld &&
        drawsAt(event.localPosition)) {
      _drawing = event;
      return;
    }
    onDown(event);
  }

  bool get cardIsOpen => _card.isOpen;

  /// What the card is about, and what of that it never covers, in the view of
  /// the pages. As they were when it opened, with the middle of the tool
  /// there: only moving that moves the card, not what's set in it.
  Rect _beside = Rect.zero;
  Rect _free = Rect.zero;
  Offset _middle = Offset.zero;

  void openCard(Rect beside, {Rect? free}) {
    setState(() {
      // The part of it that can be seen.
      _beside = beside.intersect(Offset.zero & around.view);
      _free = free ?? _beside;
      _middle = widget.tool.centerIn(around.view);
    });
    if (!_card.isOpen) _card.open();
  }

  /// Opens the card, or closes it.
  void toggleCard(Rect beside, {Rect? free}) =>
      _card.isOpen ? _card.close() : openCard(beside, free: free);

  /// A card with [child], about [high] high, for [toggleCard] to open.
  Widget card({required double high, required Widget child}) =>
      Positioned.fromRect(
        rect: _beside.shift(widget.tool.centerIn(around.view) - _middle),
        child: RawMenuAnchor(
          controller: _card,
          onOpen: () => _cardOpened(true),
          onClose: () => _cardOpened(false),
          overlayBuilder: (context, menu) {
            final at = menu.anchorRect;
            final (side, anchor) = _cardPlace(
              at,
              _free.shift(at.topLeft - _beside.topLeft),
              MediaQuery.textScalerOf(context).scale(high) + 28,
            );
            return OptionsCard(
              menu: RawMenuOverlayInfo(
                anchorRect: anchor,
                overlaySize: menu.overlaySize,
                tapRegionGroupId: menu.tapRegionGroupId,
              ),
              side: side,
              onClose: _card.close,
              child: child,
            );
          },
        ),
      );

  void _cardOpened(bool open) {
    _cardOpen = open;
    around.onCardOpen(open);
  }

  /// The least and the most room a card takes from side to side, with what's
  /// around it.
  static const _narrow = 288.0;
  static const _wide = 340.0;

  /// On which side of what the card goes, on the screen: under or over
  /// [beside], or to its side where there's no room for that, as on a phone
  /// held sideways. If it has to cover a part of it, it's at the edge of the
  /// screen that's furthest from [free].
  (ToolOptionsSide, Rect) _cardPlace(Rect beside, Rect free, double high) {
    final media = MediaQueryData.fromView(View.of(context));
    final screen = media.padding.deflateRect(Offset.zero & media.size);
    final Rect(:left, :top, :right, :bottom) = beside;
    if (math.max(top - screen.top, screen.bottom - bottom) >= high) {
      return (ToolOptionsSide.below, beside);
    }
    final (toLeft, toRight) = (left - screen.left, screen.right - right);
    if (math.max(toLeft, toRight) >= _narrow) {
      return (
        toLeft > toRight ? ToolOptionsSide.left : ToolOptionsSide.right,
        beside,
      );
    }
    if (screen.width >= 2 * _narrow) {
      // From the middle too: most angles go from straight up to the right.
      if (free.center.dx > screen.center.dx - 1) {
        final from = math.min(screen.left + _wide, free.left);
        return (ToolOptionsSide.left, Rect.fromLTRB(from, top, right, bottom));
      }
      final to = math.max(screen.right - _wide, free.right);
      return (ToolOptionsSide.right, Rect.fromLTRB(left, top, to, bottom));
    }
    return (
      ToolOptionsSide.below,
      free.center.dy < screen.center.dy
          ? Rect.fromLTRB(
              left,
              top,
              right,
              math.max(screen.bottom - high, free.bottom),
            )
          : Rect.fromLTRB(
              left,
              math.min(screen.top + high, free.top),
              right,
              bottom,
            ),
    );
  }

  /// Keeps the card open when [child], a part of the tool, is touched.
  Widget keepsCard({required Widget child}) => TapRegion(
    groupId: _card,
    behavior: HitTestBehavior.translucent,
    child: child,
  );

  /// The part of the tool that fingers hold it by, which pens draw over.
  Widget body({PointerDownEventListener? onDown, required Widget child}) =>
      keepsCard(
        child: Listener(
          // Pens reach the page under it too.
          behavior: HitTestBehavior.translucent,
          onPointerDown: onDown ?? onBody,
          onPointerMove: onMove,
          onPointerUp: onGone,
          onPointerCancel: onGone,
          child: IgnorePointer(child: RepaintBoundary(child: child)),
        ),
      );

  /// A round button with its middle at [at]. Dragging by it moves the tool.
  Widget button(
    Offset at, {
    required String tooltip,
    required VoidCallback onPressed,
    required Widget child,
  }) => Positioned.fromRect(
    rect: Rect.fromCircle(center: at, radius: ToolButton.size / 2),
    child: keepsCard(
      child: Listener(
        onPointerDown: onDown,
        onPointerMove: onMove,
        onPointerUp: onGone,
        onPointerCancel: onGone,
        child: ToolButton(tooltip: tooltip, onPressed: onPressed, child: child),
      ),
    ),
  );

  /// The button that puts the tool away.
  Widget closeButton(Offset at, {required String tooltip}) => button(
    at,
    tooltip: tooltip,
    onPressed: around.onClose,
    child: const Icon(LucideIcons.x, size: 18, color: toolInk),
  );
}

/// A button on a tool: white, and round unless it's wider than high.
class ToolButton extends StatelessWidget {
  const ToolButton({
    super.key,
    required this.tooltip,
    this.value,
    required this.onPressed,
    required this.child,
  });

  /// How high it is, and how wide a round one.
  static const size = 44.0;

  static const words = TextStyle(
    color: toolInk,
    fontSize: 14,
    fontWeight: FontWeight.w600,
    fontFeatures: [FontFeature.tabularFigures()],
  );

  final String tooltip;

  /// What it sets is at, for a screen reader, if [child] doesn't say so.
  final String? value;
  final VoidCallback onPressed;
  final Widget child;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Semantics(
      button: true,
      value: value,
      child: Tooltip(
        message: tooltip,
        child: Material(
          color: Colors.white,
          shape: const StadiumBorder(side: BorderSide(color: toolLine)),
          child: InkWell(
            customBorder: const StadiumBorder(),
            onTap: onPressed,
            child: Center(child: child),
          ),
        ),
      ),
    ),
  );
}

/// A button on a tool that can be dragged too, by a finger or a pen.
class ToolHandle extends StatefulWidget {
  const ToolHandle({
    super.key,
    required this.tool,
    required this.isHand,
    required this.tooltip,
    this.value,
    required this.onPressed,
    required this.onStart,
    required this.onDragged,
    required this.child,
  });

  final DrawingToolViewModel tool;

  /// Whether a touch is the hand that holds a pen.
  final bool Function(PointerEvent event) isHand;
  final String tooltip;
  final String? value;
  final VoidCallback onPressed;

  /// Called before it's dragged, and then with how far it was since.
  final VoidCallback onStart;
  final ValueChanged<Offset> onDragged;
  final Widget child;

  @override
  State<ToolHandle> createState() => _ToolHandleState();
}

class _ToolHandleState extends State<ToolHandle> {
  /// Moves as small as a finger makes when it taps don't drag it.
  static const _wobble = 6.0;

  int? _pointer;
  Offset _from = Offset.zero;
  bool _dragged = false;

  void _onDown(PointerDownEvent event) {
    if (widget.isHand(event) || !widget.tool.takeHandle(event.pointer)) return;
    _pointer = event.pointer;
    _from = event.position;
    _dragged = false;
  }

  void _onMove(PointerMoveEvent event) {
    if (event.pointer != _pointer) return;
    if (!_dragged) {
      if ((event.position - _from).distance < _wobble) return;
      _dragged = true;
      _from = event.position;
      widget.onStart();
      return;
    }
    widget.onDragged(event.position - _from);
  }

  void _onGone(PointerEvent event) {
    if (event.pointer != _pointer) return;
    _pointer = null;
    widget.tool.dropHandle(event.pointer);
  }

  @override
  void dispose() {
    if (_pointer case final pointer?) widget.tool.dropHandle(pointer);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Listener(
    onPointerDown: _onDown,
    onPointerMove: _onMove,
    onPointerUp: _onGone,
    onPointerCancel: _onGone,
    child: ToolButton(
      tooltip: widget.tooltip,
      value: widget.value,
      onPressed: () {
        if (!_dragged) widget.onPressed();
        _dragged = false;
      },
      child: widget.child,
    ),
  );
}
