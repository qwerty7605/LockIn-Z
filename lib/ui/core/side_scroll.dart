import 'package:material_ui/material_ui.dart';

/// A row that scrolls sideways where there's no room for all of it. It fades
/// out at an edge with more past it, so it's clear that it goes on.
class SideScroll extends StatefulWidget {
  const SideScroll({
    super.key,
    this.padding = EdgeInsets.zero,
    this.start = 0,
    required this.children,
  });

  final EdgeInsets padding;

  /// How far it's scrolled at first.
  final double start;
  final List<Widget> children;

  @override
  State<SideScroll> createState() => _SideScrollState();
}

class _SideScrollState extends State<SideScroll> {
  static const _fade = 28.0;

  late final _scroll = ScrollController(initialScrollOffset: widget.start);
  bool _moreLeft = false;
  bool _moreRight = false;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  bool _note(ScrollMetrics metrics) {
    final moreLeft = metrics.extentBefore > 1;
    final moreRight = metrics.extentAfter > 1;
    if (moreLeft != _moreLeft || moreRight != _moreRight) {
      setState(() {
        _moreLeft = moreLeft;
        _moreRight = moreRight;
      });
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    return NotificationListener<ScrollMetricsNotification>(
      onNotification: (notification) => _note(notification.metrics),
      child: NotificationListener<ScrollUpdateNotification>(
        onNotification: (notification) => _note(notification.metrics),
        child: ShaderMask(
          blendMode: BlendMode.dstIn,
          shaderCallback: (bounds) {
            const shown = Color(0xFF000000);
            const hidden = Color(0x00000000);
            final edge = (_fade / bounds.width).clamp(0.0, 0.5);
            return LinearGradient(
              colors: [
                _moreLeft ? hidden : shown,
                shown,
                shown,
                _moreRight ? hidden : shown,
              ],
              stops: [0, edge, 1 - edge, 1],
            ).createShader(bounds);
          },
          child: SingleChildScrollView(
            controller: _scroll,
            scrollDirection: Axis.horizontal,
            padding: widget.padding,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: widget.children,
            ),
          ),
        ),
      ),
    );
  }
}
