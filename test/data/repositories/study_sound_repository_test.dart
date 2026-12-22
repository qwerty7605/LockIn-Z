import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/repositories/study_sound_repository.dart';
import 'package:lockin_z/domain/models/study_timer.dart';

import '../../helpers/study_sounds.dart';

void main() {
  test('plays the calm sound wanted, and stops it', () {
    final player = FakeStudySoundPlayer();
    final sounds = StudySoundRepository(player)
      ..setCalm(CalmSound.rain, 0.5)
      ..setCalm(CalmSound.rain, 0.5)
      ..setCalmVolume(0.3)
      ..setCalm(CalmSound.none, 0.3)
      ..setCalm(CalmSound.none, 0.3);
    expect(player.events, ['play rain 0.5', 'volume 0.3', 'stop']);
    expect(sounds.playing, CalmSound.none);
  });

  // Uses the test's pretend clock for the few seconds a sound is tried.
  testWidgets('a sound tried plays a few seconds, then what was playing '
      'comes back', (tester) async {
    final player = FakeStudySoundPlayer();
    final sounds = StudySoundRepository(player)
      ..setCalm(CalmSound.fan, 0.5)
      ..tryCalm(CalmSound.waves, 0.4);
    expect(sounds.playing, CalmSound.waves);

    await tester.pump(StudySoundRepository.previewLength);
    expect(sounds.playing, CalmSound.fan);
    expect(player.events, ['play fan 0.5', 'play waves 0.4', 'play fan 0.5']);

    // Trying what plays already changes nothing.
    sounds.tryCalm(CalmSound.fan, 0.5);
    await tester.pump(StudySoundRepository.previewLength);
    expect(player.events, hasLength(3));
  });

  test('plays an alarm to hear it', () async {
    final player = FakeStudySoundPlayer();
    await StudySoundRepository(player).tryAlarm(TimerAlarm.bell);
    expect(player.events, ['alarm bell']);
  });
}
