import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/services/voice_recorder.dart';
import 'package:record/record.dart';

void main() {
  test('records without gaps through calls, sounds and headset changes', () {
    expect(VoiceRecorder.config.audioInterruption, AudioInterruptionMode.none);
    expect(VoiceRecorder.config.audioRouteChange, AudioRouteChangeMode.follow);
  });
}
