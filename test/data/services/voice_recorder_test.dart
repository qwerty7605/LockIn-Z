import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/services/voice_recorder.dart';
import 'package:record/record.dart';

void main() {
  test('records without gaps through calls, sounds and headset changes', () {
    expect(VoiceRecorder.config.audioInterruption, AudioInterruptionMode.none);
    expect(VoiceRecorder.config.audioRouteChange, AudioRouteChangeMode.follow);
  });

  test('takes a quiet room for sound, and nothing at all for none', () {
    double decibels(int sample) => 20 * math.log(sample / 32767) / math.ln10;

    // What `record` gives for samples that are all 0.
    expect(-160, lessThanOrEqualTo(VoiceRecorder.noSound));
    expect(decibels(1), lessThanOrEqualTo(VoiceRecorder.noSound));
    expect(decibels(2), greaterThan(VoiceRecorder.noSound));
  });
}
