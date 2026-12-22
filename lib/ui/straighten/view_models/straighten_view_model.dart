import 'dart:async';
import 'dart:math' show Point;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';

import '../../../data/repositories/photo_repository.dart';
import '../../../domain/models/photo_corners.dart';

/// Straightens a photo of a page or board: finds its corners, lets the user
/// drag them into place, and makes a picture of what's between them.
/// Positions are in logical pixels on the photo as it's shown, at a size
/// the screen gives.
class StraightenViewModel extends ChangeNotifier {
  StraightenViewModel(
    this._photos, {
    required Future<ui.Image> photo,
    PhotoCorners? corners,
  }) {
    if (corners != null) _corners = corners;
    unawaited(_load(photo, find: corners == null));
  }

  /// How near a corner, in logical pixels, a touch takes it.
  static const reach = 44.0;

  final PhotoRepository _photos;
  ui.Image? _photo;
  bool _failed = false;
  bool _looking = false;
  bool _working = false;
  bool _disposed = false;
  int _turns = 0;
  PhotoCorners _corners = PhotoCorners.whole;
  PhotoCorners? _found;

  int? _dragging;
  ui.Offset _from = ui.Offset.zero;

  /// The photo, not turned; null while it loads, or if it can't be read.
  ui.Image? get photo => _photo;

  /// Whether the photo couldn't be read.
  bool get failed => _failed;

  /// Whether it's still looking for the page.
  bool get looking => _looking;

  /// Whether the straightened picture is being made.
  bool get working => _working;

  /// How many quarter turns clockwise the photo is shown turned.
  int get turns => _turns;

  /// The corners picked, on the photo as it's shown.
  PhotoCorners get corners => _corners;

  /// Where a page was found, unless that's what is picked now.
  PhotoCorners? get otherFound => _found == _corners ? null : _found;

  /// The corner being dragged, from the top left clockwise, if one is.
  int? get dragging => _dragging;

  /// How wide the photo is for its height, as it's shown.
  double get shape {
    final photo = _photo;
    if (photo == null) return 1;
    return _turns.isEven
        ? photo.width / photo.height
        : photo.height / photo.width;
  }

  Future<void> _load(Future<ui.Image> photo, {required bool find}) async {
    final ui.Image loaded;
    try {
      loaded = await photo;
    } catch (error, stackTrace) {
      if (_disposed) return;
      _failed = true;
      _report(error, stackTrace);
      notifyListeners();
      return;
    }
    if (_disposed) {
      loaded.dispose();
      return;
    }
    _photo = loaded;
    if (find) await _find(loaded);
    if (!_disposed) notifyListeners();
  }

  Future<void> _find(ui.Image photo) async {
    _looking = true;
    notifyListeners();
    PhotoCorners? found;
    try {
      found = await _photos.findPage(photo);
    } catch (error, stackTrace) {
      // The user can still place the corners.
      _report(error, stackTrace);
    }
    _looking = false;
    if (found == null || _disposed) return;
    for (var i = 0; i < _turns; i++) {
      found = found!.turned;
    }
    _found = found;
    // Unless the user placed them meanwhile.
    if (_corners.isWhole && _dragging == null) _corners = found!;
  }

  /// Where corner [index] is on the photo shown at [size].
  ui.Offset cornerIn(int index, ui.Size size) {
    final corner = _corners.all[index];
    return ui.Offset(corner.x * size.width, corner.y * size.height);
  }

  /// The corner a touch at [point] takes, on the photo shown at [size]: the
  /// nearest within [reach]; null if none is.
  int? cornerAt(ui.Offset point, ui.Size size) {
    int? nearest;
    var distance = reach;
    for (var i = 0; i < 4; i++) {
      final away = (cornerIn(i, size) - point).distance;
      if (away > distance) continue;
      nearest = i;
      distance = away;
    }
    return nearest;
  }

  /// Starts a drag from [point], on the photo shown at [size].
  void startDrag(ui.Offset point, ui.Size size) {
    if (_working) return;
    final corner = cornerAt(point, size);
    if (corner == null) return;
    _dragging = corner;
    // It moves with the finger rather than jumping under it.
    _from = cornerIn(corner, size) - point;
    notifyListeners();
  }

  /// Moves the corner being dragged along with the finger, now at [point].
  /// It stays on the photo, and stops where the shape would fold over.
  void dragTo(ui.Offset point, ui.Size size) {
    final corner = _dragging;
    if (corner == null || size.isEmpty) return;
    final at = point + _from;
    final moved = _corners.withCorner(
      corner,
      Point(
        (at.dx / size.width).clamp(0.0, 1.0),
        (at.dy / size.height).clamp(0.0, 1.0),
      ),
    );
    if (!moved.isUsable) return;
    _corners = moved;
    notifyListeners();
  }

  /// Ends the drag.
  void endDrag() {
    if (_dragging == null) return;
    _dragging = null;
    notifyListeners();
  }

  /// Turns the photo a quarter turn clockwise, with its corners.
  void turn() {
    _turns = (_turns + 1) % 4;
    _corners = _corners.turned;
    _found = _found?.turned;
    notifyListeners();
  }

  /// Picks the whole photo.
  void pickWhole() {
    _corners = PhotoCorners.whole;
    notifyListeners();
  }

  /// Picks the page that was found.
  void pickFound() {
    if (_found case final found?) _corners = found;
    notifyListeners();
  }

  /// A picture of what's between the corners, seen straight on, as a JPEG
  /// file. Null if it can't be made, or the screen closed meanwhile.
  Future<Uint8List?> straighten() async {
    final photo = _photo;
    if (photo == null || _working) return null;
    _working = true;
    _dragging = null;
    notifyListeners();
    try {
      final straight = await _photos.straighten(
        photo,
        _corners.beforeTurning(_turns),
      );
      return _disposed ? null : straight;
    } catch (error, stackTrace) {
      _report(error, stackTrace);
      return null;
    } finally {
      _working = false;
      if (!_disposed) notifyListeners();
    }
  }

  static void _report(Object error, StackTrace stackTrace) =>
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stackTrace,
          library: 'straighten',
        ),
      );

  @override
  void dispose() {
    _disposed = true;
    _photo?.dispose();
    super.dispose();
  }
}
