import 'dart:async';
import 'dart:math' show Point;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';

import '../../../data/repositories/photo_repository.dart';
import '../../../domain/models/page_look.dart';
import '../../../domain/models/photo_corners.dart';

/// What the user picked of a photo: the corners of the page in it, on the
/// photo turned [turns] quarter turns clockwise, and how the page looks.
typedef PickedPage = ({PhotoCorners corners, int turns, PageLook look});

/// Straightens a photo of a page or board: finds its corners, lets the user
/// drag them into place and pick how the page looks, and makes a picture of
/// what's between them. Positions are in logical pixels on the photo as it's
/// shown, at a size the screen gives.
class StraightenViewModel extends ChangeNotifier {
  /// Starts with [corners] picked on the photo turned [turns] quarter turns
  /// clockwise, or else with the page it finds, and with [look]. If it
  /// [remembersLook], it starts with the look picked last instead, and the
  /// next photo starts with the one used now.
  StraightenViewModel(
    this._photos, {
    required Future<ui.Image> photo,
    PhotoCorners? corners,
    this._turns = 0,
    this._look = PageLook.photo,
    this._remembersLook = false,
  }) {
    if (corners != null) _corners = corners;
    unawaited(_load(photo, find: corners == null));
  }

  /// How near a corner, in logical pixels, a touch takes it.
  static const reach = 44.0;

  final PhotoRepository _photos;
  final bool _remembersLook;
  ui.Image? _photo;
  bool _failed = false;
  bool _looking = false;
  bool _working = false;
  bool _disposed = false;
  int _turns;
  PhotoCorners _corners = PhotoCorners.whole;
  PhotoCorners? _found;
  PageLook _look;
  ui.Image? _preview;
  bool _previewing = false;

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

  /// How the page looks once it's straightened.
  PageLook get look => _look;

  /// The page with [look], small, to show over the photo between the
  /// corners. Null while it's made, and if it looks as it does in the photo.
  ui.Image? get preview => _preview;

  /// What's picked now.
  PickedPage get picked => (corners: _corners, turns: _turns, look: _look);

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
      if (_remembersLook) _look = await _photos.look();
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
    if (!_disposed) _changed();
  }

  /// Shows the page with its look anew, once what's picked has changed.
  void _changed() {
    _preview?.dispose();
    _preview = null;
    notifyListeners();
    unawaited(_makePreview());
  }

  Future<void> _makePreview() async {
    // It goes on with what's picked then.
    if (_previewing) return;
    _previewing = true;
    try {
      while (!_disposed && _preview == null && _look != PageLook.photo) {
        final photo = _photo;
        if (photo == null || _looking || _dragging != null) return;
        final now = picked;
        final made = await _photos.preview(
          photo,
          now.corners.beforeTurning(now.turns),
          look: now.look,
        );
        if (_disposed || _dragging != null || picked != now) {
          made.dispose();
          continue;
        }
        _preview = made;
        notifyListeners();
      }
    } catch (error, stackTrace) {
      // The photo shows as it is.
      if (!_disposed) _report(error, stackTrace);
    } finally {
      _previewing = false;
    }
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
    _changed();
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
    _changed();
  }

  /// Turns the photo a quarter turn clockwise, with its corners.
  void turn() {
    _turns = (_turns + 1) % 4;
    _corners = _corners.turned;
    _found = _found?.turned;
    _changed();
  }

  /// Picks the whole photo.
  void pickWhole() {
    _corners = PhotoCorners.whole;
    _changed();
  }

  /// Picks the page that was found.
  void pickFound() {
    if (_found case final found?) _corners = found;
    _changed();
  }

  /// Gives the page [look].
  void setLook(PageLook look) {
    if (look == _look) return;
    _look = look;
    _changed();
  }

  /// A picture of what's between the corners, seen straight on, with the look
  /// picked, as a JPEG file. Null if it can't be made, or the screen closed
  /// meanwhile.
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
        look: _look,
      );
      if (_remembersLook) await _photos.setLook(_look);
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
    _preview?.dispose();
    super.dispose();
  }
}
