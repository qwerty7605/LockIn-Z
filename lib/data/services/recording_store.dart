import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'file_names.dart';
import 'move_file.dart';

/// The app's recordings, each named by its ID, in storage only the app can
/// change. A recording is written as AAC frames to `<id>.aac`, which stays
/// playable if recording is cut off, and repacked as `<id>.m4a` once it's
/// finished.
class RecordingStore {
  /// Keeps the files in [directory], or by default in the app's support
  /// folder.
  RecordingStore({Future<Directory> Function()? directory})
    : _findDirectory = directory ?? _appDirectory;

  static Future<Directory> _appDirectory() async => Directory(
    p.join((await getApplicationSupportDirectory()).path, 'recordings'),
  );

  static const _extensions = {'.aac', '.m4a'};

  final Future<Directory> Function() _findDirectory;

  // Found on first use, so creating the store touches no files.
  late final Future<Directory> _directory = _findDirectory();

  /// Where recording [id] is written while it records.
  Future<String> capturePath(String id) async =>
      p.join((await _directory).path, '${safeFileId(id)}.aac');

  /// The finished recording [id].
  Future<String> pathOf(String id) async =>
      p.join((await _directory).path, '${safeFileId(id)}.m4a');

  /// [capturePath], once its folder exists.
  Future<String> newCapturePath(String id) async {
    await (await _directory).create(recursive: true);
    return capturePath(id);
  }

  /// Keeps a copy of finished recording [fromId] as [toId].
  Future<void> copy(String fromId, String toId) async {
    await File(await pathOf(fromId)).copy(await pathOf(toId));
  }

  /// Keeps the finished recording at [sourcePath] as [id], moving it
  /// here.
  Future<void> moveIn(String id, String sourcePath) async =>
      moveFileIn(sourcePath, await pathOf(id));

  /// Deletes what was recorded of [id] before it was finished.
  Future<void> deleteCapture(String id) async => _delete(await capturePath(id));

  /// Deletes recording [id], finished or not.
  Future<void> delete(String id) async {
    await deleteCapture(id);
    await _delete(await pathOf(id));
  }

  /// The IDs of all the recordings kept, finished or not.
  Future<Set<String>> fileIds() => _ids(_extensions);

  /// The IDs of the finished recordings kept.
  Future<Set<String>> finishedIds() => _ids(const {'.m4a'});

  Future<Set<String>> _ids(Set<String> extensions) async {
    final directory = await _directory;
    if (!await directory.exists()) return {};
    return {
      await for (final entity in directory.list())
        if (entity is File && extensions.contains(p.extension(entity.path)))
          p.basenameWithoutExtension(entity.path),
    };
  }

  static Future<void> _delete(String path) async {
    final file = File(path);
    if (await file.exists()) await file.delete();
  }
}
