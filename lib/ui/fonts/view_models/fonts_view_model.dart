import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../data/repositories/font_repository.dart';
import '../../../domain/models/text_font.dart';

/// The user's fonts and those Google Fonts has, to pick one for typed text.
class FontsViewModel extends ChangeNotifier {
  FontsViewModel(this._repository) {
    unawaited(_load());
  }

  final FontRepository _repository;
  List<TextFont> _fonts = const [];
  String _search = '';
  String? _downloading;
  String? _problem;
  bool _disposed = false;

  /// The user's fonts that match the search, ready to draw with.
  List<TextFont> get fonts => [
    for (final font in _fonts)
      if (_matches(font.name)) font,
  ];

  /// The fonts from Google Fonts that match the search and aren't the
  /// user's yet, by kind.
  Map<String, List<String>> get offered {
    final here = {for (final font in _fonts) font.key};
    return {
      for (final MapEntry(key: kind, value: names) in googleFontNames.entries)
        if ([
              for (final name in names)
                if (_matches(name) && !here.contains(TextFont.google(name).key))
                  name,
            ]
            case final left when left.isNotEmpty)
          kind: left,
    };
  }

  /// What's being looked for.
  String get search => _search;

  set search(String value) {
    _search = value.trim();
    _problem = null;
    notifyListeners();
  }

  /// Whether the app's own font matches the search.
  bool get showsAppFont => _matches(TextFont.appName);

  /// The name of the font being downloaded, if one is.
  String? get downloading => _downloading;

  /// What went wrong last, to show the user.
  String? get problem => _problem;

  bool _matches(String name) =>
      name.toLowerCase().contains(_search.toLowerCase());

  /// A family to show Google font [name]'s name in, or null.
  Future<String?> preview(String name) => _repository.preview(name);

  /// Downloads the font called [name], and returns it, or null if that
  /// fails.
  Future<TextFont?> download(String name) async {
    if (_downloading != null) return null;
    _downloading = name;
    _problem = null;
    notifyListeners();
    try {
      return await _repository.download(name);
    } on NoSuchFontException {
      _problem =
          'Google Fonts has no font called "$name". Check the spelling, '
          'capital letters too.';
    } on Exception {
      _problem =
          "Couldn't download $name. Check your internet connection, then "
          'try again.';
    } finally {
      _downloading = null;
      await _load();
    }
    return null;
  }

  /// Keeps the font file at [path], and returns it, or null if it isn't a
  /// font.
  Future<TextFont?> import(String path) async {
    _problem = null;
    try {
      return await _repository.import(path);
    } on FontImportException {
      _problem =
          "That file isn't a font the app can use. Pick a .ttf or "
          '.otf file.';
    } finally {
      await _load();
    }
    return null;
  }

  Future<void> delete(TextFont font) async {
    await _repository.delete(font);
    await _load();
  }

  Future<void> _load() async {
    final fonts = await _repository.fonts();
    for (final font in fonts) {
      await _repository.ensureReady(font.key);
    }
    if (_disposed) return;
    _fonts = fonts;
    notifyListeners();
  }

  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
