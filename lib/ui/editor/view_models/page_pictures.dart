import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';

/// The images pages show, each file decoded once and kept while pages draw
/// it. Pages ask for them as they paint. When they take more than
/// [maxBytes], those no page has drawn for a while are let go, to be
/// decoded again if they come back into view.
class PagePictures extends ChangeNotifier {
  PagePictures(
    this._load, {
    this.maxBytes = 256 << 20,
    this.onError,
    Duration Function()? clock,
  }) : _now = clock ?? _stopwatch();

  final Future<ui.Image> Function(String fileId) _load;
  final int maxBytes;

  /// Told about image files that can't be read.
  final void Function(Object error, StackTrace stackTrace)? onError;

  /// How long since a picture was drawn before it may be let go: those on
  /// screen are drawn more often than this whenever the view moves.
  static const _unusedFor = Duration(seconds: 2);

  /// Least recently drawn first.
  final _pictures = <String, ui.Image>{};
  final _lastDrawn = <String, Duration>{};
  final _loading = <String>{};
  final _failed = <String>{};
  final Duration Function() _now;
  int _bytes = 0;
  bool _disposed = false;

  /// Image file [fileId], decoded, or null while it loads or if it can't be
  /// read. Starts loading it if it isn't yet; listeners hear when it's
  /// ready.
  ui.Image? operator [](String fileId) {
    final picture = _pictures.remove(fileId);
    if (picture != null) {
      _pictures[fileId] = picture;
      _lastDrawn[fileId] = _now();
      return picture;
    }
    if (!_failed.contains(fileId) && _loading.add(fileId)) {
      unawaited(_fetch(fileId));
    }
    return null;
  }

  /// Whether image file [fileId] couldn't be read.
  bool failed(String fileId) => _failed.contains(fileId);

  Future<void> _fetch(String fileId) async {
    try {
      final picture = await _load(fileId);
      if (_disposed) {
        picture.dispose();
        return;
      }
      _pictures[fileId] = picture;
      _lastDrawn[fileId] = _now();
      _bytes += _sizeOf(picture);
      _makeRoom();
    } catch (error, stackTrace) {
      if (_disposed) return;
      _failed.add(fileId);
      onError?.call(error, stackTrace);
    } finally {
      _loading.remove(fileId);
    }
    notifyListeners();
  }

  void _makeRoom() {
    final now = _now();
    for (final fileId in [..._pictures.keys]) {
      if (_bytes <= maxBytes) return;
      if (now - _lastDrawn[fileId]! < _unusedFor) return;
      final picture = _pictures.remove(fileId)!;
      _lastDrawn.remove(fileId);
      _bytes -= _sizeOf(picture);
      picture.dispose();
    }
  }

  static int _sizeOf(ui.Image picture) => picture.width * picture.height * 4;

  static Duration Function() _stopwatch() {
    final stopwatch = Stopwatch()..start();
    return () => stopwatch.elapsed;
  }

  @override
  void dispose() {
    _disposed = true;
    for (final picture in _pictures.values) {
      picture.dispose();
    }
    _pictures.clear();
    super.dispose();
  }
}
