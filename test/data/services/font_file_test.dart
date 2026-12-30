import 'dart:convert';
import 'dart:math';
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

  test('knows a font by its characters, in whatever order it has them', () {
    final font = FontFile(
      smallFont([(0x61, 0x63), (0x41, 0x43), (0x42, 0x5A), (0x39, 0x30)]),
    );

    expect(font.name, 'AB');
    expect(font.isTrueType, isFalse);
    expect(font.covers('ABCZ abc'), isTrue);
    for (final missing in ['@', '[', '`', 'd', '0', '5', '9', '🙂']) {
      expect(font.covers(missing), isFalse, reason: missing);
    }
    expect(FontFile(smallFont([])).covers('a'), isFalse);
  });

  test('refuses or reads any damaged font, in no time', () {
    final good = appFont();
    final random = Random(5);
    final time = Stopwatch()..start();
    for (var i = 0; i < 500; i++) {
      final bytes = Uint8List.fromList(good);
      for (var j = 0; j <= random.nextInt(40); j++) {
        // Most of it is letters' shapes; what's read here is around these.
        final at = random.nextBool() ? 300 : bytes.length;
        bytes[random.nextInt(at)] = random.nextBool()
            ? 0xFF
            : random.nextInt(256);
      }
      try {
        FontFile(bytes).covers('Señor, ½ π 日本 🙂');
      } on FormatException {
        // As it should be.
      }
    }
    expect(time.elapsed, lessThan(const Duration(seconds: 10)));
  });

  test('looks up long texts in fonts of countless characters', () {
    // As many as a font may have, none beside another.
    final font = FontFile(
      smallFont([
        for (var i = 0; i < 100000; i++) (0x20000 + 2 * i, 0x20000 + 2 * i),
      ]),
    );
    final time = Stopwatch()..start();

    expect(font.covers(String.fromCharCode(0x20000 + 199998) * 50000), isTrue);
    expect(font.covers(String.fromCharCode(0x20000 + 199997)), isFalse);

    // It took half a minute when each range was tried in turn.
    expect(time.elapsed, lessThan(const Duration(seconds: 3)));
    expect(
      () => FontFile(smallFont(List.filled(100001, (65, 66)))),
      throwsFormatException,
    );
  });
}
