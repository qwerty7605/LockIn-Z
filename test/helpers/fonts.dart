import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:lockin_z/data/repositories/font_repository.dart';
import 'package:lockin_z/data/services/font_store.dart';
import 'package:lockin_z/data/services/google_fonts.dart';

/// Real letters and icons: the tests' own are all square, far wider than
/// what people see.
Future<void> loadRealFonts() async {
  final fonts =
      '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/'
      'material_fonts';
  final roboto = FontLoader('Roboto');
  for (final name in [
    'Regular',
    'Medium',
    'Bold',
    'Black',
    'Light',
    'Italic',
  ]) {
    final bytes = File('$fonts/Roboto-$name.ttf').readAsBytesSync();
    roboto.addFont(Future.value(ByteData.sublistView(bytes)));
  }
  await roboto.load();
  final manifest = jsonDecode(await rootBundle.loadString('FontManifest.json'));
  for (final family in (manifest as List).cast<Map<String, Object?>>()) {
    final loader = FontLoader(family['family']! as String);
    for (final font in (family['fonts']! as List).cast<Map>()) {
      loader.addFont(rootBundle.load(font['asset'] as String));
    }
    await loader.load();
  }
}

/// The app's own font file.
Uint8List appFont() =>
    File('assets/fonts/NotoSans-Regular.ttf').readAsBytesSync();

/// The start of a font called "AB", with the characters in [ranges], and no
/// shapes for them.
Uint8List smallFont(List<(int, int)> ranges) {
  const names = 44;
  const characters = names + 22;
  final data = ByteData(characters + 28 + 12 * ranges.length);
  void put(int at, List<int> numbers) {
    for (final (i, number) in numbers.indexed) {
      data.setUint16(at + 2 * i, number);
    }
  }

  put(0, [1, 0, 2]);
  // The tables: "name" and "cmap", and where they are.
  put(12, [0x6E61, 0x6D65, 0, 0, 0, names]);
  put(28, [0x636D, 0x6170, 0, 0, 0, characters]);
  // One name, the family's.
  put(names, [0, 1, 18, 3, 1, 0, 1, 4, 0, 0x41, 0x42]);
  // One list of characters, for all of Unicode.
  put(characters, [0, 1, 3, 10, 0, 12, 12]);
  data.setUint32(characters + 24, ranges.length);
  for (final (i, (start, end)) in ranges.indexed) {
    data
      ..setUint32(characters + 28 + 12 * i, start)
      ..setUint32(characters + 32 + 12 * i, end);
  }
  return data.buffer.asUint8List();
}

/// Keeps fonts in memory.
class MemoryFontStore implements FontStore {
  final files = <String, Uint8List>{};

  @override
  Future<List<String>> keys() async => files.keys.toList();

  /// They aren't in files.
  @override
  Future<String?> pathOf(String key) async => null;

  @override
  Future<Uint8List?> read(String key) async => files[key];

  @override
  Future<void> write(String key, Uint8List bytes) async => files[key] = bytes;

  @override
  Future<void> delete(String key) async => files.remove(key);
}

/// A Google Fonts where every font but those in [missing] is the app's own.
class FakeGoogleFonts implements GoogleFonts {
  final downloads = <String>[];
  final missing = <String>{};
  Object? error;

  @override
  Future<Uint8List> download(String name, {String? onlyFor}) async {
    if (error case final error?) throw error;
    if (missing.contains(name)) throw NoSuchFontException(name);
    if (onlyFor == null) downloads.add(name);
    return appFont();
  }
}

/// Fonts in memory, which draw as the test font.
FontRepository fakeFonts({
  MemoryFontStore? store,
  FakeGoogleFonts? google,
  List<String>? registered,
}) => FontRepository(
  store ?? MemoryFontStore(),
  googleFonts: google ?? FakeGoogleFonts(),
  register: (family, _) async => registered?.add(family),
);
