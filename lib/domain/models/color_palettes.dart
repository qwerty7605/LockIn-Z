/// A color with a name, for tooltips and screen readers.
class NamedColor {
  const NamedColor(this.name, this.value);

  final String name;

  /// 32-bit ARGB, always opaque.
  final int value;
}

/// Colors that go together.
class ColorPalette {
  const ColorPalette(this.name, this.colors);

  final String name;
  final List<NamedColor> colors;
}

/// The preset palettes, in the order the color picker shows them.
const colorPalettes = [
  ColorPalette('Material', [
    NamedColor('Black', 0xFF1B1B1F),
    NamedColor('Gray', 0xFF757575),
    NamedColor('Red', 0xFFD32F2F),
    NamedColor('Pink', 0xFFC2185B),
    NamedColor('Purple', 0xFF7B1FA2),
    NamedColor('Indigo', 0xFF303F9F),
    NamedColor('Blue', 0xFF1976D2),
    NamedColor('Teal', 0xFF00796B),
    NamedColor('Green', 0xFF388E3C),
    NamedColor('Light green', 0xFF689F38),
    NamedColor('Yellow', 0xFFFBC02D),
    NamedColor('Orange', 0xFFF57C00),
    NamedColor('Brown', 0xFF5D4037),
    // For dark paper.
    NamedColor('White', 0xFFFFFFFF),
  ]),
  ColorPalette('Pastel', [
    NamedColor('Rose', 0xFFF48FB1),
    NamedColor('Peach', 0xFFFFAB91),
    NamedColor('Butter', 0xFFFFE082),
    NamedColor('Mint', 0xFFA5D6A7),
    NamedColor('Aqua', 0xFF80DEEA),
    NamedColor('Sky', 0xFF90CAF9),
    NamedColor('Periwinkle', 0xFF9FA8DA),
    NamedColor('Lavender', 0xFFCE93D8),
    NamedColor('Sand', 0xFFBCAAA4),
    NamedColor('Mist', 0xFFB0BEC5),
  ]),
  // Bright, because highlighter ink is see-through.
  ColorPalette('Highlighter', [
    NamedColor('Highlighter yellow', 0xFFFFE135),
    NamedColor('Highlighter orange', 0xFFFFA726),
    NamedColor('Highlighter pink', 0xFFFF80AB),
    NamedColor('Highlighter red', 0xFFFF5252),
    NamedColor('Highlighter green', 0xFF69F0AE),
    NamedColor('Highlighter lime', 0xFFC6FF00),
    NamedColor('Highlighter blue', 0xFF40C4FF),
    NamedColor('Highlighter purple', 0xFFE040FB),
    NamedColor('Highlighter gray', 0xFFBDBDBD),
  ]),
  // Okabe and Ito's palette, which stays distinct with common kinds of color
  // blindness.
  ColorPalette('Colorblind-safe', [
    NamedColor('Black', 0xFF000000),
    NamedColor('Orange', 0xFFE69F00),
    NamedColor('Sky blue', 0xFF56B4E9),
    NamedColor('Bluish green', 0xFF009E73),
    NamedColor('Yellow', 0xFFF0E442),
    NamedColor('Blue', 0xFF0072B2),
    NamedColor('Vermilion', 0xFFD55E00),
    NamedColor('Reddish purple', 0xFFCC79A7),
  ]),
  ColorPalette('Dark', [
    NamedColor('Charcoal', 0xFF37474F),
    NamedColor('Navy', 0xFF1A237E),
    NamedColor('Deep blue', 0xFF0D47A1),
    NamedColor('Deep teal', 0xFF004D40),
    NamedColor('Forest', 0xFF1B5E20),
    NamedColor('Olive', 0xFF33691E),
    NamedColor('Rust', 0xFFBF360C),
    NamedColor('Maroon', 0xFFB71C1C),
    NamedColor('Wine', 0xFF880E4F),
    NamedColor('Plum', 0xFF4A148C),
    NamedColor('Dark brown', 0xFF3E2723),
  ]),
];
