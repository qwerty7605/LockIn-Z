/// Where the editor's tool bar is: fixed along a side of the screen, or
/// floating over the pages. Stored by name, so values can be added but never
/// renamed.
enum ToolBarPlace { top, bottom, left, right, floating }

/// Where the user wants the tool bar, remembered on this device.
class ToolBarPreferences {
  const ToolBarPreferences({
    this.place,
    this.x = 1,
    this.y = 0.5,
    this.vertical = true,
  });

  /// Reads saved preferences. Anything missing or unknown falls back to the
  /// default.
  factory ToolBarPreferences.fromJson(Object? json) {
    const defaults = ToolBarPreferences();
    if (json is! Map<String, Object?>) return defaults;
    double fraction(Object? value, double fallback) =>
        value is num ? value.toDouble().clamp(0.0, 1.0) : fallback;
    return ToolBarPreferences(
      place: ToolBarPlace.values.asNameMap()[json['place']],
      x: fraction(json['x'], defaults.x),
      y: fraction(json['y'], defaults.y),
      vertical: switch (json['vertical']) {
        final bool vertical => vertical,
        _ => defaults.vertical,
      },
    );
  }

  /// Null until the user picks one: phones then have it at the bottom,
  /// tablets at the top.
  final ToolBarPlace? place;

  /// Where the bar floats: how far it is from the left and the top, as a
  /// part of the room it has to move, from 0 to 1. So it stays on screen
  /// whatever the screen's size.
  final double x;
  final double y;

  /// Whether the floating bar stands up rather than lying down.
  final bool vertical;

  ToolBarPreferences copyWith({
    ToolBarPlace? place,
    double? x,
    double? y,
    bool? vertical,
  }) => ToolBarPreferences(
    place: place ?? this.place,
    x: (x ?? this.x).clamp(0.0, 1.0),
    y: (y ?? this.y).clamp(0.0, 1.0),
    vertical: vertical ?? this.vertical,
  );

  Map<String, Object?> toJson() => {
    'place': place?.name,
    'x': x,
    'y': y,
    'vertical': vertical,
  };
}
