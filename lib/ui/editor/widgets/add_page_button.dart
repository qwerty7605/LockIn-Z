import 'dart:async';

import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import 'pen_watch.dart';

/// Adds a page after the last one, below which it is. That's also where a
/// hand rests that writes the page's last lines, so what lands there while
/// [pens] write, or is there when they start, doesn't count as a tap.
class AddPageButton extends StatefulWidget {
  const AddPageButton({super.key, required this.pens, required this.onPressed});

  final PenWatch pens;
  final VoidCallback onPressed;

  @override
  State<AddPageButton> createState() => _AddPageButtonState();
}

class _AddPageButtonState extends State<AddPageButton> {
  bool _fingerDown = false;
  bool _isHand = false;

  @override
  void initState() {
    super.initState();
    widget.pens.addListener(_penLanded);
  }

  @override
  void didUpdateWidget(AddPageButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.pens == oldWidget.pens) return;
    oldWidget.pens.removeListener(_penLanded);
    widget.pens.addListener(_penLanded);
  }

  @override
  void dispose() {
    widget.pens.removeListener(_penLanded);
    super.dispose();
  }

  void _penLanded() {
    if (_fingerDown) _isHand = true;
  }

  void _down(PointerDownEvent event) {
    _fingerDown = !PenWatch.isPen(event);
    _isHand = _fingerDown && widget.pens.restsAt(event.timeStamp);
  }

  void _gone(PointerEvent event) {
    _fingerDown = false;
    // The tap, if it is one, comes right after this.
    scheduleMicrotask(() => _isHand = false);
  }

  @override
  Widget build(BuildContext context) => Listener(
    onPointerDown: _down,
    onPointerUp: _gone,
    onPointerCancel: _gone,
    child: TextButton.icon(
      icon: const Icon(LucideIcons.filePlus),
      label: const Text('Add page'),
      onPressed: () {
        if (!_isHand) widget.onPressed();
      },
    ),
  );
}
