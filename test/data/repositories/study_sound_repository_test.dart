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

  test('is quiet once headphones come off, until it\'s picked again or focus '
      'starts anew', () {
    final player = FakeStudySoundPlayer();
    final sounds = StudySoundRepository(player);
    // Nothing plays, so there's nothing to listen for.
    expect(player.headphones.hasListener, isFalse);
    sounds.setCalm(CalmSound.rain, 0.5);
    player.headphones.add(null);
    expect(player.events, ['play rain 0.5', 'stop at once']);
    expect(sounds.isPaused, isTrue);
    expect(sounds.playing, CalmSound.none);
    expect(player.headphones.hasListener, isFalse);

    // Leaving the app and coming back, or another volume, mustn't bring it
    // back.
    sounds
      ..setCalm(CalmSound.rain, 0.5, isAway: true)
      ..setCalm(CalmSound.rain, 0.5)
      ..setCalmVolume(0.7);
    expect(player.events, hasLength(2));

    sounds.playAgain();
    expect(player.events.last, 'play rain 0.7');
    expect(sounds.isPaused, isFalse);

    player.headphones.add(null);
    expect(sounds.isPaused, isTrue);
    sounds
      ..setCalm(CalmSound.none, 0.7)
      ..setCalm(CalmSound.rain, 0.7);
    expect(player.events.last, 'play rain 0.7');
    expect(sounds.isPaused, isFalse);

    // Another one picked instead.
    player.headphones.add(null);
    sounds.setCalm(CalmSound.fan, 0.7);
    expect(player.events.last, 'play fan 0.7');
  });

  testWidgets('a sound being tried stops too when headphones come off', (
    tester,
  ) async {
    final player = FakeStudySoundPlayer();
    final sounds = StudySoundRepository(player)..tryCalm(CalmSound.waves, 0.4);
    player.headphones.add(null);
    expect(player.events, ['play waves 0.4', 'stop at once']);
    // Focus doesn't run, so nothing is waiting to go on.
    expect(sounds.isPaused, isFalse);
    await tester.pump(StudySoundRepository.previewLength);
    expect(player.events, hasLength(2));
  });

  test('plays an alarm to hear it', () async {
    final player = FakeStudySoundPlayer();
    await StudySoundRepository(player).tryAlarm(TimerAlarm.bell);
    expect(player.events, ['alarm bell']);
  });
}
