import 'dart:io';
import 'dart:typed_data';

import 'package:lockin_z/data/repositories/font_repository.dart';
import 'package:lockin_z/data/services/font_store.dart';
import 'package:lockin_z/data/services/google_fonts.dart';

/// The app's own font file.
Uint8List appFont() =>
    File('assets/fonts/NotoSans-Regular.ttf').readAsBytesSync();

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
