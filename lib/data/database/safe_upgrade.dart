import 'dart:io';

import 'package:drift/drift.dart';

import 'app_database.dart';

/// Changes the database from the version before to one version of it. Runs
/// with everything of the version before in place.
typedef UpgradeStep = Future<void> Function(AppDatabase db, Migrator migrator);

/// The notes were last opened with a newer version of the app, which keeps
/// them in a way this one doesn't know. They're left as they are.
class NewerNotesException implements Exception {
  const NewerNotesException();

  @override
  String toString() => 'The notes are from a newer version of the app.';
}

/// Brings the notes of an older version of the app to this one's, without
/// ever leaving them halfway: everything changes, or nothing does. A copy of
/// them from before stays next to them for a while, in case a change turns
/// out to be wrong later.
class SafeUpgrade {
  const SafeUpgrade(this._db);

  final AppDatabase _db;

  /// How long the copy from before stays. It takes as much room as the
  /// notes, without their files.
  static const keptFor = Duration(days: 14);

  static const _copyName = '.before-update';

  Future<void> run(Migrator migrator, int from, int to) async {
    if (from > to) throw const NewerNotesException();
    // The timer widget may be opening them too.
    await _db.customStatement('PRAGMA busy_timeout = 5000');
    await _keepCopy();
    await _db.transaction(() async {
      // Takes the turn to write, so that the widget waits for this to end.
      await _db.customStatement('DELETE FROM settings WHERE 0');
      var version = await _version();
      if (version > to) throw const NewerNotesException();
      final broken = await _brokenLinks();
      while (version < to) {
        if (version == 1) await _db.addWhatsMissing();
        version++;
        final step = _db.upgradeSteps[version];
        if (step == null) {
          throw StateError('Nothing says how to get to version $version');
        }
        await step(_db, migrator);
      }
      if (await _brokenLinks() > broken) {
        throw StateError('The update would lose what belongs together');
      }
      // Here, and not only once it's done, so it can't be done twice.
      await _db.customStatement('PRAGMA user_version = $to');
    });
  }

  Future<int> _version() async =>
      (await _db.customSelect('PRAGMA user_version').getSingle()).read<int>(
        'user_version',
      );

  /// How many rows belong to one that's not there, such as a page without
  /// its notebook.
  Future<int> _brokenLinks() async =>
      (await _db.customSelect('PRAGMA foreign_key_check').get()).length;

  /// Where the copy goes; null for notes that aren't in a file, as in tests.
  Future<File?> _copy() async {
    final databases = await _db.customSelect('PRAGMA database_list').get();
    final path = databases
        .firstWhere((row) => row.read<String>('name') == 'main')
        .readNullable<String>('file');
    return path == null || path.isEmpty ? null : File('$path$_copyName');
  }

  Future<void> _keepCopy() async {
    final copy = await _copy();
    if (copy == null) return;
    final part = File('${copy.path}.part');
    try {
      if (await part.exists()) await part.delete();
      await _db.customStatement('VACUUM INTO ?', [part.path]);
      await part.rename(copy.path);
    } catch (_) {
      // Such as a full phone. The update still changes all or nothing, and
      // without it they couldn't open their notes at all.
      try {
        if (await part.exists()) await part.delete();
      } on FileSystemException {
        // The next update tries again.
      }
    }
  }

  /// Deletes the copy once it's [keptFor] old.
  Future<void> forgetOldCopy({DateTime? now}) async {
    try {
      final copy = await _copy();
      if (copy == null || !await copy.exists()) return;
      final age = (now ?? DateTime.now()).difference(await copy.lastModified());
      if (age > keptFor) await copy.delete();
    } on FileSystemException {
      // Next time.
    }
  }
}
