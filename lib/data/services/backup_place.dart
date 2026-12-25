import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;

import '../../domain/models/notebook_file.dart';
import '../../domain/models/outside_text.dart';
import '../../domain/models/phone_backup.dart';
import 'phone_folder.dart';

/// A `LockIn Z` folder with backups, and the copies of PDFs, pictures and
/// recordings that go with them: the one on this device, or one the user
/// picked.
///
/// Any app may put files in such a folder, so what's in it isn't trusted,
/// and neither are the paths a backup says its copies are at.
abstract interface class BackupPlace {
  /// The backups there, newest first, but only the newest [mostBackups].
  Future<List<BackupFile>> backups();

  /// Whether the copies of files are there too, and not only backups, as
  /// when the user picked the folder in the `LockIn Z` folder. Known once
  /// [backups] looked.
  bool get hasCopies;

  /// Copies the backup called [name] to [target]. Returns false if it's
  /// gone.
  Future<bool> copyBackup(String name, String target);

  /// Copies the file at [path] in the folder to [target]. Returns false if
  /// there's none.
  Future<bool> copyFile(String path, String target);

  /// The most backups listed. The app keeps a few, but anyone may add to
  /// them.
  static const mostBackups = 100;

  /// The folder in the `LockIn Z` folder that has the backups.
  static const folder = 'Backup';

  /// What the names of backups start with, before their day.
  static const namePrefix = 'LockIn Z backup ';

  /// The name of the backup of [day], such as
  /// `LockIn Z backup 2026-12-25.lockinz`, or with [number] from 2 up, such
  /// as `LockIn Z backup 2026-12-25 (2).lockinz`.
  static String nameFor(DateTime day, {int number = 1}) {
    String two(int number) => '$number'.padLeft(2, '0');
    final date = '${day.year}-${two(day.month)}-${two(day.day)}';
    return '$namePrefix$date${number == 1 ? '' : ' ($number)'}'
        '.${NotebookFile.extension}';
  }

  /// Whether a file called [name] may be a backup. Anyone may name one, and
  /// the name is shown, so it has to look like what it is.
  static bool isBackup(String name) =>
      !name.startsWith('.') &&
      name.toLowerCase().endsWith('.${NotebookFile.extension}') &&
      wellFormed(name) == name &&
      !hiddenCharacters.hasMatch(name);

  /// The newest of [backups], newest first.
  static List<BackupFile> newestOf(Iterable<BackupFile> backups) =>
      (backups.toList()..sort((a, b) {
            final byTime = b.savedAt.compareTo(a.savedAt);
            return byTime != 0 ? byTime : b.name.compareTo(a.name);
          }))
          .take(mostBackups)
          .toList();

  /// The parts of [path], from the folder down. Null if it could lead
  /// anywhere but to a file in the folder.
  static List<String>? partsOf(String path) {
    if (path.isEmpty || path.length > 1000) return null;
    if (path.contains('\\') || path.contains('\x00')) return null;
    final parts = path.split('/');
    final leadsOut = parts.any(
      (part) => part.isEmpty || part == '.' || part == '..',
    );
    return leadsOut ? null : parts;
  }
}

/// The backups in the [PhoneFolder], which the app makes there itself.
class BackupFolder implements BackupPlace {
  BackupFolder(this._folder);

  /// How much room backups leave on the device. Less than copies of PDFs and
  /// recordings do: they're small, and have what matters most.
  static const spareBytes = 100 * 1024 * 1024;

  /// Backups are written under a name starting with this, so one cut off
  /// never looks finished.
  static const _unfinished = '.saving-';

  final PhoneFolder _folder;

  /// See [PhoneFolder.isAvailable].
  bool get isAvailable => _folder.isAvailable;

  @override
  bool get hasCopies => true;

  Future<String?> _path() async {
    final path = await _folder.path();
    return path == null ? null : p.join(path, BackupPlace.folder);
  }

  /// Where to write a new backup of about [size] bytes, for [keep]. Null
  /// where the app may not keep files, or while the `LockIn Z` folder isn't
  /// there: it's for PhoneFolderRepository to make it, with the copies.
  /// Throws [PhoneFullException] if there's too little room.
  Future<String?> newPath({required int size}) async {
    final root = await _folder.path();
    if (root == null || !await Directory(root).exists()) return null;
    if (await _folder.freeBytes() - size < spareBytes) {
      throw PhoneFullException();
    }
    final folder = Directory(p.join(root, BackupPlace.folder));
    await folder.create(recursive: true);
    // Cut off, such as when Android closed the app.
    await for (final entity in folder.list()) {
      if (p.basename(entity.path).startsWith(_unfinished)) {
        await _try(entity.delete);
      }
    }
    final now = DateTime.now().microsecondsSinceEpoch;
    return p.join(folder.path, '$_unfinished$now');
  }

  /// Puts the backup written at [path], made at [savedAt], among the others,
  /// in place of the one called [replacing], or under the first free name for
  /// its day, and returns it.
  Future<BackupFile> keep(
    String path, {
    required DateTime savedAt,
    String? replacing,
  }) async {
    final file = File(path);
    // On the device for sure, so a battery that runs out right after can't
    // leave an empty file in place of a good one.
    final written = await file.open(mode: FileMode.append);
    try {
      await written.flush();
    } finally {
      await written.close();
    }
    final size = await file.length();
    final folder = p.dirname(path);
    if (replacing != null &&
        await _try(() => file.rename(p.join(folder, replacing)))) {
      return BackupFile(name: replacing, savedAt: savedAt, size: size);
    }
    for (var number = 1; ; number++) {
      final name = BackupPlace.nameFor(savedAt.toLocal(), number: number);
      // Also taken by one from before the app was installed again, which
      // the app can't read or replace.
      if (await File(p.join(folder, name)).exists()) continue;
      await file.rename(p.join(folder, name));
      return BackupFile(name: name, savedAt: savedAt, size: size);
    }
  }

  /// What tells the backup called [name] from any other put in its place,
  /// such as by the user copying the folder from another device. Null if it
  /// isn't there.
  Future<String?> stampOf(String name) async {
    final path = await pathOf(name);
    if (path == null) return null;
    final stat = await File(path).stat();
    return '${stat.size}-${stat.modified.millisecondsSinceEpoch}';
  }

  /// Deletes what was written at [path] for [keep], if it won't be kept.
  Future<void> discard(String path) => _try(File(path).delete);

  /// The full path of the backup called [name]; null if it isn't there.
  Future<String?> pathOf(String name) async {
    final folder = await _path();
    if (folder == null || BackupPlace.partsOf(name)?.length != 1) return null;
    final path = p.join(folder, name);
    return await File(path).exists() ? path : null;
  }

  /// Deletes the backup called [name].
  Future<void> delete(String name) async {
    final path = await pathOf(name);
    if (path != null) await _try(File(path).delete);
  }

  /// The day of the newest backup up to [today], also if the app can't read
  /// it, being from before it was installed again. Android then only says
  /// whether there's a file with some name. Null if there's none in two
  /// years.
  Future<DateTime?> newestDay(DateTime today) async {
    final folder = await _path();
    if (folder == null || !await Directory(folder).exists()) return null;
    for (var back = 0; back < 2 * 366; back++) {
      final day = DateTime(today.year, today.month, today.day - back);
      final path = p.join(folder, BackupPlace.nameFor(day));
      if (await File(path).exists()) return day;
    }
    return null;
  }

  @override
  Future<List<BackupFile>> backups() async {
    final folder = await _path();
    if (folder == null) return const [];
    final backups = <BackupFile>[];
    try {
      await for (final file in Directory(folder).list(followLinks: false)) {
        final name = p.basename(file.path);
        if (file is! File || !BackupPlace.isBackup(name)) continue;
        final stat = await file.stat();
        backups.add(
          BackupFile(name: name, savedAt: stat.modified, size: stat.size),
        );
      }
    } on FileSystemException {
      // The folder isn't there, or can't be read.
    }
    return BackupPlace.newestOf(backups);
  }

  @override
  Future<bool> copyBackup(String name, String target) =>
      copyFile('${BackupPlace.folder}/$name', target);

  @override
  Future<bool> copyFile(String path, String target) async {
    final root = await _folder.path();
    final parts = BackupPlace.partsOf(path);
    if (root == null || parts == null) return false;
    final source = File(p.joinAll([root, ...parts]));
    try {
      // Whatever the path goes through, it has to end up in the folder.
      final found = await source.resolveSymbolicLinks();
      final inside = await Directory(root).resolveSymbolicLinks();
      if (!p.isWithin(inside, found)) return false;
      if (await FileSystemEntity.type(found) != FileSystemEntityType.file) {
        return false;
      }
      await File(found).copy(target);
      return true;
    } on FileSystemException catch (error) {
      // No room left is worth telling; a file that's gone or from before the
      // app was installed again isn't there for the app.
      if (error.osError?.errorCode == _noRoom) throw PhoneFullException();
      return false;
    }
  }

  /// What Android and iOS call a device with no room left.
  static const _noRoom = 28;

  /// Does [change], and returns whether Android let the app do it: not with
  /// files from before it was installed again.
  static Future<bool> _try(Future<void> Function() change) async {
    try {
      await change();
      return true;
    } on FileSystemException {
      return false;
    }
  }
}

/// A `LockIn Z` folder the user picked, with Android's own screen for it,
/// which lets the app read what's in it until the device restarts.
class PickedFolder implements BackupPlace {
  PickedFolder(this._id);

  static const _channel = MethodChannel('lockin_z/picked_folder');

  /// Has the user pick a folder, starting at the `LockIn Z` folder in
  /// Documents, and returns it; null if they didn't.
  static Future<PickedFolder?> pick() async {
    if (!Platform.isAndroid) return null;
    final id = await _channel.invokeMethod<String>('pick', {
      'start': 'Documents/${PhoneFolder.name}',
    });
    return id == null ? null : PickedFolder(id);
  }

  /// What Android calls the folder.
  final String _id;

  /// The folder with the backups, and the one with the copies of files,
  /// from the one picked. Others than those asked for do too: Documents,
  /// which has the `LockIn Z` folder, and the one with the backups alone.
  static const _folders = [
    (backups: BackupPlace.folder, copies: ''),
    (
      backups: '${PhoneFolder.name}/${BackupPlace.folder}',
      copies: '${PhoneFolder.name}/',
    ),
    (backups: '', copies: null),
  ];
  var _found = _folders.first;

  @override
  bool get hasCopies => _found.copies != null;

  @override
  Future<List<BackupFile>> backups() async {
    for (final folder in _folders) {
      final backups = await _backupsIn(folder.backups);
      if (backups.isEmpty) continue;
      _found = folder;
      return backups;
    }
    return const [];
  }

  Future<List<BackupFile>> _backupsIn(String path) async {
    final files = await _channel.invokeListMethod<Object?>('list', {
      'folder': _id,
      'path': path,
    });
    return BackupPlace.newestOf([
      for (final file in files ?? const [])
        if (file
            case {
              'name': final String name,
              'modified': final int modified,
              'size': final int size,
            }
            when BackupPlace.isBackup(name))
          BackupFile(
            name: name,
            savedAt: DateTime.fromMillisecondsSinceEpoch(modified),
            size: size,
          ),
    ]);
  }

  @override
  Future<bool> copyBackup(String name, String target) => _copy(
    [if (_found.backups.isNotEmpty) _found.backups, name].join('/'),
    target,
  );

  @override
  Future<bool> copyFile(String path, String target) async =>
      switch (_found.copies) {
        final folder? => _copy('$folder$path', target),
        null => false,
      };

  Future<bool> _copy(String path, String target) async {
    if (BackupPlace.partsOf(path) == null) return false;
    try {
      return await _channel.invokeMethod<bool>('copy', {
            'folder': _id,
            'path': path,
            'target': target,
          }) ??
          false;
    } on PlatformException catch (error) {
      if (error.code == 'full') throw PhoneFullException();
      return false;
    }
  }
}
