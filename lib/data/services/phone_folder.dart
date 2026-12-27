import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;

import 'file_sizes.dart';
import 'pretend_plans.dart';

/// The `LockIn Z` folder in the device's Documents folder, where people find
/// their files with any app. Paths are relative to it.
///
/// Since version 11, Android lets apps keep files there without asking;
/// before, the user must allow it. The files stay when the app is
/// uninstalled. Once it's installed again, Android only lets it see that
/// they're there and how big they are, not open, move or delete them.
class PhoneFolder {
  /// Uses the device's Documents folder, or the one [documents] gives: null
  /// where the app may not keep files.
  PhoneFolder({
    Future<String?> Function()? documents,
    Future<int> Function()? freeBytes,
  }) : isAvailable = documents != null || Platform.isAndroid,
       _findDocuments = documents ?? _deviceDocuments,
       _freeBytes = freeBytes ?? _deviceFreeBytes;

  /// A preview keeps its files apart. It's another app to Android, which lets
  /// no app write over another one's file, so the real app's next backup
  /// would fail wherever the preview's lay under the same name.
  static const name = isPlansPreview ? 'LockIn Z Preview' : 'LockIn Z';

  /// How much room copies leave on the device, for the app's own notes and
  /// for everything else on it.
  static const spareBytes = 500 * 1024 * 1024;

  static const _channel = MethodChannel('lockin_z/phone_folder');

  /// Files are copied under a name starting with this, so one cut off never
  /// looks finished.
  static const _unfinished = '.copying-';

  static Future<String?> _deviceDocuments() async {
    if (!Platform.isAndroid) return null;
    return _channel.invokeMethod<String>('documents');
  }

  static Future<int> _deviceFreeBytes() async =>
      await _channel.invokeMethod<int>('freeBytes') ?? 0;

  /// Whether devices like this one have such a folder: iOS has none.
  final bool isAvailable;

  final Future<String?> Function() _findDocuments;
  final Future<int> Function() _freeBytes;

  /// How much room is left on the device, in bytes.
  Future<int> freeBytes() => _freeBytes();

  /// The folder's full path, whether or not it's there; null where the app
  /// may not keep files.
  Future<String?> path() async {
    final documents = await _findDocuments();
    return documents == null ? null : p.join(documents, name);
  }

  /// The folder's full path, once it's open.
  late String _root;

  /// Whether [open] had to make the folder: it's the first time, or someone
  /// deleted all of it.
  bool get isNew => _isNew;
  bool _isNew = false;

  /// Makes the folder if it isn't there, and returns whether it can be used:
  /// not where the app may not keep files. Call it before anything else.
  Future<bool> open() async {
    final path = await this.path();
    if (path == null) return false;
    _root = path;
    final root = Directory(_root);
    _isNew = !await root.exists();
    await root.create(recursive: true);
    // Keeps recordings out of music players, and images out of galleries.
    final noMedia = File(p.join(_root, '.nomedia'));
    if (!await noMedia.exists()) await _try(noMedia.create);
    await for (final entity in root.list()) {
      if (p.basename(entity.path).startsWith(_unfinished)) {
        await _try(entity.delete);
      }
    }
    return true;
  }

  /// How much room the files in the folder take, in bytes. Unlike [open],
  /// doesn't make it.
  Future<int> size() async {
    final path = await this.path();
    if (path == null) return 0;
    final sizes = await fileSizesIn(path);
    return sizes.values.fold<int>(0, (sum, size) => sum + size);
  }

  /// Whether the file at [path] is there.
  Future<bool> has(String path) => File(p.join(_root, path)).exists();

  /// Copies the file at [source] to [path], or to the next free name like
  /// `Week 1 (2).pdf`, and returns which. [taken] holds the paths other
  /// copies have, in lower case. Any other file there with the same name
  /// and size is the same file, from before the app was installed again.
  ///
  /// Throws [PhoneFullException] if there's too little room.
  Future<String> save(
    String source,
    String path, {
    required Set<String> taken,
  }) async {
    final size = await File(source).length();
    final free = await _nextFree(path, taken, sameSizeAs: size);
    final target = File(p.join(_root, free));
    if (await target.exists()) return free;
    if (await _freeBytes() - size < spareBytes) throw PhoneFullException();

    final copy = File(
      p.join(_root, '$_unfinished${DateTime.now().microsecondsSinceEpoch}'),
    );
    try {
      await target.parent.create(recursive: true);
      await File(source).copy(copy.path);
      await copy.rename(target.path);
    } catch (_) {
      await _try(copy.delete);
      rethrow;
    }
    return free;
  }

  /// Moves the file at [path] to [target], or to the next free name, and
  /// returns where it is now. It's still at [path] if the user took it away,
  /// or if it's from before the app was installed again.
  Future<String> move(
    String path,
    String target, {
    required Set<String> taken,
  }) async {
    final file = File(p.join(_root, path));
    if (!await file.exists()) return path;
    final free = await _nextFree(target, taken);
    final moved = await _try(() async {
      await Directory(p.join(_root, p.dirname(free))).create(recursive: true);
      await file.rename(p.join(_root, free));
    });
    await _deleteEmptyFolders(p.dirname(moved ? path : free));
    return moved ? free : path;
  }

  /// Deletes the file at [path], and the folders that leaves empty.
  Future<void> delete(String path) async {
    final file = File(p.join(_root, path));
    if (await file.exists()) await _try(file.delete);
    await _deleteEmptyFolders(p.dirname(path));
  }

  /// [path] if it's free, or the first that is with a number. With
  /// [sameSizeAs], a file of that size will do too.
  Future<String> _nextFree(
    String path,
    Set<String> taken, {
    int? sameSizeAs,
  }) async {
    for (var number = 1; ; number++) {
      final candidate = number == 1
          ? path
          : '${p.withoutExtension(path)} ($number)${p.extension(path)}';
      if (taken.contains(candidate.toLowerCase())) continue;
      final file = File(p.join(_root, candidate));
      if (!await file.exists()) return candidate;
      if (sameSizeAs != null && await file.length() == sameSizeAs) {
        return candidate;
      }
    }
  }

  /// Deletes [folder] and those it's in, while they're empty. Android keeps
  /// folders with files in them, also files the app can't see.
  Future<void> _deleteEmptyFolders(String folder) async {
    for (; folder != '.'; folder = p.dirname(folder)) {
      final directory = Directory(p.join(_root, folder));
      if (await directory.exists() && !await _try(directory.delete)) return;
    }
  }

  /// Does [change], and returns whether Android let the app do it.
  static Future<bool> _try(Future<void> Function() change) async {
    try {
      await change();
      return true;
    } on FileSystemException {
      return false;
    }
  }
}

/// A file wasn't copied, because there's too little room on the device.
class PhoneFullException implements Exception {
  @override
  String toString() => 'Too little room on the device for another copy';
}
