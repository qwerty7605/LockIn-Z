import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/services/timer_sounds.dart';
import 'package:lockin_z/domain/models/study_timer.dart';

/// The samples of a mono 16-bit WAV file, from -1 to 1.
List<double> samplesOf(Uint8List wav) {
  final data = ByteData.sublistView(wav, 44);
  return [
    for (var i = 0; i + 1 < data.lengthInBytes; i += 2)
      data.getInt16(i, Endian.little) / 32767,
  ];
}

void main() {
  test("the Android app's alarm files are the ones the app makes", () {
    for (final alarm in TimerAlarm.values) {
      final name = alarmFileName(alarm);
      final made = makeTimerAlarm(alarm);
      expect(name == null, made == null, reason: alarm.name);
      if (name == null || made == null) continue;
      final file = File('android/app/src/main/res/raw/$name.wav');
      final kept = samplesOf(file.readAsBytesSync());
      final fresh = samplesOf(made);
      const reason = 'Run dart run tool/make_timer_sounds.dart';
      expect(kept.length, fresh.length, reason: reason);
      // Other computers may round a sample the other way.
      for (var i = 0; i < kept.length; i++) {
        if ((kept[i] - fresh[i]).abs() > 2 / 32767) {
          fail('${alarm.name} differs at sample $i. $reason');
        }
      }
    }
    expect(alarmFileName(TimerAlarm.phone), isNull);
    expect(alarmFileName(TimerAlarm.silent), isNull);
  });

  test('each alarm is short and ends quietly, without a click', () {
    for (final alarm in TimerAlarm.values) {
      final made = makeTimerAlarm(alarm);
      if (made == null) continue;
      final samples = samplesOf(made);
      expect(samples.length / timerSoundRate, lessThan(4), reason: alarm.name);
      final end = samples.sublist(samples.length - timerSoundRate ~/ 100);
      expect(
        end.map((sample) => sample.abs()).reduce(math.max),
        lessThan(0.01),
        reason: alarm.name,
      );
    }
  });
}
