import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/ui/core/color_labels.dart';

void main() {
  test('reads hex colors with or without # and in short form', () {
    expect(parseHexColor('#1E88E5'), 0xFF1E88E5);
    expect(parseHexColor(' 1e88e5 '), 0xFF1E88E5);
    expect(parseHexColor('#18e'), 0xFF1188EE);
  });

  test('rejects what is not a hex color', () {
    for (final text in ['', '#', '#12345', '#1234567', 'GGGGGG', '#FF1E88E5']) {
      expect(parseHexColor(text), isNull, reason: text);
    }
  });

  test('writes colors as six hex digits', () {
    expect(formatHexColor(0xFF1E88E5), '#1E88E5');
    expect(formatHexColor(0xFF000A0B), '#000A0B');
  });

  test('names preset colors, and others by their hex', () {
    expect(colorName(0xFFD32F2F), 'Red');
    expect(colorName(0xFF123456), '#123456');
  });

  test('names any color in everyday words', () {
    expect(everydayColorName(0xFF1E5BD8), 'Blue');
    expect(everydayColorName(0xFF1B1B1F), 'Black');
    expect(everydayColorName(0xFFFAFAFA), 'White');
    expect(everydayColorName(0xFF808080), 'Gray');
    expect(everydayColorName(0xFFF57C00), 'Orange');
    expect(everydayColorName(0xFF6D4C41), 'Brown');
    expect(everydayColorName(0xFFC8E6C9), 'Light green');
    expect(everydayColorName(0xFF1A237E), 'Navy');
    expect(everydayColorName(0xFF10206A), 'Dark blue');
    expect(everydayColorName(0xFFFFE135), 'Highlighter yellow');
    expect(everydayColorName(0xFFF2D02A), 'Yellow');
    expect(everydayColorName(0xFF7B1FA2), 'Purple');
    expect(everydayColorName(0xFFE91E63), 'Pink');
  });
}
