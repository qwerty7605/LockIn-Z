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
