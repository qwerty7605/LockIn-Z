import 'text_font.dart';

/// The letters schedules' pictures can have. All but [plain] come with the
/// app, in `assets/fonts`; the user can add their own.
class ScheduleFont {
  const ScheduleFont(
    this.key,
    this.label, {
    this.family,
    this.isBold = true,
    this.varies = false,
    this.scale = 1,
    this.height = 1.18,
    this.isScript = false,
    this.isLight = false,
    this.wordGap = 0,
  });

  final String key;
  final String label;

  /// Null for the phone's own.
  final String? family;

  /// Whether it has bold letters, or is as heavy as it should be.
  final bool isBold;

  /// Whether one file has all its weights.
  final bool varies;

  /// How much bigger its letters are set, to look as big as others'.
  final double scale;

  /// A line's height, for its letters' tails.
  final double height;

  /// Whether its letters join up, which capitals and wide spacing spoil.
  final bool isScript;

  /// Whether its strokes are so thin that a paler color makes small words
  /// hard to read.
  final bool isLight;

  /// Space to add between words, as a share of the letters' size.
  final double wordGap;

  static const plain = 'plain';
  static const soft = 'soft';
  static const modern = 'modern';
  static const tall = 'tall';
  static const thin = 'thin';
  static const headline = 'headline';
  static const elegant = 'elegant';
  static const slanted = 'slanted';
  static const script = 'script';
  static const handwriting = 'handwriting';
  static const neat = 'neat';
  static const typewriter = 'typewriter';
  static const code = 'code';
  static const slab = 'slab';
  static const smallCaps = 'smallCaps';

  static const all = [
    ScheduleFont(plain, 'Plain'),
    ScheduleFont(soft, 'Rounded', family: 'Rubik'),
    ScheduleFont(modern, 'Modern', family: 'Montserrat', scale: 0.93),
    ScheduleFont(
      tall,
      'Tall',
      family: 'Oswald',
      isBold: false,
      height: 1.3,
      scale: 1.02,
    ),
    ScheduleFont(
      thin,
      'Thin',
      family: 'Raleway',
      isBold: false,
      isLight: true,
      scale: 1.02,
    ),
    ScheduleFont(
      headline,
      'Headline',
      family: 'Abril Fatface',
      isBold: false,
      height: 1.22,
    ),
    ScheduleFont(
      elegant,
      'Elegant',
      family: 'Noto Serif Display',
      isBold: false,
      isLight: true,
      height: 1.25,
      scale: 1.04,
    ),
    ScheduleFont(
      slanted,
      'Slanted',
      family: 'Noto Serif Display Italic',
      isBold: false,
      isLight: true,
      height: 1.25,
      scale: 1.06,
    ),
    ScheduleFont(
      script,
      'Script',
      family: 'Dancing Script',
      varies: true,
      height: 1.2,
      scale: 1.2,
      isScript: true,
    ),
    ScheduleFont(
      handwriting,
      'Handwriting',
      family: 'Homemade Apple',
      isBold: false,
      isLight: true,
      height: 1.7,
      scale: 0.86,
      wordGap: 0.22,
      isScript: true,
    ),
    ScheduleFont(
      neat,
      'Neat hand',
      family: 'Coming Soon',
      isBold: false,
      isLight: true,
      height: 1.3,
      scale: 1.02,
    ),
    ScheduleFont(
      typewriter,
      'Typewriter',
      family: 'Cutive Mono',
      isBold: false,
      isLight: true,
      scale: 0.98,
    ),
    ScheduleFont(
      code,
      'Code',
      family: 'Roboto Mono',
      isBold: false,
      scale: 0.9,
      height: 1.25,
    ),
    ScheduleFont(
      slab,
      'Slab',
      family: 'Roboto Slab',
      varies: true,
      scale: 0.98,
    ),
    ScheduleFont(
      smallCaps,
      'Small capitals',
      family: 'Carrois Gothic SC',
      isBold: false,
      scale: 1.04,
    ),
  ];

  /// Whether [value] is the key of one of these or of the user's fonts.
  static bool isKey(Object? value) =>
      value is String &&
      value.length <= 200 &&
      (all.any((font) => font.key == value) || TextFont.fromKey(value) != null);

  /// The font with [key]. One of the user's draws with the family named by
  /// its key, once it's ready.
  static ScheduleFont of(String key) =>
      all.where((font) => font.key == key).firstOrNull ??
      switch (TextFont.fromKey(key)) {
        final own? => ScheduleFont(
          key,
          own.name,
          family: key,
          isBold: false,
          height: 1.35,
        ),
        null => all.first,
      };
}
