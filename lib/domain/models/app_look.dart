/// When the app is dark.
enum DarkLook {
  /// Always light, as the app starts.
  never,

  /// Always dark.
  always,

  /// Dark while the phone is.
  withPhone,
}

/// How the app looks: its main color, light or dark, and how big its words
/// are.
class AppLook {
  const AppLook({this.color, this.dark = DarkLook.never, this.wordSize = 1});

  /// How much bigger or smaller words can be than the phone makes them.
  static const wordSizes = [0.85, 1.0, 1.15, 1.3];

  /// The app's main color, as 32-bit ARGB; null for its own lilac and
  /// blush.
  final int? color;
  final DarkLook dark;

  /// One of [wordSizes].
  final double wordSize;

  AppLook withColor(int? color) =>
      AppLook(color: color, dark: dark, wordSize: wordSize);

  AppLook withDark(DarkLook dark) =>
      AppLook(color: color, dark: dark, wordSize: wordSize);

  AppLook withWordSize(double wordSize) =>
      AppLook(color: color, dark: dark, wordSize: _nearest(wordSize));

  Map<String, Object?> toJson() => {
    'color': ?color,
    if (dark != DarkLook.never) 'dark': dark.name,
    if (wordSize != 1) 'wordSize': wordSize,
  };

  /// Reads a saved look, keeping what's usable of a damaged one.
  factory AppLook.fromJson(Object? json) {
    if (json is! Map<String, Object?>) return const AppLook();
    final color = json['color'];
    final wordSize = json['wordSize'];
    return AppLook(
      color: color is int ? 0xFF000000 | color : null,
      dark: DarkLook.values.asNameMap()[json['dark']] ?? DarkLook.never,
      wordSize: wordSize is num ? _nearest(wordSize.toDouble()) : 1,
    );
  }

  /// The one of [wordSizes] nearest [size].
  static double _nearest(double size) => wordSizes.reduce(
    (a, b) => (a - size).abs() <= (b - size).abs() ? a : b,
  );

  @override
  bool operator ==(Object other) =>
      other is AppLook &&
      other.color == color &&
      other.dark == dark &&
      other.wordSize == wordSize;

  @override
  int get hashCode => Object.hash(color, dark, wordSize);
}
