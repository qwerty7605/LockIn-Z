import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/domain/models/class_schedule.dart';

void main() {
  test('says Room before a room that is only a number or a code', () {
    const written = {
      '204': 'Room 204',
      'CON101A': 'Room CON101A',
      'TBA': 'Room TBA',
      'Room 204': 'Room 204',
      'rm. 204': 'rm. 204',
      'Lab 3': 'Lab 3',
      'GYM': 'GYM',
      'AVR 2': 'AVR 2',
      '': '',
    };
    for (final MapEntry(key: room, value: words) in written.entries) {
      final meeting = ClassMeeting(
        weekdays: const {1},
        start: 480,
        end: 540,
        room: room,
      );
      expect(meeting.roomInWords, words, reason: room);
    }
  });

  group('classes at the same time', () {
    ScheduleClass at(
      String id,
      Set<int> weekdays,
      int start,
      int end, {
      List<ClassMeeting> also = const [],
    }) => ScheduleClass(
      id: id,
      name: id,
      meetings: [
        ClassMeeting(weekdays: weekdays, start: start, end: end),
        ...also,
      ],
    );
    final math = at('Math', {1, 3, 5}, 480, 570);

    test('share a day and part of an hour', () {
      expect(
        math.clashesWith([
          at('Art', {2, 4}, 480, 570),
        ]),
        isEmpty,
      );
      // One may start as the other ends.
      expect(
        math.clashesWith([
          at('Art', {1}, 570, 630),
        ]),
        isEmpty,
      );
      expect(
        math.clashesWith([
          at('Art', {1}, 420, 480),
        ]),
        isEmpty,
      );
      for (final (start, end) in [
        (569, 630),
        (420, 481),
        (500, 510),
        (400, 700),
        (480, 570),
      ]) {
        final art = at('Art', {3, 4, 5}, start, end);
        expect(math.clashesWith([art]), [
          (art, ClassMeeting(weekdays: const {3, 5}, start: start, end: end)),
        ], reason: '$start to $end');
      }
    });

    test('are told of once for each time the other meets', () {
      final art = at(
        'Art',
        {1},
        500,
        600,
        also: const [
          ClassMeeting(weekdays: {2}, start: 500, end: 600),
          ClassMeeting(weekdays: {5}, start: 540, end: 600),
        ],
      );
      expect(
        [
          for (final (_, meeting) in math.clashesWith([art])) meeting.days,
        ],
        [
          [1],
          [5],
        ],
      );
    });

    test("don't count the class itself, but do count its own times", () {
      expect(math.clashesWith([math]), isEmpty);
      final twice = at(
        'Lab',
        {1, 2},
        480,
        570,
        also: const [
          ClassMeeting(weekdays: {2, 3}, start: 540, end: 600, room: 'Lab 3'),
        ],
      );
      expect(twice.clashesWith([twice]), [
        (
          twice,
          const ClassMeeting(
            weekdays: {2},
            start: 540,
            end: 600,
            room: 'Lab 3',
          ),
        ),
      ]);
    });

    test("don't count times that aren't finished yet", () {
      // No day, or no time: end and start are the same.
      expect(math.clashesWith([at('Art', const {}, 480, 570)]), isEmpty);
      expect(
        math.clashesWith([
          at('Art', {1}, 480, 480),
        ]),
        isEmpty,
      );
      expect(at('Art', {1}, 500, 500).clashesWith([math]), isEmpty);
    });
  });
}
