import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';

import '../../../data/repositories/small_picture_repository.dart'
    show NotAPictureException;

/// Opens the picture that a screen changes the look of, and closes it with
/// the screen.
abstract class PictureViewModel extends ChangeNotifier {
  PictureViewModel(Future<ui.Image> picture) {
    _load(picture);
  }

  ui.Image? _picture;
  bool _failed = false;
  bool _disposed = false;

  /// The whole picture, decoded; null while it loads, or if it can't be.
  ui.Image? get picture => _picture;

  /// Whether the picture couldn't be read.
  bool get failed => _failed;

  /// Whether there's anything for [reset] to take back.
  bool get canReset;

  /// Shows the picture as it is without any changes.
  void reset();

  Future<void> _load(Future<ui.Image> picture) async {
    try {
      final loaded = await picture;
      if (_disposed) {
        loaded.dispose();
        return;
      }
      _picture = loaded;
    } catch (error, stackTrace) {
      if (_disposed) return;
      _failed = true;
      // The user may well pick a file that isn't one.
      if (error is! NotAPictureException) {
        FlutterError.reportError(
          FlutterErrorDetails(exception: error, stack: stackTrace),
        );
      }
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _picture?.dispose();
    super.dispose();
  }
}
