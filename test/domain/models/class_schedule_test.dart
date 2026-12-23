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
}
