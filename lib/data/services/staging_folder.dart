import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// A folder for files on their way into the app, such as downloads. They
/// wait there until the database has their records, then move into their
/// stores, so a cleanup in between can't take them for leftovers.
class StagingFolder {
  /// Uses [directory], by default a folder the system may clear.
  StagingFolder({Future<Directory> Function()? directory})
    : _findDirectory = directory ?? _temporary('downloads');

  /// Uses the folder called [name] among those the system may clear.
  StagingFolder.temporary(String name) : _findDirectory = _temporary(name);

  static Future<Directory> Function() _temporary(String name) =>
      () async => Directory(p.join((await getTemporaryDirectory()).path, name));

  final Future<Directory> Function() _findDirectory;
  late final Future<Directory> _directory = _findDirectory();

  /// Makes the folder, empty, and returns its path.
  Future<String> create() async {
    await delete();
    return (await (await _directory).create(recursive: true)).path;
  }

  /// Deletes the folder and what's left in it.
  Future<void> delete() async {
    final directory = await _directory;
    if (await directory.exists()) await directory.delete(recursive: true);
  }
}
