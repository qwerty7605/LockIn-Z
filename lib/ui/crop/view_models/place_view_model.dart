import 'dart:ui';

import '../../../domain/models/picture_place.dart';
import 'picture_view_model.dart';

/// Places a picture in a frame of another shape: the user drags it, brings
/// it closer, or has all of it show. The screen gives the frame's size, and
/// points in it.
class PlaceViewModel extends PictureViewModel {
  PlaceViewModel({required this._place, required Future<Image> picture})
    : super(picture);

  PicturePlace _place;
  PicturePlace _startPlace = PicturePlace.middle;
  Offset _start = Offset.zero;

  /// How far one step for people who can't drag goes, as a share of the
  /// frame.
  static const _step = 0.1;

  PicturePlace get place => _place;

  @override
  bool get canReset => _place != PicturePlace.middle;

  @override
  void reset() => _set(PicturePlace.middle);

  /// Shows all of the picture with blank sides, or fills the frame with it
  /// again as it was.
  set whole(bool whole) => _set(_place.copyWith(whole: whole));

  /// A drag or pinch starts around [point].
  void startMove(Offset point) {
    _startPlace = _place;
    _start = point;
  }

  /// The drag or pinch is around [point] now, with the fingers [scale] times
  /// as far apart as when it started.
  void moveTo(Offset point, Size frame, {double scale = 1}) =>
      _move(_startPlace, _start, point, _startPlace.zoom * scale, frame);

  /// Makes the picture [zoom] times as big as fills the frame, around the
  /// frame's middle.
  void zoomTo(double zoom, Size frame) {
    final middle = frame.center(Offset.zero);
    _move(_place, middle, middle, zoom, frame);
  }

  /// Moves the picture one step along [direction], such as (1, 0) for right.
  void nudge(Offset direction, Size frame) {
    final by = Offset(direction.dx * frame.width, direction.dy * frame.height);
    _move(_place, Offset.zero, by * _step, _place.zoom, frame);
  }

  void _move(
    PicturePlace place,
    Offset from,
    Offset to,
    double zoom,
    Size frame,
  ) {
    final picture = this.picture;
    if (picture == null) return;
    _set(
      place.moved(
        from: from,
        to: to,
        zoom: zoom,
        frame: frame,
        picture: Size(picture.width.toDouble(), picture.height.toDouble()),
      ),
    );
  }

  void _set(PicturePlace place) {
    if (place == _place) return;
    _place = place;
    notifyListeners();
  }
}
