import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/own_sound_repository.dart';
import 'package:lockin_z/data/services/sound_store.dart';
import 'package:lockin_z/domain/models/background_sound.dart';
import 'package:lockin_z/domain/models/outside_text.dart';
import 'package:lockin_z/domain/models/outside_values.dart';
import 'package:path/path.dart' as p;

import '../helpers/hostile_notebook.dart';
import '../helpers/study_sounds.dart';

/// Sound files the user got from anywhere, made to do harm once they're added
/// to study with.
void main() {
  late AppDatabase db;
  late Directory folder;
  late OwnSoundRepository sounds;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    folder = await Directory.systemTemp.createTemp('sound_attack');
    sounds = ownSounds(
      db,
      store: SoundStore(directory: () async => Directory('${folder.path}/s')),
    );
  });

  tearDown(() async {
    await db.close();
    await folder.delete(recursive: true);
  });

  List<String> kept() => [
    for (final file in folder.listSync(recursive: true))
      if (file is File) p.relative(file.path, from: folder.path),
  ];

  test('files that only call themselves sounds are left out', () async {
    for (final content in [
      // Has the player fetch whatever it names.
      '#EXTM3U\nhttps://example.com/listen?to=you\n',
      '[playlist]\nFile1=https://example.com/a.mp3\n',
      '<html><script>location="https://example.com"</script></html>',
      '%PDF-1.7 and more of it',
      'PK\u0003\u0004 and more of it',
      'dex\n035\u0000 and more of it',
      '',
    ]) {
      await expectLater(
        sounds.add(
          soundFile(name: 'song.mp3', bytes: latin1.encode(content)).path,
          name: 'song.mp3',
        ),
        throwsA(isA<NotASoundException>()),
        reason: content,
      );
    }
    expect(await sounds.sounds(), isEmpty);
    expect(kept(), isEmpty);
  });

  test('one that would fill the phone is refused unread', () async {
    final huge = soundFile();
    // Takes no room here, as nothing is written in between.
    huge.openSync(mode: FileMode.append)
      ..truncateSync(5 << 30)
      ..closeSync();
    final time = Stopwatch()..start();
    await expectLater(
      sounds.add(huge.path, name: 'Rain.mp3'),
      throwsA(isA<SoundTooBigException>()),
    );
    expect(time.elapsed, lessThan(const Duration(seconds: 2)));
    expect(kept(), isEmpty);
  });

  test('names lead nowhere, and can be shown', () async {
    final names = [
      '../../databases/lockin_z.mp3',
      r'..\..\settings.mp3',
      '/data/user/0/files/x.mp3',
      'song.mp3\u0000.exe',
      'song\u202E3pm.exe',
      for (final text in hostileTexts.values) '$text.mp3',
    ];
    for (final name in names) {
      final sound = await sounds.add(soundFile().path, name: name);
      expect(sound.label, isNotEmpty);
      expect(sound.label, isNot(contains(hiddenCharacters)));
      expect(sound.label, wellFormed(sound.label));
      expect(sound.label.length, lessThan(1000));
    }
    // They're read back as they were shown.
    final read = await sounds.sounds();
    expect(read, hasLength(names.length));
    for (final sound in read) {
      expect(OwnSound.fromJson(sound.toJson())!.label, sound.label);
    }
    for (final file in kept()) {
      expect(p.dirname(file), 's');
      expect(isId(p.basenameWithoutExtension(file)), isTrue, reason: file);
      expect(p.extension(file), '.mp3');
    }
  });

  test('an ID that leads elsewhere is never opened', () async {
    for (final id in ['../../databases/lockin_z', '', 'a' * 5000, '.']) {
      expect(
        OwnSound.fromJson({'id': id, 'name': 'Cafe', 'kind': 'mp3'}),
        isNull,
      );
      await expectLater(
        SoundStore(directory: () async => folder)
            .pathOf(OwnSound(id: id, label: 'Cafe', kind: SoundKind.mp3)),
        throwsArgumentError,
      );
    }
  });
}
