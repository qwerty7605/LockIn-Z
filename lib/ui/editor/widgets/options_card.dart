import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/back_closes.dart';
import '../../core/layout/window_size.dart';

/// Where a tool's options open, beside its button.
enum ToolOptionsSide {
  /// Below the button, or above it if there's no room below.
  below,

  /// To the right, for tools along the left side.
  right,

  /// To the left, for tools along the right side.
  left,
}

/// A card with [child], a tool's options, for the overlay of the
/// [RawMenuAnchor] around the tool's button. It scrolls where they're longer
/// than there's room for, and a touch elsewhere closes it, as does Back.
class OptionsCard extends StatefulWidget {
  const OptionsCard({
    super.key,
    required this.menu,
    required this.side,
    required this.onClose,
    required this.child,
  });

  final RawMenuOverlayInfo menu;
  final ToolOptionsSide side;
  final VoidCallback onClose;
  final Widget child;

  @override
  State<OptionsCard> createState() => _OptionsCardState();
}

class _OptionsCardState extends State<OptionsCard> {
  final _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Not what the page has, which leaves out the bars it's clear of.
    final screen = MediaQueryData.fromView(View.of(context));
    return CustomSingleChildLayout(
      delegate: OptionsPlace(
        button: widget.menu.anchorRect,
        side: widget.side,
        bars: screen.padding + screen.viewInsets,
      ),
      child: TapRegion(
        groupId: widget.menu.tapRegionGroupId,
        onTapOutside: (_) => widget.onClose(),
        child: BackCloses(
          onBack: widget.onClose,
          child: Material(
            color: Theme.of(context).colorScheme.surfaceContainer,
            elevation: 3,
            borderRadius: BorderRadius.circular(20),
            clipBehavior: Clip.antiAlias,
            child: Scrollbar(
              controller: _scroll,
              thumbVisibility: true,
              child: SingleChildScrollView(
                controller: _scroll,
                child: widget.child,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Puts the card with a tool's options beside the tool's button: never at
/// the very edge of the screen, with the same room to both its sides on a
/// phone, and over none of the tools.
class OptionsPlace extends SingleChildLayoutDelegate {
  const OptionsPlace({
    required this.button,
    required this.side,
    this.bars = EdgeInsets.zero,
  });

  /// Where the tool's button is on the screen.
  final Rect button;
  final ToolOptionsSide side;

  /// The phone's own bars, and its keyboard.
  final EdgeInsets bars;

  static const _width = 320.0;
  static const _widestOnPhone = 440.0;

  /// The least room to the edges of the screen.
  static const _margin = 8.0;

  /// From the button, which has 4 around it in the bar, so there's as much
  /// room to the bar as to the edges of the screen.
  static const _gap = _margin + 4;

  /// Phones have no room beside a tool, so the card is in their middle.
  static bool _isPhone(Size screen) =>
      WindowSize.fromWidth(screen.width) == WindowSize.compact;

  Rect _roomOn(Size screen) =>
      bars.deflateRect(Offset.zero & screen).deflate(_margin);

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) {
    final screen = constraints.biggest;
    final room = _roomOn(screen);
    final (width, height) = switch (side) {
      ToolOptionsSide.below => (
        math.min(_isPhone(screen) ? _widestOnPhone : _width, room.width),
        math.max(button.top - room.top, room.bottom - button.bottom) - _gap,
      ),
      ToolOptionsSide.right => (
        math.min(_width, room.right - button.right - _gap),
        room.height,
      ),
      ToolOptionsSide.left => (
        math.min(_width, button.left - room.left - _gap),
        room.height,
      ),
    };
    return BoxConstraints(
      minWidth: math.max(0, width),
      maxWidth: math.max(0, width),
      maxHeight: math.max(0, height),
    );
  }

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final room = _roomOn(size);
    final Size(:width, :height) = childSize;
    double within(double start, double from, double to) =>
        math.max(from, math.min(start, to));
    if (side == ToolOptionsSide.below) {
      final below = button.bottom + _gap;
      return Offset(
        _isPhone(size)
            ? (size.width - width) / 2
            : within(button.left, room.left, room.right - width),
        below + height <= room.bottom ? below : button.top - _gap - height,
      );
    }
    return Offset(
      side == ToolOptionsSide.right
          ? button.right + _gap
          : button.left - _gap - width,
      within(button.top, room.top, room.bottom - height),
    );
  }

  @override
  bool shouldRelayout(OptionsPlace old) =>
      button != old.button || side != old.side || bars != old.bars;
}
