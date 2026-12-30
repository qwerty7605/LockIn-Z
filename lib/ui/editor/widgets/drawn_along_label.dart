import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/floating_pill.dart';
import '../view_models/drawn_along.dart';
import '../view_models/page_ink.dart';

/// How long the line is that's being drawn along the ruler, by its end, clear
/// of the hand. It stays for a moment once the line is done, to be read.
class DrawnAlongLabel extends StatefulWidget {
  const DrawnAlongLabel({
    super.key,
    required this.drawn,
    required this.words,
    required this.pageRect,
  });

  final ValueListenable<DrawnAlong?> drawn;

  /// What it says.
  final String Function(DrawnAlong drawn) words;

  /// Where a page is shown, in this widget; null if it isn't.
  final Rect? Function(PageInk page) pageRect;

  @override
  State<DrawnAlongLabel> createState() => _DrawnAlongLabelState();
}

class _DrawnAlongLabelState extends State<DrawnAlongLabel> {
  static const _stays = Duration(milliseconds: 1500);

  DrawnAlong? _shown;
  Timer? _hides;

  @override
  void initState() {
    super.initState();
    widget.drawn.addListener(_show);
  }

  @override
  void didUpdateWidget(DrawnAlongLabel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.drawn == widget.drawn) return;
    oldWidget.drawn.removeListener(_show);
    widget.drawn.addListener(_show);
  }

  @override
  void dispose() {
    widget.drawn.removeListener(_show);
    _hides?.cancel();
    super.dispose();
  }

  void _show() {
    _hides?.cancel();
    if (widget.drawn.value case final drawn?) {
      setState(() => _shown = drawn);
    } else {
      _hides = Timer(_stays, () => setState(() => _shown = null));
    }
  }

  @override
  Widget build(BuildContext context) {
    final drawn = _shown;
    final page = drawn == null ? null : widget.pageRect(drawn.page);
    if (drawn == null || page == null) return const SizedBox.shrink();
    final words = widget.words(drawn);
    return IgnorePointer(
      child: CustomSingleChildLayout(
        delegate: _ByEnd(
          page.topLeft + drawn.at * (page.width / drawn.page.width),
        ),
        child: FloatingPill(text: words, spoken: words, standsOut: true),
      ),
    );
  }
}

/// Puts the label over [end], where the finger or pen is, or beside it where
/// there's no room.
class _ByEnd extends SingleChildLayoutDelegate {
  const _ByEnd(this.end);

  final Offset end;

  /// Between them, for a fingertip.
  static const _gap = 44.0;

  /// To the sides of the view, at least.
  static const _margin = 12.0;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      constraints.loosen();

  @override
  Offset getPositionForChild(Size size, Size child) {
    var at = end - Offset(child.width / 2, _gap + child.height);
    if (at.dy < _margin) {
      // Most hands come from the right.
      final left = end.dx - _gap - child.width;
      at = Offset(
        left < _margin ? end.dx + _gap : left,
        end.dy - child.height / 2,
      );
    }
    return Offset(
      at.dx.clamp(
        _margin,
        math.max(_margin, size.width - child.width - _margin),
      ),
      at.dy.clamp(
        _margin,
        math.max(_margin, size.height - child.height - _margin),
      ),
    );
  }

  @override
  bool shouldRelayout(_ByEnd oldDelegate) => oldDelegate.end != end;
}
