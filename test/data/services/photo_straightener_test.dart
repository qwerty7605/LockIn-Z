import 'dart:math' show Point;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:lockin_z/data/services/photo_straightener.dart';
import 'package:lockin_z/domain/models/page_look.dart';
import 'package:lockin_z/domain/models/photo_corners.dart';

/// Where the page is in [_photo].
const _page = PhotoCorners(
  topLeft: Point(0.2, 0.1),
  topRight: Point(0.8, 0.2),
  bottomRight: Point(0.9, 0.9),
  bottomLeft: Point(0.1, 0.8),
);

/// A photo, 900 by 600, of a white page on a dark desk. The page has a
/// colored quarter at each corner: red, green, blue, then yellow, clockwise
/// from the top left.
Future<ui.Image> _photo() async {
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder)
    ..drawColor(const ui.Color(0xFF332211), ui.BlendMode.src);
  ui.Offset at(double u, double v) {
    final m = _page.fromStraight;
    final by = m[6] * u + m[7] * v + m[8];
    return ui.Offset(
      (m[0] * u + m[1] * v + m[2]) / by * 900,
      (m[3] * u + m[4] * v + m[5]) / by * 600,
    );
  }

  void box(double left, double top, double right, double bottom, int color) =>
      canvas.drawPath(
        ui.Path()..addPolygon([
          at(left, top),
          at(right, top),
          at(right, bottom),
          at(left, bottom),
        ], true),
        ui.Paint()..color = ui.Color(color),
      );

  box(0, 0, 1, 1, 0xFFFFFFFF);
  box(0.05, 0.05, 0.4, 0.4, 0xFFFF0000);
  box(0.6, 0.05, 0.95, 0.4, 0xFF00FF00);
  box(0.6, 0.6, 0.95, 0.95, 0xFF0000FF);
  box(0.05, 0.6, 0.4, 0.95, 0xFFFFFF00);
  final picture = recorder.endRecording();
  try {
    return await picture.toImage(900, 600);
  } finally {
    picture.dispose();
  }
}

/// The color of [picture] at [x], [y], as shares of its size, with each
/// part either on or off: "100" is red.
String _colorAt(img.Image picture, double x, double y) {
  final pixel = picture.getPixel(
    (x * picture.width).floor(),
    (y * picture.height).floor(),
  );
  return [
    for (final part in [pixel.r, pixel.g, pixel.b]) part > 128 ? 1 : 0,
  ].join();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const straightener = PhotoStraightener();

  test('finds the page in a photo', () async {
    final photo = await _photo();
    addTearDown(photo.dispose);

    final found = await straightener.findPage(photo);

    expect(found, isNotNull);
    for (var i = 0; i < 4; i++) {
      expect(found!.all[i].distanceTo(_page.all[i]), lessThan(0.01));
    }
  });

  test('makes a picture of the page seen straight on', () async {
    final photo = await _photo();
    addTearDown(photo.dispose);

    final jpeg = await straightener.straighten(photo, _page);

    expect(jpeg.sublist(0, 3), [0xFF, 0xD8, 0xFF]);
    final picture = img.decodeJpg(jpeg)!;
    final size = _page.straightenedSize(900, 600, maxSide: 2400);
    expect((picture.width, picture.height), (size.width, size.height));
    // Each colored quarter is where it is on the page, with white between
    // them and right up to the edges.
    expect(_colorAt(picture, 0.2, 0.2), '100');
    expect(_colorAt(picture, 0.8, 0.2), '010');
    expect(_colorAt(picture, 0.8, 0.8), '001');
    expect(_colorAt(picture, 0.2, 0.8), '110');
    for (final (x, y) in [
      (0.5, 0.5),
      (0.02, 0.5),
      (0.98, 0.5),
      (0.5, 0.02),
      (0.5, 0.98),
      (0.02, 0.02),
      (0.98, 0.98),
    ]) {
      expect(_colorAt(picture, x, y), '111', reason: 'at $x, $y');
    }
  });

  test('turns the picture with the photo', () async {
    final photo = await _photo();
    addTearDown(photo.dispose);

    // What the user sees after a quarter turn clockwise.
    final jpeg = await straightener.straighten(
      photo,
      _page.turned.beforeTurning(1),
    );

    final picture = img.decodeJpg(jpeg)!;
    expect(_colorAt(picture, 0.8, 0.2), '100');
    expect(_colorAt(picture, 0.8, 0.8), '010');
    expect(_colorAt(picture, 0.2, 0.8), '001');
    expect(_colorAt(picture, 0.2, 0.2), '110');
  });

  test('makes the page white, or black and white', () async {
    // The page in a dim yellow light, with a red line across it.
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder)
      ..drawColor(const ui.Color(0xFF332211), ui.BlendMode.src)
      ..drawRect(
        const ui.Rect.fromLTRB(100, 100, 500, 700),
        ui.Paint()..color = const ui.Color(0xFFC8B98C),
      )
      ..drawRect(
        const ui.Rect.fromLTRB(150, 392, 450, 400),
        ui.Paint()..color = const ui.Color(0xFFA03020),
      );
    expect(canvas, isNotNull);
    final drawn = recorder.endRecording();
    final photo = await drawn.toImage(600, 800);
    drawn.dispose();
    addTearDown(photo.dispose);
    const corners = PhotoCorners(
      topLeft: Point(100 / 600, 100 / 800),
      topRight: Point(500 / 600, 100 / 800),
      bottomRight: Point(500 / 600, 700 / 800),
      bottomLeft: Point(100 / 600, 700 / 800),
    );

    Future<(img.Pixel, img.Pixel)> paperAndLine(PageLook look) async {
      final picture = img.decodeJpg(
        await straightener.straighten(photo, corners, look: look),
      )!;
      return (
        picture.getPixel(picture.width ~/ 2, picture.height ~/ 4),
        picture.getPixel(
          picture.width ~/ 2,
          (picture.height * (396 - 100) / 600).round(),
        ),
      );
    }

    final (plain, _) = await paperAndLine(PageLook.photo);
    expect(plain.b, lessThan(170));

    final (white, red) = await paperAndLine(PageLook.whitePaper);
    expect([white.r, white.g, white.b], everyElement(greaterThan(245)));
    expect(red.r - red.g, greaterThan(60));

    final (gray, dark) = await paperAndLine(PageLook.blackAndWhite);
    expect([gray.r, gray.g, gray.b], everyElement(greaterThan(245)));
    expect(dark.r - dark.g, inInclusiveRange(-6, 6));
    expect(dark.r, lessThan(150));
  });

  test('shows a page with its look, small', () async {
    final photo = await _photo();
    addTearDown(photo.dispose);

    final preview = await straightener.preview(
      photo,
      _page,
      look: PageLook.whitePaper,
    );
    addTearDown(preview.dispose);

    // As big as in the photo, which is small already.
    final size = _page.straightenedSize(900, 600, maxSide: 1000);
    expect((preview.width, preview.height), (size.width, size.height));
    final pixels = (await preview.toByteData())!;
    int at(double x, double y) => pixels.getUint32(
      ((y * preview.height).floor() * preview.width +
              (x * preview.width).floor()) *
          4,
    );
    expect(at(0.5, 0.5), 0xFFFFFFFF);
    // The red quarter is still red.
    expect(at(0.2, 0.2) >>> 24, greaterThan(150));
    expect((at(0.2, 0.2) >> 16) & 0xFF, lessThan(110));
  });

  test('keeps every pixel of a photo that is straight already', () {
    final pixels = Uint8List.fromList([
      for (var i = 0; i < 6; i++) ...[i * 10, i * 20, i * 30, 255],
    ]);

    final straight = PhotoStraightener.straightened(
      pixels,
      3,
      2,
      PhotoCorners.whole,
      toWidth: 3,
      toHeight: 2,
    );

    expect(straight, [
      for (var i = 0; i < 6; i++) ...[i * 10, i * 20, i * 30],
    ]);
  });
}
