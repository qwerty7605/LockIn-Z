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
