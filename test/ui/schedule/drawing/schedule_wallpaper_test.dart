import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/domain/models/class_schedule.dart';
import 'package:lockin_z/domain/models/schedule_designs.dart';
import 'package:lockin_z/ui/schedule/drawing/schedule_pen.dart';
import 'package:lockin_z/ui/schedule/widgets/schedule_picture.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/fonts.dart';
import '../../../helpers/schedules.dart';

/// The colors of a picture's pixels.
class _Pixels {
  _Pixels(this.width, this.height, this._data);

  final int width;
  final int height;
  final ByteData _data;

  static Future<_Pixels> of(Uint8List png) async {
    final codec = await ui.instantiateImageCodec(png);
    final image = (await codec.getNextFrame()).image;
    codec.dispose();
    final data = (await image.toByteData())!;
    final pixels = _Pixels(image.width, image.height, data);
    image.dispose();
    return pixels;
  }

  /// Whether the pixels at [x], [y] here and at [otherX], [otherY] in
  /// [other] look the same.
  bool isLike(int x, int y, _Pixels other, int otherX, int otherY) {
    final at = 4 * (y * width + x);
    final otherAt = 4 * (otherY * other.width + otherX);
    for (var i = 0; i < 4; i++) {
      final less = _data.getUint8(at + i) - other._data.getUint8(otherAt + i);
      if (less.abs() > 12) return false;
    }
    return true;
  }

  bool isSolid(int x, int y) => _data.getUint8(4 * (y * width + x) + 3) == 255;
}

/// A photo of a sky over a sea.
Future<OpenedPhoto> photoOfSea() async {
  const side = 300.0;
  final recorder = ui.PictureRecorder();
  Canvas(recorder)
    ..drawRect(
      const Rect.fromLTWH(0, 0, side, side),
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFF7FB6E6), Color(0xFFF6D7B0)],
        ).createShader(const Rect.fromLTWH(0, 0, side, side)),
    )
    ..drawRect(
      const Rect.fromLTWH(0, side * 0.6, side, side * 0.4),
      Paint()..color = const Color(0xFF1F5F7A),
    );
  final picture = recorder.endRecording();
  final image = await picture.toImage(side.round(), side.round());
  picture.dispose();
  return OpenedPhoto.of(image);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadRealFonts);

  // As large as the picture beside it on a phone that shows wallpapers 1.25
  // times as large as its screen, which cuts 60 pixels off at the sides and
  // 120 at the top and the bottom.
  const seen = (480, 960);
  const whole = (600, 1200);
  const zoom = 1.25;
  const left = 60;
  const top = 120;

  for (final backdrop in ScheduleBackdrop.values) {
    test('phones cut only background off a wallpaper with '
        '${backdrop.name} behind it', () async {
      final photo = backdrop == ScheduleBackdrop.photo
          ? await photoOfSea()
          : null;
      final designs = [for (final each in scheduleTemplates) each.design];
      final design = designs.firstWhere(
        (each) => each.backdrop == backdrop,
        orElse: () => classicDesign.copyWith(backdrop: backdrop),
      );
      final schedule = sampleSchedule.copyWith(
        look: ScheduleLook(design: design),
      );
      final picture = await _Pixels.of(
        await schedulePng(schedule, photo: photo, pixels: seen),
      );
      final wallpaper = await _Pixels.of(
        await schedulePng(schedule, photo: photo, pixels: whole, zoom: zoom),
      );
      expect((picture.width, picture.height), seen);
      expect((wallpaper.width, wallpaper.height), whole);

      // What can be seen is the picture as it was in the app.
      var others = 0;
      for (var y = 0; y < picture.height; y++) {
        for (var x = 0; x < picture.width; x++) {
          if (!picture.isLike(x, y, wallpaper, left + x, top + y)) others++;
        }
      }
      expect(others, lessThan(picture.width * picture.height * 0.002));

      // Around it, there's no empty edge, and nobody sees where it ends:
      // the last pixels on both sides of each edge are alike.
      for (var y = 0; y < wallpaper.height; y++) {
        for (var x = 0; x < wallpaper.width; x++) {
          if (!wallpaper.isSolid(x, y)) fail('$x, $y is see-through');
        }
      }
      var seams = 0;
      final (right, bottom) = (left + picture.width, top + picture.height);
      for (var y = 0; y < wallpaper.height; y++) {
        if (!wallpaper.isLike(left - 1, y, wallpaper, left, y)) seams++;
        if (!wallpaper.isLike(right, y, wallpaper, right - 1, y)) seams++;
      }
      for (var x = 0; x < wallpaper.width; x++) {
        if (!wallpaper.isLike(x, top - 1, wallpaper, x, top)) seams++;
        if (!wallpaper.isLike(x, bottom, wallpaper, x, bottom - 1)) seams++;
      }
      expect(seams, lessThan(2 * (wallpaper.width + wallpaper.height) * 0.01));
    });
  }
}
