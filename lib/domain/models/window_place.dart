import 'package:flutter/foundation.dart';

/// Where a window that floats over the app is, and how big, as the user left
/// it on this device.
@immutable
class WindowPlace {
  const WindowPlace({
    this.x = 1,
    this.y = 0.85,
    required this.width,
    required this.height,
  });

  /// Reads a saved place. What's missing or can't be is as in [or].
  factory WindowPlace.fromJson(Object? json, {required WindowPlace or}) {
    if (json is! Map<String, Object?>) return or;
    double part(Object? value, double fallback) =>
        value is num ? value.toDouble().clamp(0.0, 1.0) : fallback;
    double length(Object? value, double fallback) =>
        value is num ? value.toDouble().clamp(shortest, longest) : fallback;
    return WindowPlace(
      x: part(json['x'], or.x),
      y: part(json['y'], or.y),
      width: length(json['width'], or.width),
      height: length(json['height'], or.height),
    );
  }

  /// How far it is from the left and the top, as a part of the room it has to
  /// move, from 0 to 1. So it stays on screen whatever the screen's size.
  final double x;
  final double y;

  /// How big it is, unless there's less room.
  final double width;
  final double height;

  static const shortest = 100.0;
  static const longest = 4000.0;

  WindowPlace copyWith({double? x, double? y, double? width, double? height}) =>
      WindowPlace(
        x: x ?? this.x,
        y: y ?? this.y,
        width: width ?? this.width,
        height: height ?? this.height,
      );

  Map<String, Object?> toJson() => {
    'x': x,
    'y': y,
    'width': width,
    'height': height,
  };

  @override
  bool operator ==(Object other) =>
      other is WindowPlace &&
      other.x == x &&
      other.y == y &&
      other.width == width &&
      other.height == height;

  @override
  int get hashCode => Object.hash(x, y, width, height);

  @override
  String toString() => 'WindowPlace($x, $y, $width × $height)';
}
