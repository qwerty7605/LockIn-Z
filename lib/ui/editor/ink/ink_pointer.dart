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
    this.wantsEraser = false,
    this.sideButton = false,
    this.hitRadius = 12,
    this.pixel = 0.5,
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
      wantsEraser: event.kind == PointerDeviceKind.invertedStylus,
      sideButton:
          event.kind == PointerDeviceKind.stylus &&
          event.buttons & (kPrimaryStylusButton | kSecondaryStylusButton) != 0,
      hitRadius: _touchRadius / scale,
      pixel: 1 / scale,
    );
  }

  /// The same pointer at [x], [y] on another page, shown at [scale]
  /// (widget pixels per page point).
  InkPointer onAnotherPage(double x, double y, double scale) => InkPointer(
    pointer: pointer,
    kind: kind,
    x: x,
    y: y,
    timeStamp: timeStamp,
    pressure: pressure,
    tilt: tilt,
    orientation: orientation,
    wantsEraser: wantsEraser,
    sideButton: sideButton,
    hitRadius: _touchRadius / scale,
    pixel: 1 / scale,
  );

  /// How near a target, in logical pixels, a touch still counts as on it.
  static const _touchRadius = 24.0;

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

  /// Whether the pen is turned over to its eraser end.
  final bool wantsEraser;

  /// Whether the pen touched down with a button on its side held, to use
  /// the tool picked for it.
  final bool sideButton;

  /// How near a target, in page points, the pointer still counts as on
  /// it. Fingers are imprecise, so this is wider than the eye might expect.
  final double hitRadius;

  /// How big a logical pixel is, in page points, at the zoom it came at.
  final double pixel;

  bool get isPen =>
      kind == PointerDeviceKind.stylus ||
      kind == PointerDeviceKind.invertedStylus;
}
