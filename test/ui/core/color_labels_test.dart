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
}
