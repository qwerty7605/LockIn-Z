import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/ui/core/readable_color.dart';
import 'package:lockin_z/ui/core/themes/app_theme.dart';

void main() {
  const white = Color(0xFFFFFFFF);

  test('dark text on pastels, white on deep colors', () {
    expect(textOn(AppTheme.blush), textInk);
    expect(textOn(AppTheme.lilac), textInk);
    expect(textOn(const Color(0xFF3B2449)), white);
  });

  test('a color made lighter or darker stays that color', () {
    const blue = Color(0xFF1E5BD8);
    for (final luminance in [0.05, 0.176, 0.5]) {
      final shade = shadeOf(blue, luminance);
      expect(shade.computeLuminance(), closeTo(luminance, 0.01));
      expect(shade.b, greaterThan(shade.g));
      expect(shade.g, greaterThan(shade.r));
    }
    // Black and white have no color to keep.
    for (final gray in [const Color(0xFF000000), white]) {
      final shade = shadeOf(gray, 0.176);
      expect(shade.computeLuminance(), closeTo(0.176, 0.01));
      expect(shade.r, closeTo(shade.b, 0.01));
    }
  });

  test('a soft fill is as light or dark as asked', () {
    const blue = Color(0xFF1E5BD8);
    const dark = Color(0xFF121212);
    expect(softFill(blue, white, 0.76).computeLuminance(), closeTo(0.76, 0.01));
    expect(
      softFill(blue, dark, 0.047).computeLuminance(),
      closeTo(0.047, 0.005),
    );
    // Yellow is lighter than that all by itself.
    const yellow = Color(0xFFFFEB3B);
    expect(softFill(yellow, white, 0.76), Color.lerp(white, yellow, 0.5));
  });

  test('a light color is darkened just enough to read', () {
    const orange = Color(0xFFF57C00);
    final shade = readableShade(orange, white);

    expect(contrastOf(orange, white), lessThan(4.5));
    expect(contrastOf(shade, white), greaterThanOrEqualTo(4.5));
    expect(contrastOf(shade, white), lessThan(6));
    // A color that already reads stays as it is.
    const blue = Color(0xFF1E5BD8);
    expect(readableShade(blue, white), blue);
  });
}
