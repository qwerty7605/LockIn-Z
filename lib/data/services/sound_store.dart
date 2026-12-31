import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../domain/models/background_sound.dart';
import 'file_names.dart';

/// The sound files the user added to study with, each named by its ID, in
/// storage only the app can change.
class SoundStore {
  /// Keeps the files in [directory], or by default in the app's support
  /// folder.
  SoundStore({Future<Directory> Function()? directory})
    : _findDirectory =
          directory ??
          (() async => Directory(
            p.join((await getApplicationSupportDirectory()).path, 'sounds'),
          ));

  final Future<Directory> Function() _findDirectory;

  // Found on first use, so creating the store touches no files.
  late final Future<Directory> _directory = _findDirectory();

  /// Where the copy of [sound]'s file is.
  Future<String> pathOf(OwnSound sound) async => p.join(
    (await _directory).path,
    '${safeFileId(sound.id)}.${sound.kind.name}',
  );

  /// Keeps a copy of the file at [source] as [sound]'s.
  Future<void> keep(OwnSound sound, String source) async {
    final target = File(await pathOf(sound));
    await target.parent.create(recursive: true);
    // Under its own name only once it's whole.
    final part = File('${target.path}.part');
    try {
      await File(source).copy(part.path);
      await part.rename(target.path);
    } on FileSystemException {
      if (await part.exists()) await part.delete();
      rethrow;
    }
  }

  /// Deletes the files of all sounds but [sounds].
  Future<void> keepOnly(Iterable<OwnSound> sounds) async {
    final directory = await _directory;
    if (!await directory.exists()) return;
    final kept = {for (final sound in sounds) await pathOf(sound)};
    await for (final entity in directory.list()) {
      if (entity is File && !kept.contains(entity.path)) await entity.delete();
    }
  }
}
