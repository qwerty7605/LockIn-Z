import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';

import '../../../domain/models/page_image.dart';

/// What dragging on the crop frame takes: a corner or side, which moves
/// that way, or the inside, which moves the whole frame.
enum CropHandle {
  topLeft,
  top,
  topRight,
  right,
  bottomRight,
  bottom,
  bottomLeft,
  left,
  inside;

  bool get _movesLeft => this == topLeft || this == left || this == bottomLeft;
  bool get _movesRight =>
      this == topRight || this == right || this == bottomRight;
  bool get _movesTop => this == topLeft || this == top || this == topRight;
  bool get _movesBottom =>
      this == bottomLeft || this == bottom || this == bottomRight;
}

/// Crops a picture: the user drags the frame's corners and sides to pick
/// the part to keep, or drags inside the frame to move it. Positions are
/// in logical pixels on the picture as it's shown, at a size the screen
/// gives.
class CropViewModel extends ChangeNotifier {
  CropViewModel({required this._crop, required Future<ui.Image> picture}) {
    _load(picture);
  }

  /// The smallest share of the picture's width or height the frame keeps.
  static const minShare = 0.05;

  /// How near a corner or side, in logical pixels, a touch takes it.
  static const reach = 24.0;

  ImageCrop _crop;
  ui.Image? _picture;
  bool _failed = false;
  bool _disposed = false;

  CropHandle? _handle;
  ui.Offset _start = ui.Offset.zero;
  ImageCrop _startCrop = ImageCrop.whole;

  /// The part of the picture kept.
  ImageCrop get crop => _crop;

  /// The whole picture, decoded; null while it loads, or if it can't be.
  ui.Image? get picture => _picture;

  /// Whether the picture couldn't be read.
  bool get failed => _failed;

  /// What the drag in progress moves, if one is.
  CropHandle? get dragging => _handle;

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
      FlutterError.reportError(
        FlutterErrorDetails(exception: error, stack: stackTrace),
      );
    }
    notifyListeners();
  }

  /// The frame around the part kept, on the picture shown at [size].
  ui.Rect frameIn(ui.Size size) => ui.Rect.fromLTRB(
    _crop.left * size.width,
    _crop.top * size.height,
    _crop.right * size.width,
    _crop.bottom * size.height,
  );

  /// What a touch at [point], on the picture shown at [size], takes: the
  /// nearest corner within [reach], else the nearest side, else the inside
  /// of the frame; null outside it.
  CropHandle? handleAt(ui.Offset point, ui.Size size) {
    final frame = frameIn(size);
    CropHandle? nearest;
    var distance = reach;
    void consider(CropHandle handle, double away) {
      if (away > distance) return;
      nearest = handle;
      distance = away;
    }

    consider(CropHandle.topLeft, (point - frame.topLeft).distance);
    consider(CropHandle.topRight, (point - frame.topRight).distance);
    consider(CropHandle.bottomRight, (point - frame.bottomRight).distance);
    consider(CropHandle.bottomLeft, (point - frame.bottomLeft).distance);
    if (nearest != null) return nearest;
    if (point.dx >= frame.left && point.dx <= frame.right) {
      consider(CropHandle.top, (point.dy - frame.top).abs());
      consider(CropHandle.bottom, (point.dy - frame.bottom).abs());
    }
    if (point.dy >= frame.top && point.dy <= frame.bottom) {
      consider(CropHandle.left, (point.dx - frame.left).abs());
      consider(CropHandle.right, (point.dx - frame.right).abs());
    }
    if (nearest != null) return nearest;
    return frame.contains(point) ? CropHandle.inside : null;
  }

  /// Starts a drag from [point], on the picture shown at [size].
  void startDrag(ui.Offset point, ui.Size size) {
    _handle = handleAt(point, size);
    _start = point;
    _startCrop = _crop;
    notifyListeners();
  }

  /// Moves what the drag took as far as the drag has gone, to [point]. The
  /// frame stays on the picture and keeps at least [minShare] of it.
  void dragTo(ui.Offset point, ui.Size size) {
    final handle = _handle;
    if (handle == null || size.isEmpty) return;
    final dx = (point.dx - _start.dx) / size.width;
    final dy = (point.dy - _start.dy) / size.height;
    final from = _startCrop;
    var ImageCrop(:left, :top, :right, :bottom) = from;
    if (handle == CropHandle.inside) {
      final x = dx.clamp(-from.left, 1 - from.right);
      final y = dy.clamp(-from.top, 1 - from.bottom);
      left += x;
      right += x;
      top += y;
      bottom += y;
    } else {
      if (handle._movesLeft) {
        left = (from.left + dx).clamp(0, math.max(0, from.right - minShare));
      }
      if (handle._movesRight) {
        right = (from.right + dx).clamp(math.min(1, from.left + minShare), 1);
      }
      if (handle._movesTop) {
        top = (from.top + dy).clamp(0, math.max(0, from.bottom - minShare));
      }
      if (handle._movesBottom) {
        bottom = (from.bottom + dy).clamp(math.min(1, from.top + minShare), 1);
      }
    }
    _crop = ImageCrop(left, top, right, bottom);
    notifyListeners();
  }

  /// Ends the drag.
  void endDrag() {
    if (_handle == null) return;
    _handle = null;
    notifyListeners();
  }

  /// Keeps the whole picture again.
  void reset() {
    _crop = ImageCrop.whole;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _picture?.dispose();
    super.dispose();
  }
}
