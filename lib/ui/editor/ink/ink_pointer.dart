import 'package:flutter/gestures.dart';

/// A pointer sample from a finger, pen or mouse, in page coordinates.
class InkPointer {
  const InkPointer({
    required this.pointer,
    required this.kind,
    required this.x,
    required this.y,
    required this.timeStamp,
    this.pressure,
    this.tilt = 0,
    this.orientation = 0,
  });

  /// Converts [event], whose position is in widget pixels, using [scale]
  /// (widget pixels per page point).
  factory InkPointer.fromEvent(PointerEvent event, double scale) {
    final range = event.pressureMax - event.pressureMin;
    final isPen =
        event.kind == PointerDeviceKind.stylus ||
        event.kind == PointerDeviceKind.invertedStylus;
    return InkPointer(
      pointer: event.pointer,
      kind: event.kind,
      x: event.localPosition.dx / scale,
      y: event.localPosition.dy / scale,
      timeStamp: event.timeStamp,
      pressure: isPen && range > 0
          ? ((event.pressure - event.pressureMin) / range).clamp(0.0, 1.0)
          : null,
      tilt: event.tilt,
      orientation: event.orientation,
    );
  }

  /// Identifies one touch or pen contact from down to up.
  final int pointer;
  final PointerDeviceKind kind;
  final double x;
  final double y;
  final Duration timeStamp;

  /// From 0 to 1, or null when the device doesn't sense pressure.
  final double? pressure;
  final double tilt;
  final double orientation;

  bool get isPen =>
      kind == PointerDeviceKind.stylus ||
      kind == PointerDeviceKind.invertedStylus;
}
