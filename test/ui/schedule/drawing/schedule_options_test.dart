import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/domain/models/class_schedule.dart';
import 'package:lockin_z/domain/models/schedule_designs.dart';
import 'package:lockin_z/domain/models/schedule_font.dart';
import 'package:lockin_z/ui/core/readable_color.dart';
import 'package:lockin_z/ui/schedule/drawing/schedule_drawing.dart';
import 'package:lockin_z/ui/schedule/drawing/schedule_options.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/fonts.dart';
import '../../../helpers/schedules.dart';

/// The pixels of [schedule]'s picture with [look], made small.
Future<Uint8List> pixelsOf(ClassSchedule schedule, ScheduleLook look) async {
  const scale = 0.14;
  final size = look.size;
  final recorder = ui.PictureRecorder();
  paintSchedule(
    Canvas(recorder)..scale(scale),
    Size(size.width.toDouble(), size.height.toDouble()),
    schedule.copyWith(look: look),
  );
  final picture = recorder.endRecording();
  final image = picture.toImageSync(
    (size.width * scale).round(),
    (size.height * scale).round(),
  );
  final data = await image.toByteData();
  image.dispose();
  picture.dispose();
  return data!.buffer.asUint8List();
}

/// Each choice there is for [design]: whether the user is offered it, and
/// what they could pick.
Map<String, (bool, List<ScheduleDesign>)> choicesOf(ScheduleDesign design) {
  final colors = design.colors;
  int other(int color) => 0xFF000000 | (color ^ 0x5A5A5A);
  ScheduleDesign tinted(ScheduleColors colors) =>
      design.copyWith(colors: colors);
  final hasTitle = design.usesTitleSize;
  return {
    'fill': (
      design.usesFill,
      [for (final each in ScheduleFill.values) design.copyWith(fill: each)],
    ),
    'edges': (
      design.usesBorder,
      [
        for (final each in ScheduleBorder.values)
          if (!design.isAlwaysBordered || each != ScheduleBorder.none)
            design.copyWith(border: each),
      ],
    ),
    'shadow': (
      design.usesShadow,
      [for (final each in ScheduleShadow.values) design.copyWith(shadow: each)],
    ),
    'round corners': (
      design.usesCorners,
      [design.copyWith(corners: 0), design.copyWith(corners: 1)],
    ),
    'every other one': (
      design.usesAlternate,
      [design.copyWith(alternate: !design.alternate)],
    ),
    'lines': (
      design.usesLines,
      [
        for (final each in ScheduleLines.values)
          if (design.isWeek || each != ScheduleLines.columns)
            design.copyWith(lines: each),
      ],
    ),
    'words in the middle': (
      design.usesCentered,
      [design.copyWith(centered: !design.centered)],
    ),
    'style of days': (
      design.usesDayStyle,
      [
        for (final each in ScheduleDayStyle.values)
          design.copyWith(dayStyle: each),
      ],
    ),
    'free time': (
      design.usesFreePeriods,
      [design.copyWith(freePeriods: !design.freePeriods)],
    ),
    'free days': (
      design.usesFreeDays,
      [design.copyWith(freeDays: !design.freeDays)],
    ),
    'classes in colors': (
      design.usesClassColors,
      [
        for (final each in ScheduleClassColors.values)
          design.usesClassColors
              ? design.withClassColors(each)
              : design.copyWith(classColors: each),
      ],
    ),
    'days in colors': (
      design.usesColorDays,
      [
        design.usesColorDays
            ? design.withColorDays(!design.colorDays)
            : design.copyWith(colorDays: !design.colorDays),
      ],
    ),
    'background color': (
      design.usesPaper(hasPhoto: false),
      [tinted(colors.copyWith(paper: other(colors.paper)))],
    ),
    'pattern color': (
      design.usesPaper2(hasPhoto: false),
      [tinted(colors.copyWith(paper2: other(colors.paper2)))],
    ),
    'color of cards': (
      design.usesCard,
      [tinted(colors.copyWith(card: other(colors.card)))],
    ),
    'color of other cards': (
      design.usesCard2,
      [tinted(colors.copyWith(card2: other(colors.card2 ?? colors.card)))],
    ),
    "title's size": (
      hasTitle,
      [design.copyWith(titleSize: 0.7), design.copyWith(titleSize: 1.4)],
    ),
    "title's letters": (
      design.usesTitleFont,
      [
        design.copyWith(titleFont: ScheduleFont.script),
        design.copyWith(titleFont: ScheduleFont.handwriting),
      ],
    ),
    "title's capitals": (
      design.usesCapitals,
      [design.copyWith(capitals: !design.capitals)],
    ),
    "days in the title's letters": (
      design.usesTitleDays,
      [design.copyWith(titleDays: !design.titleDays)],
    ),
    "days' capitals": (
      design.usesDayCapitals,
      [design.copyWith(dayCapitals: !design.dayCapitals)],
    ),
    'drawings as lines': (
      design.usesDoodles && design.doodleAmount > 0,
      [design.copyWith(doodleLines: !design.doodleLines)],
    ),
  };
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadRealFonts);

  // A day off in the middle of the week, for what free days show.
  final schedule = sampleSchedule.copyWith(
    classes: [
      for (final each in sampleSchedule.classes)
        each.copyWith(
          meetings: [
            for (final meeting in each.meetings)
              if (!meeting.weekdays.contains(3)) meeting,
          ],
        ),
    ],
  );

  /// The choices in [designs] that are offered and change nothing, or that
  /// change something and aren't.
  Future<List<String>> wrongIn(Iterable<(String, ScheduleDesign)> designs) =>
      TestAsyncUtils.guard(() async {
        final wrong = <String>[];
        for (final (name, design) in designs) {
          Future<Uint8List> draw(ScheduleDesign design) =>
              pixelsOf(schedule, ScheduleLook(design: design));
          final before = await draw(design);
          final choices = choicesOf(design);
          for (final MapEntry(:key, value: (isOffered, others))
              in choices.entries) {
            var changes = false;
            for (final other in others) {
              if (changes || other == design) continue;
              changes = !listEquals(await draw(other), before);
            }
            if (changes != isOffered) {
              wrong.add(
                '$name: $key ${isOffered ? 'changes nothing' : 'is missing'}',
              );
            }
          }
        }
        return wrong;
      });

  test("the app's designs only offer what changes something", () async {
    // One of each layout, and one of each background.
    final seen = <Object>{};
    expect(
      await wrongIn([
        for (final ScheduleTemplate(:name, :design) in scheduleTemplates)
          if (seen.add(design.layout) | seen.add(design.panel)) (name, design),
      ]),
      isEmpty,
    );
  });

  test('so do designs the user has mixed themselves', () async {
    expect(
      await wrongIn([
        for (var seed = 0; seed < 24; seed++)
          ('design $seed', randomDesign(Random(seed))),
      ]),
      isEmpty,
    );
  });

  test('colors for days or classes come with a set to start from', () {
    final plain = classicDesign.copyWith(
      colors: classicDesign.colors.copyWith(classes: []),
    );
    for (final design in [
      plain.withColorDays(true),
      plain.withClassColors(ScheduleClassColors.set),
    ]) {
      expect(design.colors.classes.toSet(), hasLength(5));
      expect(design.colors.accent, plain.colors.accent);
    }
    expect(plain.withColorDays(false).colors.classes, isEmpty);
    expect(
      plain.withClassColors(ScheduleClassColors.one).colors.classes,
      isEmpty,
    );
    // One the user has made stays as it is.
    final own = plain.copyWith(colors: plain.colors.copyWith(classes: [7, 8]));
    expect(own.withColorDays(true).colors.classes, [7, 8]);
  });

  test('colors that go together are five that can be told apart', () {
    for (final color in const [
      Colors.black,
      Colors.white,
      Color(0xFF808080),
      Color(0xFF4C8BF5),
      Color(0xFF2A0008),
      Color(0xFFFFF7D0),
    ]) {
      final colors = colorsLike(color);
      expect(colors.toSet(), hasLength(5), reason: '$color');
      for (final each in colors) {
        expect(each >>> 24, 0xFF, reason: 'see-through, from $color');
      }
    }
    // The color itself is one of them, unless it's a gray.
    expect(colorsLike(const Color(0xFF4C8BF5)).first, 0xFF4C8BF5);
    expect(
      contrastOf(Color(colorsLike(Colors.black).first), Colors.black),
      greaterThan(2),
    );
  });
}
