import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/models/window_place.dart';

/// A small window over what fills the same room, such as the pages: always
/// whole inside it, and as big as fits. The strip on top moves it, and the
/// corner at the bottom makes it bigger or smaller. Touches beside it reach
/// what's under it.
class FloatingWindow extends StatefulWidget {
  const FloatingWindow({
    super.key,
    required this.name,
    required this.place,
    required this.onPlaced,
    required this.smallest,
    this.start = const [],
    this.end = const [],
    required this.child,
  });

  /// What it is, for those who hear the screen, such as "calculator".
  final String name;

  final WindowPlace place;

  /// Called with where the user left it, once they let go.
  final ValueChanged<WindowPlace> onPlaced;

  final Size smallest;

  /// Buttons at both ends of the strip, as many on each side so what moves it
  /// is in the middle.
  final List<Widget> start;
  final List<Widget> end;

  final Widget child;

  /// How much of the window's height is around [child].
  static const frame = _stripHeight + _cornerHeight;

  static const _stripHeight = 44.0;
  static const _cornerHeight = 22.0;

  /// How far it stays from the edges.
  static const margin = 8.0;

  /// Where on the screen each window is that floats now, so what's put on a
  /// page doesn't go behind one.
  static List<Rect> get onScreen => [
    for (final window in _FloatingWindowState._floating) ?window._onScreen,
  ];

  @override
  State<FloatingWindow> createState() => _FloatingWindowState();
}

class _FloatingWindowState extends State<FloatingWindow> {
  static final _floating = <_FloatingWindowState>{};

  @override
  void initState() {
    super.initState();
    _floating.add(this);
  }

  @override
  void dispose() {
    _floating.remove(this);
    super.dispose();
  }

  /// The room it has, when last laid out.
  Size _room = Size.zero;

  /// Where a finger has it, while one does. Can be past the edges, so the
  /// window waits there for the finger to come back.
  Rect? _held;

  /// Where it is when no finger has it.
  Rect get _placed {
    final place = widget.place;
    final size = Size(
      _within(place.width, widget.smallest.width, _room.width),
      _within(place.height, widget.smallest.height, _room.height),
    );
    return Offset(
          place.x * (_room.width - size.width),
          place.y * (_room.height - size.height),
        ) &
        size;
  }

  Rect? get _onScreen {
    final box = context.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize || _room.isEmpty) return null;
    const corner = Offset(FloatingWindow.margin, FloatingWindow.margin);
    final held = _held;
    return (held == null ? _placed : _shown(held)).shift(
      box.localToGlobal(corner),
    );
  }

  static double _within(double length, double least, double most) =>
      math.min(math.max(length, least), most);

  void _move(Offset by) => setState(() => _held = (_held ?? _placed).shift(by));

  void _resize(Offset by) => setState(() {
    final held = _held ?? _placed;
    _held = Rect.fromLTWH(
      held.left,
      held.top,
      held.width + by.dx,
      held.height + by.dy,
    );
    _resizing = true;
  });
  bool _resizing = false;

  /// [held] as it can be shown: whole in the room, and not too small.
  Rect _shown(Rect held) {
    if (_resizing) {
      return Rect.fromLTWH(
        held.left,
        held.top,
        _within(held.width, widget.smallest.width, _room.width - held.left),
        _within(held.height, widget.smallest.height, _room.height - held.top),
      );
    }
    return Offset(
          _within(held.left, 0, _room.width - held.width),
          _within(held.top, 0, _room.height - held.height),
        ) &
        held.size;
  }

  void _letGo() {
    final held = _held;
    if (held == null) return;
    final at = _shown(held);
    final place = widget.place;
    double part(double from, double room, double fallback) =>
        room > 0 ? (from / room).clamp(0.0, 1.0) : fallback;
    widget.onPlaced(
      WindowPlace(
        x: part(at.left, _room.width - at.width, place.x),
        y: part(at.top, _room.height - at.height, place.y),
        // Moving it where there's little room leaves it as big as it was.
        width: _resizing ? at.width : place.width,
        height: _resizing ? at.height : place.height,
      ),
    );
    setState(() {
      _held = null;
      _resizing = false;
    });
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(FloatingWindow.margin),
    child: LayoutBuilder(
      builder: (context, constraints) {
        _room = constraints.biggest;
        final held = _held;
        return Stack(
          children: [
            Positioned.fromRect(
              rect: held == null ? _placed : _shown(held),
              child: _window(context),
            ),
          ],
        );
      },
    ),
  );

  Widget _window(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Semantics(
      container: true,
      explicitChildNodes: true,
      child: Material(
        elevation: 6,
        color: colors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: colors.outlineVariant),
        ),
        clipBehavior: Clip.antiAlias,
        // Also where nothing in it takes a touch.
        child: Listener(
          behavior: HitTestBehavior.opaque,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _strip(colors),
              Expanded(child: widget.child),
              _corner(colors),
            ],
          ),
        ),
      ),
    );
  }

  /// The room beside the strip's buttons, whose icons are then as far from the
  /// window's sides as those on a page are from the screen's.
  static const _beside = 4.0;

  Widget _strip(ColorScheme colors) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    // So it stays right under the finger.
    dragStartBehavior: DragStartBehavior.down,
    onPanUpdate: (details) => _move(details.delta),
    onPanEnd: (_) => _letGo(),
    onPanCancel: _letGo,
    child: SizedBox(
      height: FloatingWindow._stripHeight,
      child: NavigationToolbar(
        middleSpacing: 0,
        leading: Padding(
          padding: const EdgeInsets.only(left: _beside),
          child: Row(mainAxisSize: MainAxisSize.min, children: widget.start),
        ),
        middle: Tooltip(
          message: 'Drag to move the ${widget.name}',
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Container(
              width: 32,
              height: 4,
              decoration: ShapeDecoration(
                color: colors.onSurfaceVariant,
                shape: const StadiumBorder(),
              ),
            ),
          ),
        ),
        trailing: Padding(
          padding: const EdgeInsets.only(right: _beside),
          child: Row(mainAxisSize: MainAxisSize.min, children: widget.end),
        ),
      ),
    ),
  );

  Widget _corner(ColorScheme colors) => Align(
    // At the right in right-to-left languages too, as it's the corner that
    // follows the finger.
    alignment: Alignment.centerRight,
    child: Tooltip(
      message: 'Drag to make the ${widget.name} bigger or smaller',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        dragStartBehavior: DragStartBehavior.down,
        onPanUpdate: (details) => _resize(details.delta),
        onPanEnd: (_) => _letGo(),
        onPanCancel: _letGo,
        child: SizedBox(
          width: 56,
          height: FloatingWindow._cornerHeight,
          child: CustomPaint(painter: _CornerPainter(colors.onSurfaceVariant)),
        ),
      ),
    ),
  );
}

/// Two short lines across the window's corner.
class _CornerPainter extends CustomPainter {
  const _CornerPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    final corner = size.bottomRight(const Offset(-7, -7));
    for (final length in [5.0, 11.0]) {
      canvas.drawLine(
        corner.translate(-length, 0),
        corner.translate(0, -length),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_CornerPainter old) => old.color != color;
}
