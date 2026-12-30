import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

/// A row, or a column along [axis], that scrolls where there's no room for all
/// of it. It fades out at an edge with more past it, so it's clear that it goes
/// on.
class SideScroll extends StatefulWidget {
  const SideScroll({
    super.key,
    this.axis = Axis.horizontal,
    this.padding = EdgeInsets.zero,
    this.start = 0,
    this.showsNew = false,
    required this.children,
  });

  final Axis axis;
  final EdgeInsets padding;

  /// How far it's scrolled at first.
  final double start;

  /// Whether a child added later comes into view, if it has a key. When there
  /// are several at once, it goes back to its beginning.
  final bool showsNew;
  final List<Widget> children;

  @override
  State<SideScroll> createState() => _SideScrollState();
}

class _SideScrollState extends State<SideScroll> {
  static const _fade = 28.0;

  late final _scroll = ScrollController(initialScrollOffset: widget.start);

  /// Keeps it scrolled as it was when the fade comes and goes.
  final _view = GlobalKey();
  final _line = GlobalKey();
  bool _moreBefore = false;
  bool _moreAfter = false;

  @override
  void didUpdateWidget(SideScroll old) {
    super.didUpdateWidget(old);
    if (!widget.showsNew) return;
    final before = {for (final child in old.children) child.key};
    final added = [
      for (final child in widget.children)
        if (child.key case final key? when !before.contains(key)) key,
    ];
    if (added.isEmpty) return;
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => added.length == 1 ? _show(added.single) : _scrollTo(0),
    );
  }

  /// Scrolls to the child with [key], clear of the fade, if it's out of sight.
  void _show(Key key) {
    RenderObject? child;
    _line.currentContext?.visitChildElements((element) {
      if (element.widget.key == key) child = element.renderObject;
    });
    if (child case final child? when child.attached && _scroll.hasClients) {
      final viewport = RenderAbstractViewport.of(child);
      final atMost = viewport.getOffsetToReveal(child, 0).offset - _fade;
      final atLeast = viewport.getOffsetToReveal(child, 1).offset + _fade;
      _scrollTo(math.min(math.max(_scroll.offset, atLeast), atMost));
    }
  }

  void _scrollTo(double offset) {
    if (!mounted || !_scroll.hasClients) return;
    final position = _scroll.position;
    final to = offset.clamp(position.minScrollExtent, position.maxScrollExtent);
    if (to == position.pixels) return;
    unawaited(
      _scroll.animateTo(
        to,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      ),
    );
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  bool _note(ScrollMetrics metrics) {
    final moreBefore = metrics.extentBefore > 1;
    final moreAfter = metrics.extentAfter > 1;
    if (moreBefore != _moreBefore || moreAfter != _moreAfter) {
      setState(() {
        _moreBefore = moreBefore;
        _moreAfter = moreAfter;
      });
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final isColumn = widget.axis == Axis.vertical;
    final view = SingleChildScrollView(
      key: _view,
      controller: _scroll,
      scrollDirection: widget.axis,
      padding: widget.padding,
      child: Flex(
        key: _line,
        direction: widget.axis,
        mainAxisSize: MainAxisSize.min,
        children: widget.children,
      ),
    );
    return NotificationListener<ScrollMetricsNotification>(
      onNotification: (notification) => _note(notification.metrics),
      child: NotificationListener<ScrollUpdateNotification>(
        onNotification: (notification) => _note(notification.metrics),
        // The fade costs something with every picture on the screen, so it's
        // only there when it's needed.
        child: !_moreBefore && !_moreAfter
            ? view
            : ShaderMask(
                blendMode: BlendMode.dstIn,
                shaderCallback: (bounds) {
                  const shown = Color(0xFF000000);
                  const hidden = Color(0x00000000);
                  final length = isColumn ? bounds.height : bounds.width;
                  final edge = (_fade / length).clamp(0.0, 0.5);
                  return LinearGradient(
                    begin: isColumn
                        ? Alignment.topCenter
                        : Alignment.centerLeft,
                    end: isColumn
                        ? Alignment.bottomCenter
                        : Alignment.centerRight,
                    colors: [
                      _moreBefore ? hidden : shown,
                      shown,
                      shown,
                      _moreAfter ? hidden : shown,
                    ],
                    stops: [0, edge, 1 - edge, 1],
                  ).createShader(bounds);
                },
                child: view,
              ),
      ),
    );
  }
}
