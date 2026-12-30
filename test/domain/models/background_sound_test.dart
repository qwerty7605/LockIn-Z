import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/domain/models/study_timer.dart';

void main() {
  const id = '0197c1f0-0000-7000-8000-000000000001';
  const cafe = OwnSound(id: id, label: 'Cafe', kind: SoundKind.m4a);

  test('a sound file is called what it was, without its ending', () {
    expect(OwnSound.labelOf('Cafe.mp3'), 'Cafe');
    expect(OwnSound.labelOf('Rain vol. 2.ogg'), 'Rain vol. 2');
    expect(OwnSound.labelOf('Recording'), 'Recording');
    expect(OwnSound.labelOf('  .mp3'), 'My sound');
    expect(OwnSound.labelOf(''), 'My sound');
  });

  test('is kept with the timer, whichever it is', () {
    for (final sound in [CalmSound.fire, cafe]) {
      final timer = const StudyTimer().withChoices(calm: sound);
      final kept = StudyTimer.fromJson(timer.toJson()).calm;
      expect(kept, sound);
      expect(kept.label, sound.label);
    }
    expect(
      (BackgroundSound.fromJson(cafe.toJson()) as OwnSound).kind,
      SoundKind.m4a,
    );
  });

  test('is none when what was kept is damaged', () {
    for (final json in [
      null,
      7,
      'thunder',
      <String, Object?>{},
      {'id': id, 'name': 'Cafe'},
      {'id': id, 'name': 'Cafe', 'kind': 'exe'},
      {'id': 7, 'name': 'Cafe', 'kind': 'mp3'},
    ]) {
      expect(BackgroundSound.fromJson(json), CalmSound.none, reason: '$json');
    }
  });
}
