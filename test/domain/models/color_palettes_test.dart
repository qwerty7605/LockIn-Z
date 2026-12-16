import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/domain/models/color_palettes.dart';

void main() {
  test('palettes have distinct names and opaque, distinct colors', () {
    expect(
      colorPalettes.map((palette) => palette.name).toSet(),
      hasLength(colorPalettes.length),
    );
    for (final palette in colorPalettes) {
      final values = [for (final color in palette.colors) color.value];
      expect(values.toSet(), hasLength(values.length), reason: palette.name);
      for (final color in palette.colors) {
        expect(color.value >> 24, 0xFF, reason: color.name);
        expect(color.name, isNotEmpty);
      }
    }
  });

  test('the colorblind-safe palette is Okabe and Ito\'s', () {
    final palette = colorPalettes.singleWhere(
      (palette) => palette.name == 'Colorblind-safe',
    );

    expect(palette.colors.map((color) => color.value), [
      0xFF000000,
      0xFFE69F00,
      0xFF56B4E9,
      0xFF009E73,
      0xFFF0E442,
      0xFF0072B2,
      0xFFD55E00,
      0xFFCC79A7,
    ]);
  });
}
