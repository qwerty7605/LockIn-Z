import 'dart:io';

import 'package:flutter/services.dart';

import '../../domain/models/text_font.dart';
import '../services/font_file.dart';
import '../services/font_store.dart';
import '../services/google_fonts.dart';

export '../services/google_fonts.dart' show NoSuchFontException;

/// Thrown when a file can't be imported because it isn't a font.
class FontImportException implements Exception {
  const FontImportException(this.cause);

  final Object cause;

  @override
  String toString() => 'FontImportException: $cause';
}

/// Keeps the user's fonts for typed text, and lets the app draw with them.
/// Text in a font draws with the family named by the font's key.
class FontRepository {
  FontRepository(
    this._store, {
    GoogleFonts? googleFonts,
    Future<void> Function(String family, Uint8List bytes)? register,
    AssetBundle? assets,
  }) : _google = googleFonts ?? GoogleFonts(),
       _register = register ?? _load,
       _assets = assets ?? rootBundle;

  final FontStore _store;
  final GoogleFonts _google;
  final Future<void> Function(String family, Uint8List bytes) _register;
  final AssetBundle _assets;

  static const _appFont = 'assets/fonts/NotoSans-Regular.ttf';

  /// In bytes: fonts with all of Chinese and Japanese take up to 30 MB. The
  /// whole file goes in the memory.
  static const _biggestFont = 100000000;

  /// Fonts being made ready to draw with, or ready already, by key.
  final _ready = <String, Future<bool>>{};
  final _previews = <String, Future<String?>>{};

  static Future<void> _load(String family, Uint8List bytes) => (FontLoader(
    family,
  )..addFont(Future.value(ByteData.sublistView(bytes)))).load();

  /// The user's fonts, by name.
  Future<List<TextFont>> fonts() async =>
      [for (final key in await _store.keys()) ?TextFont.fromKey(key)]
        ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));

  /// Makes the font with [key] ready to draw with, downloading it again if
  /// it's from Google Fonts and not on this phone. Returns whether it is;
  /// until then its text shows in the app's own font.
  Future<bool> ensureReady(String key) =>
      _ready[key] ??= _prepare(key).then((ready) {
        // Tried again next time.
        if (!ready) _ready.remove(key);
        return ready;
      });

  Future<bool> _prepare(String key) async {
    final font = TextFont.fromKey(key);
    if (font == null) return false;
    var bytes = await _store.read(key);
    if (bytes == null) {
      if (!font.isGoogle) return false;
      try {
        bytes = await _google.download(font.name);
        FontFile(bytes);
      } on Exception {
        // No internet, most likely.
        return false;
      }
      await _store.write(key, bytes);
    }
    await _register(key, bytes);
    return true;
  }

  /// Downloads the font called [name] from Google Fonts. Throws
  /// [NoSuchFontException] if there's none.
  Future<TextFont> download(String name) async {
    final bytes = await _google.download(name);
    FontFile(bytes);
    return _keep(TextFont.google(name), bytes);
  }

  /// Keeps a copy of the font file at [path]. Throws [FontImportException]
  /// if it isn't a font the app can use.
  Future<TextFont> import(String path) async {
    if (await File(path).length() > _biggestFont) {
      throw const FontImportException('Too big');
    }
    final bytes = await File(path).readAsBytes();
    final FontFile file;
    try {
      file = FontFile(bytes);
    } on FormatException catch (error) {
      throw FontImportException(error);
    }
    return _keep(TextFont.imported(file.name), bytes);
  }

  Future<TextFont> _keep(TextFont font, Uint8List bytes) async {
    await _store.write(font.key, bytes);
    await _register(font.key, bytes);
    _ready[font.key] = Future.value(true);
    return font;
  }

  /// Deletes [font]. Text in it shows in the app's own font once the app
  /// restarts.
  Future<void> delete(TextFont font) async {
    _ready.remove(font.key);
    await _store.delete(font.key);
  }

  /// A family to show the name of Google font [name] in, from a tiny
  /// download with only those letters; null if that fails.
  Future<String?> preview(String name) => _previews[name] ??= () async {
    final family = 'preview:$name';
    try {
      await _register(family, await _google.download(name, onlyFor: name));
      return family;
    } on Exception {
      _previews.remove(name);
      return null;
    }
  }();

  /// The file of the font with [key], or of the app's own if that's null
  /// or the font isn't here.
  Future<Uint8List> bytesOf(String? key) async {
    final bytes = key == null ? null : await _store.read(key);
    if (bytes != null) return bytes;
    return Uint8List.sublistView(await _assets.load(_appFont));
  }
}
