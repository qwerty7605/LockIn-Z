import 'dart:math' as math;
import 'dart:ui';

/// Which part of a picture shows in a frame that seldom has its shape, such
/// as a notebook's cover. It's kept in shares of the picture instead of
/// pixels, so frames a little wider or taller show the same part.
class PicturePlace {
  const PicturePlace({
    this.x = 0,
    this.y = 0,
    this.zoom = 1,
    this.whole = false,
  });

  /// Reads a place saved by [toJson]. Anything missing or out of reach
  /// falls back to the middle, or to the nearest that's in reach.
  factory PicturePlace.fromJson(Object? json) {
    if (json is! Map<String, Object?>) return middle;
    double within(Object? value, double least, double most, double fallback) =>
        value is num && value.isFinite
        ? value.toDouble().clamp(least, most)
        : fallback;
    return PicturePlace(
      x: within(json['x'], -1, 1, 0),
      y: within(json['y'], -1, 1, 0),
      zoom: within(json['zoom'], 1, maxZoom, 1),
      whole: json['whole'] == true,
    );
  }

  /// The picture's middle, just big enough to fill the frame.
  static const middle = PicturePlace();

  /// Closer than this, the small copies kept of photos look blurred.
  static const maxZoom = 3.0;

  /// From -1, where the picture's left or top is at the frame's, to 1, where
  /// its right or bottom is.
  final double x;
  final double y;

  /// How many times bigger the picture is than it must be to fill the frame.
  final double zoom;

  /// Whether all of the picture shows, with blank sides, instead of the part
  /// the rest says.
  final bool whole;

  PicturePlace copyWith({double? x, double? y, double? zoom, bool? whole}) =>
      PicturePlace(
        x: x ?? this.x,
        y: y ?? this.y,
        zoom: zoom ?? this.zoom,
        whole: whole ?? this.whole,
      );

  /// Where all of a picture of size [picture] is, around and in a frame of
  /// size [frame] at zero.
  Rect rectIn(Size frame, Size picture) {
    final size = _sizeIn(frame, picture, zoom);
    return Offset(
          (frame.width - size.width) * (whole ? 0.5 : (x + 1) / 2),
          (frame.height - size.height) * (whole ? 0.5 : (y + 1) / 2),
        ) &
        size;
  }

  Size _sizeIn(Size frame, Size picture, double zoom) {
    if (picture.isEmpty) return frame;
    final across = frame.width / picture.width;
    final down = frame.height / picture.height;
    return picture *
        (whole ? math.min(across, down) : math.max(across, down) * zoom);
  }

  /// The part of a picture of size [picture] that shows in a frame of size
  /// [frame], in the picture's measures.
  Rect partIn(Size frame, Size picture) {
    final shown = rectIn(frame, picture);
    final scale = picture.width / shown.width;
    return Rect.fromLTWH(
      -shown.left * scale,
      -shown.top * scale,
      frame.width * scale,
      frame.height * scale,
    );
  }

  /// This place after a drag or pinch that began at [from] and is at [to],
  /// both in the frame, with the picture [zoom] times as big as fills the
  /// frame: what was under the fingers still is, as far as the picture
  /// reaches.
  PicturePlace moved({
    required Offset from,
    required Offset to,
    required double zoom,
    required Size frame,
    required Size picture,
  }) {
    if (whole || frame.isEmpty || picture.isEmpty || !zoom.isFinite) {
      return this;
    }
    final before = rectIn(frame, picture);
    final bounded = zoom.clamp(1.0, maxZoom);
    final after = _sizeIn(frame, picture, bounded);
    double along(double was, double from, double to, double old, double now) =>
        to - (from - was) / old * now;
    return PicturePlace(
      x: _place(
        along(before.left, from.dx, to.dx, before.width, after.width),
        frame.width - after.width,
        x,
      ),
      y: _place(
        along(before.top, from.dy, to.dy, before.height, after.height),
        frame.height - after.height,
        y,
      ),
      zoom: bounded,
    );
  }

  /// Where a picture that starts at [start] is, of the [room] it has, which
  /// is less than nothing for one bigger than the frame. Without any room it
  /// stays where it [was], for a frame of another shape.
  static double _place(double start, double room, double was) =>
      room > -1e-9 ? was : (start / room * 2 - 1).clamp(-1.0, 1.0);

  Map<String, Object?> toJson() => {
    'x': x,
    'y': y,
    if (zoom != 1) 'zoom': zoom,
    if (whole) 'whole': true,
  };

  @override
  bool operator ==(Object other) =>
      other is PicturePlace &&
      other.x == x &&
      other.y == y &&
      other.zoom == zoom &&
      other.whole == whole;

  @override
  int get hashCode => Object.hash(x, y, zoom, whole);

  @override
  String toString() =>
      'PicturePlace($x, $y, zoom: $zoom${whole ? ', whole' : ''})';
}
