import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

/// Scrolls a list, or pages, while something is dragged near its top or
/// bottom, so it can be let go at a place that was out of view.
class EdgeScroller {
  EdgeScroller(this._vsync);

  /// How near the list's top or bottom the finger scrolls it.
  static const _edge = 88.0;

  /// How fast it scrolls with the finger at the edge or past it, a second.
  static const _fastest = 1100.0;

  final TickerProvider _vsync;
  Ticker? _ticker;
  void Function(double by)? _scrollBy;
  Duration _scrolledAt = Duration.zero;

  /// How far the list scrolls a second: up when it's less than 0.
  double _speed = 0;

  /// Scrolls [list] if [finger], a place on the screen, is near its top or
  /// bottom, and stops if it isn't.
  void follow(Offset finger, ScrollableState list) {
    final box = list.context.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return;
    followIn(box, finger, (by) {
      final position = list.position;
      final to = (position.pixels + by).clamp(
        position.minScrollExtent,
        position.maxScrollExtent,
      );
      if (to != position.pixels) position.jumpTo(to);
    });
  }

  /// The same for anything else that shows in [view]: [scrollBy] is called
  /// with how far to scroll it, up when that's less than 0.
  void followIn(
    RenderBox view,
    Offset finger,
    void Function(double by) scrollBy,
  ) {
    _scrollBy = scrollBy;
    final height = view.size.height;
    final edge = math.min(_edge, height / 4);
    final y = view.globalToLocal(finger).dy;
    // Faster the nearer it is.
    final near = y < edge
        ? (y - edge) / edge
        : y > height - edge
        ? (y - height + edge) / edge
        : 0.0;
    _speed = near.clamp(-1, 1) * _fastest;
    if (_speed == 0) {
      stop();
    } else if (!(_ticker ??= _vsync.createTicker(_scroll)).isActive) {
      _scrolledAt = Duration.zero;
      _ticker!.start();
    }
  }

  void _scroll(Duration elapsed) {
    final passed = elapsed - _scrolledAt;
    _scrolledAt = elapsed;
    _scrollBy!(_speed * passed.inMicroseconds / Duration.microsecondsPerSecond);
  }

  /// Stops scrolling, as what was dragged is let go.
  void stop() => _ticker?.stop();

  void dispose() => _ticker?.dispose();
}
