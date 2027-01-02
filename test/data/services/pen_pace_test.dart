import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/services/pen_pace.dart';

void main() {
  /// Writes [lines] lines whose top speed is [speed].
  void write(PenPace pace, double speed, {int lines = 1}) {
    for (var i = 0; i < lines; i++) {
      pace
        ..loudnessAt(speed / 2)
        ..loudnessAt(speed)
        ..loudnessAt(0)
        ..endLine();
    }
  }

  test('the faster the pen, the louder, and silent when it rests', () {
    final pace = PenPace();

    expect(pace.loudnessAt(0), 0);
    expect(pace.loudnessAt(PenPace.resting), 0);
    final slow = pace.loudnessAt(100);
    final quick = pace.loudnessAt(300);
    expect(slow, greaterThan(0));
    expect(quick, greaterThan(slow * 2));
    expect(pace.loudnessAt(pace.usual), 1);
    expect(pace.loudnessAt(5000), 1);
  });

  test('small, careful writing gets as loud as large, hasty writing', () {
    final careful = PenPace();
    final hasty = PenPace();
    expect(careful.loudnessAt(300), lessThan(0.6));

    write(careful, 300, lines: 40);
    write(hasty, 650, lines: 40);

    expect(careful.loudnessAt(300), greaterThan(0.95));
    expect(hasty.loudnessAt(650), greaterThan(0.95));
    expect(hasty.loudnessAt(300), lessThan(0.4));
  });

  test('one line more or less hardly changes it', () {
    final pace = PenPace();
    write(pace, 400, lines: 40);
    final before = pace.usual;
    write(pace, 700);

    expect(pace.usual, closeTo(before, before * 0.1));
  });

  test('a dot, a very slow line and a flick keep it within its limits', () {
    final pace = PenPace();
    write(pace, 20, lines: 100);
    expect(pace.usual, PenPace().usual);

    write(pace, 90, lines: 200);
    expect(pace.usual, PenPace.slowest);

    write(pace, 20000, lines: 200);
    expect(pace.usual, PenPace.fastest);
  });

  test('the sample word is three lines, with the pen lifted between', () {
    final speeds = [
      for (var ms = 0; ms < SampleWord.length.inMilliseconds; ms += 5)
        SampleWord.speedAt(Duration(milliseconds: ms)),
    ];

    var lines = 0;
    for (final (i, speed) in speeds.indexed) {
      if (speed != null && (i == 0 || speeds[i - 1] == null)) lines++;
      if (speed != null) expect(speed, inInclusiveRange(0, 1));
    }
    expect(lines, 3);
    expect(speeds.first, isNotNull);
    expect(speeds.last, isNotNull);
    expect(SampleWord.speedAt(SampleWord.length), isNull);
  });
}
