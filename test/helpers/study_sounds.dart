import 'package:lockin_z/data/services/study_sound_player.dart';
import 'package:lockin_z/domain/models/study_timer.dart';

/// A [StudySoundPlayer] that notes what it's told, as words in [events].
class FakeStudySoundPlayer implements StudySoundPlayer {
  final events = <String>[];

  @override
  Future<void> playCalm(CalmSound sound, double volume) async =>
      events.add('play ${sound.name} $volume');

  @override
  void setCalmVolume(double volume) => events.add('volume $volume');

  @override
  Future<void> stopCalm() async => events.add('stop');

  @override
  Future<void> playAlarm(TimerAlarm alarm) async =>
      events.add('alarm ${alarm.name}');

  @override
  Future<void> close() async => events.add('close');
}
