import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/own_sound_repository.dart';
import 'package:lockin_z/data/services/sound_store.dart';
import 'package:lockin_z/data/services/study_sound_player.dart';
import 'package:lockin_z/domain/models/study_timer.dart';

/// A [StudySoundPlayer] that notes what it's told, as words in [events].
class FakeStudySoundPlayer implements StudySoundPlayer {
  final events = <String>[];

  /// Whether the phone can play the user's files.
  bool playsFiles = true;

  /// The headphones: an event takes them off.
  final headphones = StreamController<void>.broadcast(sync: true);

  @override
  Future<void> playCalm(BackgroundSound sound, double volume) async =>
      events.add(
        'play ${sound is CalmSound ? sound.name : sound.label} '
        '$volume',
      );

  @override
  void setCalmVolume(double volume) => events.add('volume $volume');

  @override
  Future<void> stopCalm({bool atOnce = false}) async =>
      events.add(atOnce ? 'stop at once' : 'stop');

  @override
  Stream<void> get headphonesOff => headphones.stream;

  @override
  Future<bool> canPlay(OwnSound sound) async => playsFiles;

  @override
  Future<void> playAlarm(TimerAlarm alarm) async =>
      events.add('alarm ${alarm.name}');

  @override
  Future<void> close() async => events.add('close');
}

/// A [SoundStore] that keeps no files: only which sounds have one, in
/// [kept].
class MemorySoundStore implements SoundStore {
  final kept = <OwnSound>{};

  @override
  Future<String> pathOf(OwnSound sound) async => sound.id;

  @override
  Future<void> keep(OwnSound sound, String source) async => kept.add(sound);

  @override
  Future<void> keepOnly(Iterable<OwnSound> sounds) async =>
      kept.retainAll(sounds);
}

/// The user's sound files, kept in [db] and [store], without real files.
OwnSoundRepository ownSounds(
  AppDatabase db, {
  FakeStudySoundPlayer? player,
  SoundStore? store,
}) => OwnSoundRepository(
  db,
  store: store ?? MemorySoundStore(),
  player: player ?? FakeStudySoundPlayer(),
);

/// A real file called [name] with [bytes] in it, by default how an MP3 file
/// begins, until the test ends.
File soundFile({String name = 'Cafe.mp3', List<int>? bytes}) {
  final folder = Directory.systemTemp.createTempSync('sound_test');
  addTearDown(() => folder.deleteSync(recursive: true));
  return File('${folder.path}/$name')
    ..writeAsBytesSync(bytes ?? [...'ID3'.codeUnits, 4, ...List.filled(20, 0)]);
}
