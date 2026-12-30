import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/domain/models/class_schedule.dart';
import 'package:lockin_z/domain/models/schedule_designs.dart';
import 'package:lockin_z/domain/models/schedule_reading.dart';

/// [hour]:[minute] as minutes after midnight.
int at(int hour, [int minute = 0]) => hour * 60 + minute;

ScheduleRow row(List<String> cells) => [
  for (final cell in cells) ScheduleCell(cell),
];

void main() {
  group('times', () {
    test('fill in AM and PM the way schools leave them out', () {
      expect(timeRangesIn('7:30-9 am'), [(at(7, 30), at(9))]);
      expect(timeRangesIn('9-10 am'), [(at(9), at(10))]);
      expect(timeRangesIn('10:30 am-12 pm'), [(at(10, 30), at(12))]);
      expect(timeRangesIn('10:30-12 pm'), [(at(10, 30), at(12))]);
      expect(timeRangesIn('5:30-7 pm'), [(at(17, 30), at(19))]);
      expect(timeRangesIn('9 am-12 pm'), [(at(9), at(12))]);
      expect(timeRangesIn('1-3 pm'), [(at(13), at(15))]);
      expect(timeRangesIn('11-1 PM'), [(at(11), at(13))]);
      expect(timeRangesIn('8:30-10AM'), [(at(8, 30), at(10))]);
      expect(timeRangesIn('11:30AM-1PM'), [(at(11, 30), at(13))]);
      expect(timeRangesIn('08:00 AM - 09:30 AM'), [(at(8), at(9, 30))]);
      expect(timeRangesIn('7:00 a.m. to 8:30 a.m.'), [(at(7), at(8, 30))]);
      expect(timeRangesIn('11:00-12NN'), [(at(11), at(12))]);
    });

    test('without AM or PM, 7 to 11 are mornings and 12 to 6 afternoons', () {
      expect(timeRangesIn('7:30-9:00'), [(at(7, 30), at(9))]);
      expect(timeRangesIn('12:00-1:30'), [(at(12), at(13, 30))]);
      expect(timeRangesIn('5:30-7:00'), [(at(17, 30), at(19))]);
      expect(timeRangesIn('10:00-1:00'), [(at(10), at(13))]);
    });

    test('read 24-hour times, with or without a colon', () {
      expect(timeRangesIn('13:00-14:30'), [(at(13), at(14, 30))]);
      expect(timeRangesIn('08:00-09:30'), [(at(8), at(9, 30))]);
      expect(timeRangesIn('TTH 0930-1100'), [(at(9, 30), at(11))]);
      expect(timeRangesIn('1830-1920'), [(at(18, 30), at(19, 20))]);
      expect(timeRangesIn('800-915'), [(at(8), at(9, 15))]);
    });

    test('fix common misreads', () {
      expect(timeRangesIn('7:3O-9 arn'), [(at(7, 30), at(9))]);
      expect(timeRangesIn('l:00-2:30 pm'), [(at(13), at(14, 30))]);
      expect(timeRangesIn('5:30-7 prm'), [(at(17, 30), at(19))]);
      expect(timeRangesIn('9 am-12 pn'), [(at(9), at(12))]);
      expect(timeRangesIn('8-10 an'), [(at(8), at(10))]);
    });

    test('leave out dates, years, numbers and phone numbers', () {
      expect(timeRangesIn('School Year 2026-2027'), isEmpty);
      expect(timeRangesIn('Date: 08-12-2026'), isEmpty);
      expect(timeRangesIn('08/12/2026'), isEmpty);
      expect(timeRangesIn('Student No. 2026-00123'), isEmpty);
      expect(timeRangesIn('0917-123-4567'), isEmpty);
      expect(timeRangesIn('Units 3 1'), isEmpty);
      expect(timeRangesIn('4-1'), isEmpty);
    });
  });

  group('days', () {
    test('as schools write them', () {
      expect(daysInWord('MTh'), [1, 4]);
      expect(daysInWord('TTh'), [2, 4]);
      expect(daysInWord('TTH'), [2, 4]);
      expect(daysInWord('MWF'), [1, 3, 5]);
      expect(daysInWord('TF'), [2, 5]);
      expect(daysInWord('W'), [3]);
      expect(daysInWord('S'), [6]);
      expect(daysInWord('Sat'), [6]);
      expect(daysInWord('Su'), [7]);
      expect(daysInWord('TR'), [2, 4]);
      expect(daysInWord('MTWThF'), [1, 2, 3, 4, 5]);
      expect(daysInWord('Thursday'), [4]);
      expect(daysInWord('TH'), [4]);
      expect(daysInWord('TH', hForThursday: true), [2, 4]);
      expect(daysInWord('TBA'), isNull);
      expect(daysInWord('CON104A'), isNull);
    });
  });

  test('reads a study load with a class a row', () {
    final classes = readScheduleRows([
      row(['Sample State University']),
      row(['First Semester, School Year 2026-2027']),
      row(['Student No.: 2026-00123', 'Date: 08/12/2026 9:30 AM']),
      row([
        'CODE', 'SUBJECT', 'DESCRIPTION', 'UNITS', 'LAB', //
        'SCHEDULE AND ROOM', 'SECTION', 'INSTRUCTOR',
      ]),
      row([
        '10234', 'IT-101', 'Introduction to Computing', '3', '0', //
        '7:30-9 am MTh CON101A', 'BSIT-1A', 'SANTOS, MARIA L.',
      ]),
      row([
        '10235', 'IT-101L', 'Introduction to Computing (Laboratory)', '1', //
        '1', '9 am-12 pm W LAB2A', 'BSIT-1A', 'SANTOS, MARIA L.',
      ]),
      row([
        '10236', 'GEC 5', 'PURPOSIVE COMMUNICATION', '3', '0', //
        '10:30 am-12 pm TF ACAD201A', 'BSIT-1A', 'REYES, JOSE',
      ]),
      row([
        '10237', 'GEC 7', 'SCIENCE, TECHNOLOGY AND SOCIETY', '3', '0', //
        '9-10 am MTh CON105A', 'BSIT-1A',
      ]),
      // Its second time, on the line below.
      row(['1-3 pm W CON102A']),
      row([
        '10238', 'PE 1', 'MOVEMENT COMPETENCY TRAINING', '2', '0', //
        '5:30-7 pm MTh GYM', 'BSIT-1A',
      ]),
      row(['Total Units: 13']),
    ]);

    expect(
      [for (final each in classes) each.code],
      ['IT-101', 'IT-101L', 'GEC 5', 'GEC 7', 'PE 1'],
    );
    expect(classes[0].name, 'Introduction to Computing');
    expect(classes[0].teacher, 'Santos, Maria L.');
    expect(classes[0].meetings, [
      ClassMeeting(
        weekdays: {1, 4},
        start: at(7, 30),
        end: at(9),
        room: 'CON101A',
      ),
    ]);
    expect(classes[1].name, 'Introduction to Computing (Laboratory)');
    expect(classes[1].meetings.single.weekdays, {3});
    expect(classes[1].meetings.single.room, 'LAB2A');
    expect(classes[2].name, 'Purposive Communication');
    expect(classes[2].teacher, 'Reyes, Jose');
    expect(
      classes[2].meetings.single,
      ClassMeeting(
        weekdays: {2, 5},
        start: at(10, 30),
        end: at(12),
        room: 'ACAD201A',
      ),
    );
    expect(classes[3].name, 'Science, Technology and Society');
    expect(classes[3].meetings, [
      ClassMeeting(
        weekdays: {1, 4},
        start: at(9),
        end: at(10),
        room: 'CON105A',
      ),
      ClassMeeting(weekdays: {3}, start: at(13), end: at(15), room: 'CON102A'),
    ]);
    expect(classes[4].name, 'Movement Competency Training');
    expect(classes[4].meetings.single.start, at(17, 30));
    expect(classes[4].meetings.single.room, 'GYM');
  });

  test('reads days written before the time, and more than one time', () {
    final classes = readScheduleText(
      'PA 101 HWX\tPublic Administration Theory\t3\tTTh 8:30-10AM lec TBA\n'
      'PA 199.1 THX\tResearch Methods\t3\tWF 11:30AM-1PM; S 9AM-12PM lab TBA\n'
      'CS 21\tComputer Programming\t4\tM 7-10AM lab TBA\n',
    );
    expect(classes, hasLength(3));
    expect(classes[0].code, 'PA 101');
    expect(classes[0].name, 'Public Administration Theory');
    expect(
      classes[0].meetings.single,
      ClassMeeting(
        weekdays: {2, 4},
        start: at(8, 30),
        end: at(10),
        room: 'TBA',
      ),
    );
    expect(classes[1].code, 'PA 199.1');
    expect(classes[1].meetings, [
      ClassMeeting(weekdays: {3, 5}, start: at(11, 30), end: at(13)),
      ClassMeeting(weekdays: {6}, start: at(9), end: at(12), room: 'TBA'),
    ]);
    expect(classes[2].meetings.single.weekdays, {1});
    expect(classes[2].meetings.single.end, at(10));
  });

  test('reads H for Thursday when a study load uses it', () {
    final classes = readScheduleText(
      'CSALGCM\tAlgorithms\tMH\t0915-1045\tG304\n'
      'LCFILIA\tFilipino\tTH\t1100-1230\tV208\n',
    );
    expect(classes[0].meetings.single.weekdays, {1, 4});
    expect(classes[0].meetings.single.room, 'G304');
    expect(classes[1].meetings.single.weekdays, {2, 4});
    expect(classes[1].meetings.single.start, at(11));
  });

  test('reads rooms that have a number after a word', () {
    final rooms = {
      'Lab 3': 'Lab 3',
      'lab. 204': 'lab. 204',
      'Laboratory 2': 'Laboratory 2',
      'AVR 2': 'AVR 2',
      'Gym 1': 'Gym 1',
      'Court 2B': 'Court 2B',
      'Library': 'Library',
      'COMLAB 4': 'COMLAB 4',
      // Which kind of hours these are, not the room.
      'lab TBA': 'TBA',
      'lec CON101': 'CON101',
      'lab GYM': 'GYM',
      // Units after the room.
      'Gym 2.0': 'Gym',
    };
    for (final MapEntry(key: written, value: room) in rooms.entries) {
      for (final text in [
        'CS 11\tComputer Programming\tTF 9:00-10:30 AM\t$written\n',
        'Computer Programming TF 9:00-10:30 AM $written',
      ]) {
        final each = readScheduleText(text).single;
        expect(each.name, 'Computer Programming', reason: text);
        expect(each.meetings.single.weekdays, {2, 5}, reason: text);
        expect(each.meetings.single.room, room, reason: text);
      }
    }
  });

  test('reads US-style days and ranges of days', () {
    final classes = readScheduleText(
      'BIO 110\tCell Biology\tTR 1:00pm-2:15pm\tRm 204\n'
      'OJT 1\tPracticum\tM-F 8:00 AM-5:00 PM\tTBA\n'
      'ENG 2\tWriting\tM-Th 2-3\tB-105\n',
    );
    expect(classes[0].meetings.single.weekdays, {2, 4});
    expect(classes[0].meetings.single.start, at(13));
    expect(classes[0].meetings.single.room, 'Rm 204');
    expect(classes[1].meetings.single.weekdays, {1, 2, 3, 4, 5});
    // A hyphen between days less than four apart is a list.
    expect(classes[2].meetings.single.weekdays, {1, 4});
    expect(classes[2].meetings.single.start, at(14));
  });

  test('a bare range such as 2-3 is a time only beside days', () {
    final classes = readScheduleText(
      'BSED 2-3\tSection\n'
      'MATH 1\tAlgebra\t3\tTBA\tTBA\n',
    );
    expect(classes.single.code, 'MATH 1');
    expect(classes.single.meetings, isEmpty);
  });

  test('reads a week timetable with a column for each day', () {
    final classes = readScheduleText(
      'Time\tMonday\tTuesday\tWednesday\tThursday\tFriday\n'
      '7:00-8:00\tMath\t\tMath\t\tMath\n'
      '8:00-9:00\tEnglish\tScience\t\tScience\t\n'
      '9:00-10:00\tEnglish\tScience\t\tScience\t\n'
      '1:00-2:00\t\tP.E.\t\t\t\n',
    );
    final byName = {for (final each in classes) each.name: each};
    expect(byName.keys, containsAll(['Math', 'English', 'Science', 'P.E.']));
    expect(
      byName['Math']!.meetings.single,
      ClassMeeting(weekdays: {1, 3, 5}, start: at(7), end: at(8)),
    );
    expect(
      byName['English']!.meetings.single,
      ClassMeeting(weekdays: {1}, start: at(8), end: at(10)),
    );
    expect(byName['Science']!.meetings.single.weekdays, {2, 4});
    // After noon, 1:00 is in the afternoon.
    expect(byName['P.E.']!.meetings.single.start, at(13));
  });

  test('puts read lines into rows, even from a crooked photo', () {
    // Two rows of three cells, turned 3 degrees.
    const slant = 0.0524; // tan(3 degrees)
    ScannedLine cell(String text, double left, double top, double width) {
      final x = left + width / 2;
      return ScannedLine(
        text,
        x: x,
        y: top + 10 + x * slant,
        width: width,
        height: 20,
        angle: 3,
      );
    }

    final rows = rowsOfLines([
      cell('IT-101', 0, 100, 80),
      cell('Intro to Computing', 120, 100, 300),
      cell('7:30-9 am MTh CON101A', 700, 100, 280),
      cell('IT-102', 0, 130, 80),
      cell('Data Structures', 120, 130, 260),
      cell('1-3 pm W CON102A', 700, 130, 220),
    ]);
    expect(
      [for (final each in rows) each.map((c) => c.text).toList()],
      [
        ['IT-101', 'Intro to Computing', '7:30-9 am MTh CON101A'],
        ['IT-102', 'Data Structures', '1-3 pm W CON102A'],
      ],
    );
    final classes = readScannedClasses([
      cell('IT-101', 0, 100, 80),
      cell('Intro to Computing', 120, 100, 300),
      cell('7:30-9 am MTh CON101A', 700, 100, 280),
    ]);
    expect(classes.single.name, 'Intro to Computing');
  });

  test('reads a photo of a study load as it really comes out', () {
    // What was read from a photo of a real study load, with its people,
    // rooms and class numbers changed. A class number and code share a
    // cell, units ran into two names, "pm" came out as "prm" and "pn", a
    // letter of two codes was lost, and a room starts with letters that
    // look like days.
    ScannedLine line(
      String text,
      double x,
      double y,
      double width,
      double height, [
      double angle = 0,
    ]) => ScannedLine(
      text,
      x: x,
      y: y,
      width: width,
      height: height,
      angle: angle,
    );
    final classes = readScannedClasses([
      line('SECTION INSTRUCTOR', 1108, 287, 224, 18, -1.28),
      line('CODE SUBJECT', 127, 292, 148, 17, -1.55),
      line('DESCRIPTION', 325, 293, 129, 18, 0.89),
      line('UNITS LAB', 604, 294, 99, 17),
      line('SCHEDULE AND ROOM', 783, 294, 217, 17),
      line('L. Santos', 1137, 323, 83, 16),
      line('Bl52', 1014, 326, 38, 17),
      line('B310 IT-133L', 118, 326, 130, 17, -1.32),
      line('1', 581, 328, 5, 15),
      line('1', 633, 328, 6, 15),
      line('7:30-9 am MTh CON204B', 784, 329, 224, 17),
      line('Capstone Project 2 (Laboratory)', 396, 331, 273, 23),
      line('L. Santos', 1137, 353, 83, 17),
      line('BL52', 1014, 355, 38, 17),
      line('B311 T-133', 112, 356, 120, 17, -0.95),
      line('2', 581, 358, 9, 16),
      line('9-10 am MTh CON204B', 776, 358, 209, 18),
      line('Capstone Project 2', 340, 359, 163, 21, 0.7),
      line('J. Reyes', 1130, 383, 71, 17),
      line('Bl52', 1013, 385, 38, 17),
      line('B317 GE-129', 118, 385, 131, 18, -0.87),
      line('3', 582, 386, 9, 16),
      line('10:30 am-12 pm MTh MSR203B', 812, 388, 278, 20),
      line('Filipino sa Antas Tersyarya sa', 387, 389, 256, 21, 0.67),
      line('J. Garcia', 1147, 410, 108, 18, -1.59),
      line('Bl52', 1013, 414, 38, 18),
      line('B315 IT-123L', 118, 415, 132, 17, -0.87),
      line('1', 632, 415, 6, 13),
      line('1', 581, 417, 3, 15),
      line('5:30-7 prm MTh COMLAB2B', 792, 417, 242, 18),
      line('IT ElectiveV- System Integration', 403, 419, 287, 25),
      line('R. Cruz', 1152, 443, 116, 18),
      line('BI52', 1014, 444, 39, 17),
      line('B312 IT-132L', 119, 445, 133, 15),
      line('1', 632, 445, 6, 13),
      line('9-10:30 am TF CON205B', 781, 446, 221, 17),
      line('Information Assurance and Security 1', 421, 448, 322, 20),
      line('R. Lim', 1143, 472, 86, 22),
      line('BL52', 1013, 473, 37, 17),
      line('B314 T-131', 111, 473, 119, 17, -0.96),
      line('3', 582, 475, 7, 16),
      line('Seminars and Fieldtrip', 356, 478, 193, 21),
      line('9 am-12 pn W ACAD303B', 786, 478, 231, 19),
      line('R. Cruz', 1155, 502, 109, 22),
      line('Bl52', 1013, 503, 37, 17),
      line('B313 IT-132', 113, 504, 123, 17),
      line('1-3 pm W CON202B', 761, 506, 177, 19),
      line('Infomation Assurance and Security 2', 422, 507, 324, 19),
      line('J. Garcia', 1147, 531, 110, 17),
      line('Bl52', 1012, 532, 38, 17),
      line('B316 IT-123', 113, 533, 122, 16),
      line('2', 580, 533, 9, 14),
      line('5-7 pm W COMLAB2B', 768, 535, 196, 20),
      line('IT Elective V- System Integration', 403, 537, 285, 21),
      line('15', 581, 563, 19, 15),
      line('3', 632, 563, 10, 15),
      line('Total Units:', 450, 565, 97, 17),
    ]);

    expect(
      [for (final each in classes) (each.code, each.name)],
      [
        ('IT-133L', 'Capstone Project 2 (Laboratory)'),
        ('T-133', 'Capstone Project 2'),
        ('GE-129', 'Filipino sa Antas Tersyarya sa'),
        ('IT-123L', 'IT ElectiveV - System Integration'),
        ('IT-132L', 'Information Assurance and Security'),
        ('T-131', 'Seminars and Fieldtrip'),
        ('IT-132', 'Infomation Assurance and Security'),
        ('IT-123', 'IT Elective V - System Integration'),
      ],
    );
    expect(
      [for (final each in classes) each.meetings.single],
      [
        ClassMeeting(
          weekdays: {1, 4},
          start: at(7, 30),
          end: at(9),
          room: 'CON204B',
        ),
        ClassMeeting(
          weekdays: {1, 4},
          start: at(9),
          end: at(10),
          room: 'CON204B',
        ),
        ClassMeeting(
          weekdays: {1, 4},
          start: at(10, 30),
          end: at(12),
          room: 'MSR203B',
        ),
        ClassMeeting(
          weekdays: {1, 4},
          start: at(17, 30),
          end: at(19),
          room: 'COMLAB2B',
        ),
        ClassMeeting(
          weekdays: {2, 5},
          start: at(9),
          end: at(10, 30),
          room: 'CON205B',
        ),
        ClassMeeting(
          weekdays: {3},
          start: at(9),
          end: at(12),
          room: 'ACAD303B',
        ),
        ClassMeeting(
          weekdays: {3},
          start: at(13),
          end: at(15),
          room: 'CON202B',
        ),
        ClassMeeting(
          weekdays: {3},
          start: at(17),
          end: at(19),
          room: 'COMLAB2B',
        ),
      ],
    );
    expect(classes.first.teacher, 'L. Santos');
  });

  test('schedules are kept as JSON, and damaged parts are left out', () {
    final schedule = ClassSchedule(
      id: 's1',
      title: 'First semester',
      classes: [
        ScheduleClass(
          id: 'c1',
          name: 'Math',
          code: 'MATH 1',
          teacher: 'Reyes',
          color: 0xFF1E5BD8,
          meetings: [
            ClassMeeting(
              weekdays: {1, 4},
              start: at(7, 30),
              end: at(9),
              room: 'R1',
            ),
          ],
        ),
      ],
      look: ScheduleLook(design: scheduleDesignOf('night')!, showTeacher: true),
      plannerItems: const {
        'c1': ['p1', 'p2'],
      },
      lastDay: DateTime(2027, 5, 28),
    );
    expect(ClassSchedule.fromJson(schedule.toJson()), schedule);
    // As it was saved before the app kept which class each entry is from.
    final older = ClassSchedule.fromJson({
      ...schedule.toJson(),
      'planner': ['p1', 3, '', 'p2'],
    })!;
    expect(older.isInPlanner, isTrue);
    expect(older.plannerItems, {
      ClassSchedule.unknownClass: ['p1', 'p2'],
    });
    expect(ClassSchedule.fromJson(older.toJson()), older);
    // Entries of classes it doesn't have, and too many of one it has.
    final odd = ClassSchedule.fromJson({
      ...schedule.toJson(),
      'planner': {
        'c1': [for (var i = 0; i < 500; i++) 'p$i'],
        'c9': ['p1'],
        'c2': 'p2',
      },
    })!;
    expect(odd.plannerItems.keys, ['c1']);
    expect(odd.plannerItemIds, hasLength(ScheduleClass.maxMeetings));
    for (final nothing in [null, 'p1', 4, <String>[], <String, Object?>{}]) {
      final out = ClassSchedule.fromJson({
        ...schedule.toJson(),
        'planner': nothing,
      })!;
      expect(out.isInPlanner, isFalse, reason: '$nothing');
    }
    final damaged = ClassSchedule.fromJson({
      'id': 's2',
      'classes': [
        'x',
        {
          'id': 'c2',
          'color': 1,
          'meetings': [
            {
              'days': [1, 9],
              'start': 600,
              'end': 500,
            },
            {
              'days': [9, 2],
              'start': 600,
              'end': 660,
            },
          ],
        },
      ],
      'look': {'style': 'gone'},
    })!;
    expect(damaged.classes.single.meetings.single.weekdays, {2});
    expect(damaged.look, const ScheduleLook());
    expect(schedule.days, [1, 2, 3, 4, 5]);
    expect(schedule.hours, (7, 9));
  });
}
