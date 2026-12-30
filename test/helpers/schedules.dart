import 'dart:math';

import 'package:lockin_z/domain/models/class_schedule.dart';
import 'package:lockin_z/domain/models/schedule_designs.dart';
import 'package:lockin_z/domain/models/schedule_font.dart';
import 'package:lockin_z/ui/schedule/drawing/schedule_options.dart';

/// When a class meets: the days, from and to which hour, and the room.
typedef _Meeting = (Set<int>, double, double, String);

ScheduleClass _class(
  String name,
  String code,
  String teacher,
  int color,
  List<_Meeting> meetings,
) => ScheduleClass(
  id: name,
  name: name,
  code: code,
  teacher: teacher,
  color: color,
  meetings: [
    for (final (weekdays, start, end, room) in meetings)
      ClassMeeting(
        weekdays: weekdays,
        start: (start * 60).round(),
        end: (end * 60).round(),
        room: room,
      ),
  ],
);

/// An ordinary week of classes.
final sampleSchedule = ClassSchedule(
  id: 'sample',
  title: '2nd Semester, 2026–2027',
  classes: [
    _class('Calculus 1', 'MATH 21', 'R. Santos', 0xFF4C8BF5, [
      ({1, 4}, 7.5, 9, 'Room 204'),
    ]),
    _class('Understanding the Self', 'GE 1', 'L. Cruz', 0xFFF2994A, [
      ({1, 4}, 10.5, 12, 'AVR 2'),
    ]),
    _class('Computer Programming', 'CS 11', 'J. Lim', 0xFF27AE60, [
      ({2, 5}, 9, 10.5, 'Lab 3'),
      ({3}, 13, 16, 'Lab 3'),
    ]),
    _class('Art Appreciation', 'GE 6', 'M. Reyes', 0xFFEB5E7E, [
      ({2, 5}, 13, 14.5, 'Room 110'),
    ]),
    _class('Physical Education 2', 'PE 2', 'A. Diaz', 0xFF9B6BDF, [
      ({3}, 7.5, 9.5, 'Gym'),
    ]),
    _class('Readings in Philippine History', 'GE 2', 'E. Ramos', 0xFF1FA2A6, [
      ({1, 4}, 14.5, 16, 'Room 305'),
    ]),
  ],
);

/// A full week with long names, and classes at the same time.
final crowdedSchedule = ClassSchedule(
  id: 'crowded',
  title: 'A long name for a schedule of the second semester',
  classes: [
    ...sampleSchedule.classes,
    _class(
      'Internationalization of Telecommunications Engineering',
      'TELECOM 101',
      'Wolfeschlegelsteinhausen',
      0xFF4C8BF5,
      [
        ({1, 2, 3, 4, 5, 6}, 16.5, 18, 'Engineering Building 401'),
      ],
    ),
    _class('NSTP', 'NSTP 2', 'B. Uy', 0xFFE0B020, [
      ({6}, 8, 11, 'Grounds'),
    ]),
    _class('Discrete Mathematics', 'CS 12', 'J. Lim', 0xFF27AE60, [
      ({2, 5}, 10.5, 12, 'Room 101'),
      ({4}, 9, 10.5, 'Room 102'),
    ]),
    _class('Overlapping Seminar', 'SEM', 'X', 0xFFEB5E7E, [
      ({1}, 8, 11, 'Hall'),
    ]),
  ],
);

/// One class a week, and nothing else to say about it.
final emptySchedule = ClassSchedule(
  id: 'one',
  classes: [
    _class('Thesis', '', '', 0xFF4C8BF5, [
      ({3}, 13, 16, ''),
    ]),
  ],
);

/// A design with every choice picked by [random], and with [anyColors] also
/// colors that nobody would put together.
ScheduleDesign randomDesign(Random random, {bool anyColors = false}) {
  T one<T>(List<T> all) => all[random.nextInt(all.length)];
  int color() => 0xFF000000 | random.nextInt(0x1000000);
  final design = ScheduleDesign(
    id: classicDesign.id,
    colors: anyColors
        ? ScheduleColors(
            paper: color(),
            paper2: color(),
            ink: color(),
            accent: color(),
            card: color(),
            card2: random.nextBool() ? color() : null,
            classes: [for (var i = random.nextInt(6); i > 0; i--) color()],
          )
        : one(scheduleTemplates).design.colors,
    layout: one(ScheduleLayout.values),
    classColors: one(ScheduleClassColors.values),
    backdrop: one(ScheduleBackdrop.values),
    dim: random.nextDouble(),
    blur: random.nextDouble(),
    panel: one(SchedulePanel.values),
    tilt: random.nextInt(3) == 0
        ? (random.nextDouble() * 2 - 1) * ScheduleDesign.maxTilt
        : 0,
    header: one(ScheduleHeader.values),
    heading: one([
      '',
      'Class Schedule',
      'Everything there is to do, all of it',
    ]),
    note: one(['', 'Bloom', 'What to bring and what to do, in as many words']),
    titleFont: one(ScheduleFont.all).key,
    titleSize: one([ScheduleDesign.minTextSize, 1, ScheduleDesign.maxTextSize]),
    textFont: one(ScheduleFont.all).key,
    textSize: one([ScheduleDesign.minTextSize, 1, ScheduleDesign.maxTextSize]),
    capitals: random.nextBool(),
    titleDays: random.nextBool(),
    dayCapitals: random.nextBool(),
    dayNames: one(ScheduleDayNames.values),
    dayStyle: one(ScheduleDayStyle.values),
    fill: one(ScheduleFill.values),
    alternate: random.nextBool(),
    corners: random.nextDouble(),
    border: one(ScheduleBorder.values),
    shadow: one(ScheduleShadow.values),
    lines: one(ScheduleLines.values),
    centered: random.nextBool(),
    freePeriods: random.nextBool(),
    freeDays: random.nextBool(),
    doodles: one(ScheduleDoodles.values),
    doodleAmount: random.nextDouble(),
    doodleLines: random.nextInt(3) == 0,
  );
  return design.withColorDays(random.nextBool());
}

/// A look with every choice picked by [random].
ScheduleLook randomLook(Random random, {bool anyColors = false}) {
  T one<T>(List<T> all) => all[random.nextInt(all.length)];
  return ScheduleLook(
    design: randomDesign(random, anyColors: anyColors),
    size: one(ScheduleSize.values),
    names: one(ScheduleNames.values),
    showRoom: random.nextInt(4) > 0,
    showTeacher: random.nextBool(),
    twentyFourHour: random.nextBool(),
    clockSpace: random.nextBool(),
    buttonSpace: random.nextBool(),
    showCredit: random.nextInt(4) > 0,
    subtitle: one([null, '', 'BSIT 2A']),
  );
}
