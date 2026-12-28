import 'dart:convert';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/domain/models/picture_place.dart';

void main() {
  // A photo on its side behind a square: a third of it is cut.
  const frame = Size(100, 100);
  const photo = Size(300, 200);

  void expectRect(Rect rect, Rect expected) {
    for (final (actual, wanted) in [
      (rect.left, expected.left),
      (rect.top, expected.top),
      (rect.right, expected.right),
      (rect.bottom, expected.bottom),
    ]) {
      expect(actual, closeTo(wanted, 1e-9), reason: '$rect, not $expected');
    }
  }

  test('fills the frame from the middle, or from where it was put', () {
    expectRect(
      PicturePlace.middle.rectIn(frame, photo),
      const Rect.fromLTWH(-25, 0, 150, 100),
    );
    expectRect(
      PicturePlace.middle.partIn(frame, photo),
      const Rect.fromLTWH(50, 0, 200, 200),
    );
    expectRect(
      const PicturePlace(x: -1).partIn(frame, photo),
      const Rect.fromLTWH(0, 0, 200, 200),
    );
    expectRect(
      const PicturePlace(x: 1, y: 1, zoom: 2).partIn(frame, photo),
      const Rect.fromLTWH(200, 100, 100, 100),
    );
  });

  test('all of it fits when it should', () {
    const whole = PicturePlace(x: 1, y: -1, zoom: 3, whole: true);
    final rect = whole.rectIn(frame, photo);
    expectRect(
      rect,
      Rect.fromCenter(
        center: const Offset(50, 50),
        width: 100,
        height: 100 * 2 / 3,
      ),
    );
    // Where it was is kept, for when it fills the frame again.
    expect(
      whole.copyWith(whole: false),
      const PicturePlace(x: 1, y: -1, zoom: 3),
    );
  });

  test('goes where the finger does, and no further than its sides', () {
    PicturePlace drag(Offset by, {PicturePlace from = PicturePlace.middle}) =>
        from.moved(
          from: const Offset(40, 40),
          to: const Offset(40, 40) + by,
          zoom: from.zoom,
          frame: frame,
          picture: photo,
        );
    expect(drag(const Offset(10, 0)).rectIn(frame, photo).left, -15);
    // Nothing is cut above or below, so it can't go there.
    expect(drag(const Offset(0, 30)), PicturePlace.middle);
    expect(drag(const Offset(1000, 0)).x, -1);
    expect(drag(const Offset(-1000, 0)).x, 1);
    // Closer, it can go every way.
    const close = PicturePlace(zoom: 2);
    expect(drag(const Offset(-20, 30), from: close), isNot(close));
    expectRect(
      drag(const Offset(-20, 30), from: close).rectIn(frame, photo),
      const Rect.fromLTWH(-120, -20, 300, 200),
    );
  });

  test('a pinch keeps what is between the fingers there', () {
    const at = Offset(30, 60);
    final before = PicturePlace.middle.rectIn(frame, photo);
    final place = PicturePlace.middle.moved(
      from: at,
      to: at,
      zoom: 2,
      frame: frame,
      picture: photo,
    );
    expect(place.zoom, 2);
    final after = place.rectIn(frame, photo);
    expect(
      (at.dx - after.left) / after.width,
      closeTo((at.dx - before.left) / before.width, 1e-9),
    );
    expect(
      (at.dy - after.top) / after.height,
      closeTo((at.dy - before.top) / before.height, 1e-9),
    );
    // Neither blank sides, nor a blur.
    PicturePlace zoomed(double zoom) =>
        place.moved(from: at, to: at, zoom: zoom, frame: frame, picture: photo);
    expect(zoomed(0.1).zoom, 1);
    expect(zoomed(70).zoom, PicturePlace.maxZoom);
    expect(zoomed(double.nan), place);
    expect(zoomed(double.infinity), place);
    for (final zoom in [0.1, 1.0, 1.7, 70.0]) {
      final shown = zoomed(zoom).rectIn(frame, photo);
      expect(shown.left, lessThanOrEqualTo(1e-9));
      expect(shown.top, lessThanOrEqualTo(1e-9));
      expect(shown.right, greaterThanOrEqualTo(100 - 1e-9));
      expect(shown.bottom, greaterThanOrEqualTo(100 - 1e-9));
    }
  });

  test('all of it stays put, and so does a picture without a size', () {
    const whole = PicturePlace(whole: true);
    PicturePlace pulled(PicturePlace place, Size picture) => place.moved(
      from: Offset.zero,
      to: const Offset(20, 20),
      zoom: 2,
      frame: frame,
      picture: picture,
    );
    expect(pulled(whole, photo), whole);
    expect(pulled(PicturePlace.middle, Size.zero), PicturePlace.middle);
  });

  test('is saved and read back, and anything else is put right', () {
    PicturePlace again(PicturePlace place) =>
        PicturePlace.fromJson(jsonDecode(jsonEncode(place.toJson())));
    for (final place in const [
      PicturePlace.middle,
      PicturePlace(x: -0.5, y: 0.25, zoom: 1.5),
      PicturePlace(x: 1, y: -1, zoom: 3, whole: true),
    ]) {
      expect(again(place), place);
    }
    for (final json in <Object?>[
      null,
      7,
      'middle',
      <Object?>[],
      <String, Object?>{},
      {'x': 'left', 'y': null, 'zoom': '2', 'whole': 'yes'},
      {'x': double.nan, 'y': double.infinity, 'zoom': double.nan},
      {'zoom': -5},
      {'zoom': 0},
    ]) {
      expect(PicturePlace.fromJson(json), PicturePlace.middle, reason: '$json');
    }
    expect(
      PicturePlace.fromJson(const {'x': -1e300, 'y': 9, 'zoom': 1e300}),
      const PicturePlace(x: -1, y: 1, zoom: PicturePlace.maxZoom),
    );
  });
}
