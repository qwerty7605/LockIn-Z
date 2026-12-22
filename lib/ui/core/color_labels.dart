import '../../domain/models/color_palettes.dart';

final _hexDigits = RegExp(r'^[0-9a-fA-F]{6}$');

/// Reads a color written in hex, like `#1E88E5`, `1e88e5` or `#18E`, as
/// opaque 32-bit ARGB. Returns null if [text] isn't one.
int? parseHexColor(String text) {
  var hex = text.trim();
  if (hex.startsWith('#')) hex = hex.substring(1);
  if (hex.length == 3) {
    hex = hex.split('').map((digit) => '$digit$digit').join();
  }
  if (!_hexDigits.hasMatch(hex)) return null;
  return 0xFF000000 | int.parse(hex, radix: 16);
}

/// Writes [color] in hex, like `#1E88E5`, leaving out its alpha.
String formatHexColor(int color) =>
    '#${(color & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';

/// A name for [color] to show and read aloud: its name in the first preset
/// palette that has it, or else its hex.
String colorName(int color) {
  for (final palette in colorPalettes) {
    for (final named in palette.colors) {
      if (named.value == color) return named.name;
    }
  }
  return formatHexColor(color);
}

/// A name for [color] in everyday words: its name in a preset palette, or
/// else the color it's closest to, such as "Blue" or "Light green".
String everydayColorName(int color) {
  for (final palette in colorPalettes) {
    for (final named in palette.colors) {
      if (named.value == color) return named.name;
    }
  }
  final r = (color >> 16 & 0xFF) / 255;
  final g = (color >> 8 & 0xFF) / 255;
  final b = (color & 0xFF) / 255;
  final most = [r, g, b].reduce((x, y) => x > y ? x : y);
  final least = [r, g, b].reduce((x, y) => x < y ? x : y);
  final lightness = (most + least) / 2;
  final chroma = most - least;
  // How colorful it is for how light it is, so pale tints still count.
  final saturation = chroma == 0
      ? 0.0
      : chroma / (1 - (2 * lightness - 1).abs());
  if (chroma < 0.04 || saturation < 0.15) {
    return lightness < 0.15
        ? 'Black'
        : lightness > 0.9
        ? 'White'
        : 'Gray';
  }
  var hue = most == r
      ? 60 * (((g - b) / chroma) % 6)
      : most == g
      ? 60 * ((b - r) / chroma + 2)
      : 60 * ((r - g) / chroma + 4);
  if (hue < 0) hue += 360;
  final family = switch (hue) {
    < 15 || >= 340 => 'red',
    < 40 => lightness < 0.4 ? 'brown' : 'orange',
    < 70 => 'yellow',
    < 165 => 'green',
    < 195 => 'teal',
    < 255 => 'blue',
    < 290 => 'purple',
    _ => 'pink',
  };
  final shade = lightness > 0.75
      ? 'Light $family'
      : lightness < 0.25
      ? 'Dark $family'
      : family;
  return shade[0].toUpperCase() + shade.substring(1);
}
