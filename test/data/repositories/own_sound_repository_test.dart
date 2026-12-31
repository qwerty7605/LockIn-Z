import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/own_sound_repository.dart';
import 'package:lockin_z/data/services/sound_store.dart';

import '../../helpers/study_sounds.dart';

void main() {
  late AppDatabase db;
  late Directory folder;
  late FakeStudySoundPlayer player;
  late OwnSoundRepository sounds;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    folder = await Directory.systemTemp.createTemp('own_sounds');
    player = FakeStudySoundPlayer();
    sounds = ownSounds(
      db,
      player: player,
      store: SoundStore(directory: () async => Directory('${folder.path}/s')),
    );
  });

  tearDown(() async {
    await db.close();
    await folder.delete(recursive: true);
  });

  /// The files kept, by what's in them.
  List<String> kept() => [
    for (final file in Directory('${folder.path}/s').listSync(recursive: true))
      (file as File).readAsStringSync(),
  ]..sort();

  test('keeps a copy of a file, and forgets it when told', () async {
    final cafe = soundFile(bytes: 'ID3 of a cafe'.codeUnits);
    final train = soundFile(
      name: 'Train.ogg',
      bytes: 'OggS of trains'.codeUnits,
    );

    final first = await sounds.add(cafe.path, name: 'Cafe.mp3');
    final second = await sounds.add(train.path, name: 'Train.ogg');
    expect(first.label, 'Cafe');
    expect(await sounds.sounds(), [first, second]);
    expect(await sounds.watchSounds().first, [first, second]);
    expect(kept(), ['ID3 of a cafe', 'OggS of trains']);

    await sounds.delete(first);
    expect(await sounds.sounds(), [second]);
    expect(kept(), ['OggS of trains']);
    // What the user picked is theirs.
    expect(cafe.existsSync(), isTrue);
  });

  test('keeps nothing of a file the phone cannot play', () async {
    final first = await sounds.add(soundFile().path, name: 'Cafe.mp3');
    player.playsFiles = false;
    await expectLater(
      sounds.add(soundFile().path, name: 'Broken.mp3'),
      throwsA(isA<NotASoundException>()),
    );
    expect(await sounds.sounds(), [first]);
    expect(kept(), hasLength(1));
  });

  test('clears what is left of one the app was closed on', () async {
    Directory('${folder.path}/s').createSync();
    File('${folder.path}/s/half.mp3.part').writeAsStringSync('half');
    await sounds.add(
      soundFile(bytes: 'ID3 of a cafe'.codeUnits).path,
      name: 'a',
    );
    expect(kept(), ['ID3 of a cafe']);
  });

  test('adds and deletes one after another, however fast they come', () async {
    final first = await sounds.add(soundFile().path, name: 'First.mp3');
    final (second, _, third) = await (
      sounds.add(soundFile().path, name: 'Second.mp3'),
      sounds.delete(first),
      sounds.add(soundFile().path, name: 'Third.mp3'),
    ).wait;
    expect(await sounds.sounds(), [second, third]);
    expect(kept(), hasLength(2));
  });
}
