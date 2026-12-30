import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/domain/models/class_schedule.dart';
import 'package:lockin_z/domain/models/outside_text.dart';
import 'package:lockin_z/domain/models/schedule_designs.dart';
import 'package:lockin_z/ui/schedule/drawing/schedule_drawing.dart';
import 'package:lockin_z/ui/schedule/drawing/schedule_pen.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/fonts.dart';
import '../../../helpers/hostile_notebook.dart';
import '../../../helpers/schedules.dart';

/// Draws [schedule] as large as [pixels], or else its look's size, and
/// returns the pen it was drawn with.
SchedulePen draw(ClassSchedule schedule, {OpenedPhoto? photo, Size? pixels}) {
  final ScheduleSize(:width, :height) = schedule.look.size;
  final recorder = ui.PictureRecorder();
  final pen = paintSchedule(
    Canvas(recorder),
    pixels ?? Size(width.toDouble(), height.toDouble()),
    schedule,
    photo: photo,
  );
  recorder.endRecording().dispose();
  return pen;
}

/// The words [pen] drew outside of the picture, or over others.
List<String> misplacedBy(SchedulePen pen) {
  final page = (Offset.zero & pen.size).inflate(1);
  final said = pen.said;
  return [
    for (final (i, (:text, :area, color: _, isCut: _)) in said.indexed) ...[
      if (page.intersect(area) != area) '"$text" is off the picture',
      // Turned words take up less than the box around them.
      if (pen.design.tilt == 0)
        for (final other in said.skip(i + 1))
          if (area.intersect(other.area) case final over
              when over.width > 3 &&
                  over.height > 0.35 * area.height &&
                  over.height > 0.35 * other.area.height)
            '"$text" is over "${other.text}"',
    ],
  ];
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadRealFonts);

  for (final (picture, size, pixels) in [
    for (final size in ScheduleSize.values)
      ('a ${size.name} picture', size, null),
    // Screens it can be the wallpaper of.
    ('a short phone', ScheduleSize.phone, const Size(720, 1280)),
    ('a long phone', ScheduleSize.phone, const Size(1080, 2640)),
    ('an unfolded phone', ScheduleSize.phone, const Size(1840, 2208)),
    ('an upright tablet', ScheduleSize.phone, const Size(1200, 1920)),
    ('a wide tablet', ScheduleSize.tablet, const Size(1920, 1200)),
  ]) {
    test('every design has room for its words on $picture', () {
      final problems = <String>[];
      for (final ScheduleTemplate(:name, :design) in scheduleTemplates) {
        final plain = ScheduleLook(design: design, size: size);
        // Everything there is to show, in big letters.
        final full = ScheduleLook(
          design: design.copyWith(textSize: 1.4, titleSize: 1.4),
          size: size,
          names: ScheduleNames.nameAndCode,
          showTeacher: true,
          buttonSpace: true,
          heading: 'A title as long as titles get, for four years of it',
          note: 'A note as long as notes get, about what to bring and do',
        );
        for (final (what, schedule, look) in [
          ('an ordinary week', sampleSchedule, plain),
          ('a crowded week', crowdedSchedule, full),
          if (pixels == null) ...[
            ('one class', emptySchedule, full),
            ('no classes', const ClassSchedule(id: 'none'), plain),
          ],
        ]) {
          final pen = draw(schedule.copyWith(look: look), pixels: pixels);
          problems.addAll([
            for (final each in misplacedBy(pen)) '$name, $what: $each',
          ]);
          // No name is cut in the ordinary week, as designed.
          if (schedule != sampleSchedule) continue;
          final words = [
            for (final each in pen.said)
              if (!each.isCut) each.text.toLowerCase(),
          ];
          problems.addAll([
            for (final each in schedule.classes)
              if (!words.any((it) => it.contains(each.name.toLowerCase())))
                '$name, $what: no "${each.name}"',
          ]);
        }
      }
      expect(problems, isEmpty);
    });
  }

  test('designs the user has mixed themselves have room for words too', () {
    final problems = <String>[];
    for (var seed = 0; seed < 120; seed++) {
      final random = Random(seed);
      final schedule = [sampleSchedule, crowdedSchedule, emptySchedule];
      final pen = draw(
        schedule[seed % schedule.length].copyWith(look: randomLook(random)),
      );
      problems.addAll([
        for (final each in misplacedBy(pen)) 'design $seed: $each',
      ]);
    }
    expect(problems, isEmpty);
  });

  test('hostile words are drawn in every layout without holding it up', () {
    // As they come out of a backup, or typed into the app.
    final hostile = [
      for (final text in hostileTexts.values)
        for (final said in {text, text.replaceAll(' ', '')})
          (int length) => cleanText(wellFormed(said), length),
    ];
    final watch = Stopwatch();
    var slowest = Duration.zero;
    for (final layout in ScheduleLayout.values) {
      for (final (i, upTo) in hostile.indexed) {
        final name = upTo(ScheduleClass.maxNameLength);
        final code = upTo(ScheduleClass.maxCodeLength);
        final teacher = upTo(ScheduleClass.maxTeacherLength);
        final room = upTo(ClassMeeting.maxRoomLength);
        final words = upTo(ScheduleDesign.maxWordsLength);
        final schedule = ClassSchedule(
          id: 'hostile',
          title: upTo(ClassSchedule.maxTitleLength),
          classes: [
            for (var n = 0; n < 12; n++)
              ScheduleClass(
                id: '$n',
                name: name,
                code: code,
                teacher: teacher,
                color: 0xFF4C8BF5,
                meetings: [
                  ClassMeeting(
                    weekdays: {1 + n % 7, 1 + (n + 3) % 7},
                    start: 420 + 35 * n,
                    end: 500 + 35 * n,
                    room: room,
                  ),
                ],
              ),
          ],
          look: ScheduleLook(
            design: classicDesign.copyWith(
              layout: layout,
              header: ScheduleHeader.values[i % ScheduleHeader.values.length],
              capitals: i.isEven,
            ),
            showTeacher: true,
            names: ScheduleNames.nameAndCode,
            heading: words,
            subtitle: words,
            note: words,
            freeDay: words,
          ),
        );
        watch
          ..reset()
          ..start();
        draw(schedule);
        if (watch.elapsed > slowest) slowest = watch.elapsed;
      }
    }
    // One is drawn in a few hundredths of a second as a rule.
    expect(slowest, lessThan(const Duration(seconds: 2)));
  });

  test('classes that meet countless times a day are drawn in good time', () {
    // The most a backup can hold: each class ten times a day, all week.
    final schedule = ClassSchedule.fromJson({
      'id': 'hostile',
      'classes': [
        for (var i = 0; i < 100; i++)
          {
            'id': '$i',
            'name': 'Understanding the Self $i',
            'color': 0xFF4C8BF5,
            'meetings': [
              for (var m = 0; m < 100; m++)
                {
                  'days': [1, 2, 3, 4, 5, 6, 7],
                  'start': 5 * (i % 30) + 60 * (m % 10),
                  'end': 5 * (i % 30) + 60 * (m % 10) + 600,
                  'room': 'Room $m',
                },
            ],
          },
      ],
    })!;
    for (final layout in ScheduleLayout.values) {
      final watch = Stopwatch()..start();
      draw(
        schedule.copyWith(
          look: ScheduleLook(design: classicDesign.copyWith(layout: layout)),
        ),
      );
      expect(
        watch.elapsed,
        lessThan(const Duration(seconds: 2)),
        reason: layout.name,
      );
    }
  });
}
