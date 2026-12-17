import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/services/font_file.dart';

import '../../helpers/fonts.dart';

void main() {
  test('reads a font\'s name and which characters it has', () {
    final font = FontFile(appFont());

    expect(font.name, 'Noto Sans');
    expect(font.isTrueType, isTrue);
    expect(font.covers('Señor, ½ π\n Жук'), isTrue);
    expect(font.covers('日本'), isFalse);
    expect(font.covers('🙂'), isFalse);
  });

  test('refuses files that aren\'t whole fonts', () {
    for (final bytes in [
      Uint8List(0),
      utf8.encode('Just some text, not a font at all.'),
      Uint8List.sublistView(appFont(), 0, 500),
    ]) {
      expect(() => FontFile(bytes), throwsFormatException);
    }
  });
}
