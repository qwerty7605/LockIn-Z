import 'dart:convert';
import 'dart:io';

import 'package:uuid/uuid.dart';

import '../../domain/models/background_sound.dart';
import '../database/app_database.dart';
import '../services/sound_file.dart';
import '../services/sound_store.dart';
import '../services/study_sound_player.dart';

/// A file that isn't a sound this phone can play.
class NotASoundException implements Exception {
  const NotASoundException();
}

/// A sound file bigger than [OwnSoundRepository.biggest].
class SoundTooBigException implements Exception {
  const SoundTooBigException();
}

/// Keeps the sound files the user added to study with: the list of them in
/// the settings table, and copies of the files.
class OwnSoundRepository {
  OwnSoundRepository(
    this._db, {
    required this._store,
    required this._player,
    this._uuid = const Uuid(),
  });

  final AppDatabase _db;
  final SoundStore _store;
  final StudySoundPlayer _player;
  final Uuid _uuid;
  Future<void> _busy = Future.value();

  static const _key = 'own_sounds';

  /// In bytes: over an hour of the best MP3, or three of the usual.
  static const biggest = 200000000;

  /// The sounds, oldest first.
  Stream<List<OwnSound>> watchSounds() =>
      (_db.select(_db.settings)..where((row) => row.key.equals(_key)))
          .watchSingleOrNull()
          .map((row) => _listFrom(row?.value));

  Future<List<OwnSound>> sounds() async {
    final row = await (_db.select(
      _db.settings,
    )..where((row) => row.key.equals(_key))).getSingleOrNull();
    return _listFrom(row?.value);
  }

  /// Keeps a copy of the file at [path], called [name]. Throws a
  /// [NotASoundException] or a [SoundTooBigException] if it can't be used.
  Future<OwnSound> add(String path, {required String name}) =>
      _oneAtATime(() async {
        if (await File(path).length() > biggest) {
          throw const SoundTooBigException();
        }
        final kind = await soundKindOfFile(path);
        if (kind == null) throw const NotASoundException();
        final sound = OwnSound(
          id: _uuid.v7(),
          label: OwnSound.labelOf(name),
          kind: kind,
        );
        final sounds = await this.sounds();
        // Deletes what's left if the app was closed while adding one.
        await _store.keepOnly(sounds);
        await _store.keep(sound, path);
        // The copy is what plays from now on, and nobody else named it.
        if (!await _player.canPlay(sound)) {
          await _store.keepOnly(sounds);
          throw const NotASoundException();
        }
        await _write([...sounds, sound]);
        return sound;
      });

  /// Deletes the app's copy of [sound].
  Future<void> delete(OwnSound sound) => _oneAtATime(() async {
    final others = [
      for (final other in await sounds())
        if (other != sound) other,
    ];
    await _write(others);
    await _store.keepOnly(others);
  });

  static List<OwnSound> _listFrom(String? value) {
    if (value == null) return const [];
    try {
      final json = jsonDecode(value);
      return [
        if (json is List<Object?>)
          for (final sound in json) ?OwnSound.fromJson(sound),
      ];
    } on FormatException {
      return const [];
    }
  }

  Future<void> _write(List<OwnSound> sounds) => _db
      .into(_db.settings)
      .insertOnConflictUpdate(
        SettingRow(
          key: _key,
          value: jsonEncode([for (final sound in sounds) sound.toJson()]),
        ),
      );

  Future<T> _oneAtATime<T>(Future<T> Function() task) {
    final result = _busy.then((_) => task());
    _busy = result.then<void>((_) {}, onError: (_) {});
    return result;
  }
}
