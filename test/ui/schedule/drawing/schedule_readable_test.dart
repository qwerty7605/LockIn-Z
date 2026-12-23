import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/domain/models/class_schedule.dart';
import 'package:lockin_z/domain/models/schedule_designs.dart';
import 'package:lockin_z/domain/models/schedule_font.dart';
import 'package:lockin_z/ui/schedule/drawing/schedule_drawing.dart';
import 'package:lockin_z/ui/schedule/drawing/schedule_pen.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/fonts.dart';
import '../../../helpers/schedules.dart';

/// How much words in [ink] stand apart from what's around them on
/// [picture], from the pixels around [area]: from the worst part of it.
Future<double> contrastIn(ui.Picture picture, Rect area, Color ink) async {
  const side = 3;
  final left = area.left.floor() - side;
  final top = area.top.floor();
  final width = area.width.ceil() + 2 * side;
  final height = area.height.ceil();
  final recorder = ui.PictureRecorder();
  Canvas(recorder)
    ..translate(-left.toDouble(), -top.toDouble())
    ..drawPicture(picture);
  final crop = recorder.endRecording();
  final image = crop.toImageSync(width, height);
  final bytes = (await image.toByteData())!.buffer.asUint8List();
  image.dispose();
  crop.dispose();
  double light(int x, int y) {
    final i = (y * width + x) * 4;
    return Color.fromARGB(
      255,
      bytes[i],
      bytes[i + 1],
      bytes[i + 2],
    ).computeLuminance();
  }

  final around = <double>[
    for (var x = side; x < width - side; x++) ...[
      light(x, 0),
      light(x, height - 1),
    ],
    for (var y = 0; y < height; y++) ...[light(0, y), light(width - 1, y)],
  ]..sort();
  final words = ink.computeLuminance();
  return [
    for (final share in const [0.12, 0.5, 0.88])
      around[((around.length - 1) * share).round()],
  ].map((it) => (max(it, words) + 0.05) / (min(it, words) + 0.05)).reduce(min);
}

/// The words in [schedule]'s picture that stand apart less than [least].
Future<List<String>> faintIn(
  ClassSchedule schedule, {
  OpenedPhoto? photo,
  required double least,
}) => TestAsyncUtils.guard(() async {
  final ScheduleSize(:width, :height) = schedule.look.size;
  final size = Size(width.toDouble(), height.toDouble());
  final recorder = ui.PictureRecorder();
  final pen = paintSchedule(Canvas(recorder), size, schedule, photo: photo);
  final picture = recorder.endRecording();
  final faint = <String>[];
  for (final (:text, :area, :color, isCut: _) in pen.said) {
    final contrast = await contrastIn(picture, area, color);
    if (contrast < least) {
      faint.add('"$text" ${contrast.toStringAsFixed(1)}');
    }
  }
  picture.dispose();
  return faint;
});

/// A photo of the colors of [bands], each from its share of the height on.
Future<OpenedPhoto> bandsOf(Map<double, Color> bands) {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  for (final MapEntry(key: from, value: color) in bands.entries) {
    canvas.drawRect(
      Rect.fromLTRB(0, 780 * from, 360, 780),
      Paint()..color = color,
    );
  }
  return OpenedPhoto.of(recorder.endRecording().toImageSync(360, 780));
}

/// A photo with big squares of two colors, which is as hard as photos get.
Future<OpenedPhoto> squaresOf(Color one, Color two) {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  for (var x = 0; x < 6; x++) {
    for (var y = 0; y < 13; y++) {
      canvas.drawRect(
        Rect.fromLTWH(x * 60, y * 60, 60, 60),
        Paint()..color = (x + y).isEven ? one : two,
      );
    }
  }
  return OpenedPhoto.of(recorder.endRecording().toImageSync(360, 780));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadRealFonts);

  test("the words of the app's designs can be read", () async {
    final faint = <String>[];
    for (final ScheduleTemplate(:name, :design) in scheduleTemplates) {
      final found = await faintIn(
        sampleSchedule.copyWith(look: ScheduleLook(design: design)),
        least: 4,
      );
      faint.addAll([for (final each in found) '$name: $each']);
    }
    expect(faint, isEmpty);
  });

  test('so can those on photos, however light, dark or mixed', () async {
    final photos = {
      'a white photo': await squaresOf(Colors.white, const Color(0xFFF3E9DC)),
      'a black photo': await squaresOf(Colors.black, const Color(0xFF1B2333)),
      'black and white squares': await squaresOf(Colors.black, Colors.white),
      'bright colors': await squaresOf(
        const Color(0xFFFFC400),
        const Color(0xFF1E4FD8),
      ),
    };
    final faint = <String>[];
    for (final ScheduleTemplate(:name, :design) in scheduleTemplates) {
      // A photo can go behind any design.
      final isMadeForOne = design.backdrop == ScheduleBackdrop.photo;
      for (final MapEntry(key: what, value: photo) in photos.entries) {
        if (!isMadeForOne && what != 'black and white squares') continue;
        final found = await faintIn(
          sampleSchedule.copyWith(
            look: ScheduleLook(
              design: design.copyWith(
                backdrop: ScheduleBackdrop.photo,
                // A turned sheet's words can't be told from what's beside
                // them.
                tilt: 0,
              ),
            ),
          ),
          photo: photo,
          least: isMadeForOne ? 3 : 2.9,
        );
        faint.addAll([for (final each in found) '$name on $what: $each']);
      }
    }
    expect(faint, isEmpty);
  });

  test('a photo is only covered where words on it need that', () async {
    SchedulePen draw(ScheduleDesign design, OpenedPhoto photo) {
      final recorder = ui.PictureRecorder();
      final pen = paintSchedule(
        Canvas(recorder),
        const Size(1080, 2400),
        sampleSchedule.copyWith(look: ScheduleLook(design: design)),
        photo: photo,
      );
      recorder.endRecording().dispose();
      return pen;
    }

    // Bright only behind the classes, which are on white cards. The title
    // above them and the note below get light words instead of dark ones.
    final sunny = scheduleDesignOf('sunny')!
        .copyWith(backdrop: ScheduleBackdrop.photo);
    final evening = await bandsOf({
      0: const Color(0xFF2B1F4D),
      0.4: const Color(0xFFFFE9B8),
      0.9: const Color(0xFF14101F),
    });
    final pen = draw(sunny, evening);
    expect(pen.veil, isNull);
    expect(pen.groundInk.computeLuminance(), greaterThan(0.2));
    // Without cards the words are on the bright part too.
    expect(
      draw(sunny.copyWith(fill: ScheduleFill.none), evening).veil,
      isNotNull,
    );

    // Dark words need nothing on a bright photo, and stay dark.
    final snow = draw(sunny, await bandsOf({0: const Color(0xFFF7F4EC)}));
    expect(snow.veil, isNull);
    expect(snow.groundInk.computeLuminance(), lessThan(0.1));
  });

  test('a hard shadow stays off the words under it', () async {
    final faint = <String>[];
    for (final size in [0.7, 0.85, 1.0]) {
      final found = await faintIn(
        crowdedSchedule.copyWith(
          look: ScheduleLook(
            size: ScheduleSize.square,
            design: scheduleDesignOf('night')!.copyWith(
              layout: ScheduleLayout.list,
              // Every other class has a box, right above one without.
              fill: ScheduleFill.none,
              alternate: true,
              shadow: ScheduleShadow.hard,
              panel: SchedulePanel.receipt,
              textSize: size,
            ),
          ),
        ),
        least: 2,
      );
      faint.addAll([for (final each in found) '$size: $each']);
    }
    expect(faint, isEmpty);
  });

  test('words can be read in whatever colors the user picks', () async {
    final faint = <String>[];
    for (var seed = 0; seed < 40; seed++) {
      final look = randomLook(Random(seed), anyColors: true);
      final design = look.design.copyWith(
        // Thin or tiny letters are the user's choice.
        titleFont: ScheduleFont.plain,
        textFont: ScheduleFont.plain,
        titleSize: 1,
        textSize: 1,
        // A turned sheet's words can't be told from what's beside them.
        tilt: 0,
      );
      final found = await faintIn(
        sampleSchedule.copyWith(look: look.copyWith(design: design)),
        least: 3,
      );
      faint.addAll([for (final each in found) 'design $seed: $each']);
    }
    expect(faint, isEmpty);
  });
}
