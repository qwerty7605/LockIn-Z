// Writes the study timer's alarm sounds into the Android app, where its
// notifications play them: `dart run tool/make_timer_sounds.dart`.
// A test checks that the files there match what the app makes.
import 'dart:io';

import 'package:lockin_z/data/services/timer_sounds.dart';
import 'package:lockin_z/domain/models/study_timer.dart';

void main() {
  final folder = Directory('android/app/src/main/res/raw')
    ..createSync(recursive: true);
  for (final alarm in TimerAlarm.values) {
    final name = alarmFileName(alarm);
    final sound = makeTimerAlarm(alarm);
    if (name == null || sound == null) continue;
    File('${folder.path}/$name.wav').writeAsBytesSync(sound);
    stdout.writeln('$name.wav: ${sound.length ~/ 1024} KB');
  }
}
