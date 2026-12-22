import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'file_sizes.dart';

/// All the files the app keeps where only it can use them, to see how much
/// room they take.
class AppFiles {
  /// Looks in [root], by default the app's own folder, and for files made
  /// to share in [temporary], by default the one the system may clear.
  AppFiles({
    Future<Directory> Function()? root,
    Future<Directory> Function()? temporary,
  }) : _findRoot = root ?? _appRoot,
       _findTemporary = temporary ?? getTemporaryDirectory;

  /// On Android and iOS alike, the folder all the app's others are in.
  static Future<Directory> _appRoot() async =>
      (await getApplicationDocumentsDirectory()).parent;

  /// The folders PdfStore and NotebookArchive write files to share in. They
  /// keep them until they make the next.
  static const _shared = ['exports', 'notebook-files'];

  final Future<Directory> Function() _findRoot;
  final Future<Directory> Function() _findTemporary;

  /// The size of each file in bytes, by its path in the app's folder.
  Future<Map<String, int>> sizes() async =>
      fileSizesIn((await _findRoot()).path);

  /// How much room the files made to share take, in bytes.
  Future<int> sharedSize() async {
    var total = 0;
    for (final folder in await _sharedFolders()) {
      for (final size in (await fileSizesIn(folder.path)).values) {
        total += size;
      }
    }
    return total;
  }

  /// Deletes the files made to share, which have been by now.
  Future<void> deleteShared() async {
    for (final folder in await _sharedFolders()) {
      if (await folder.exists()) await folder.delete(recursive: true);
    }
  }

  Future<List<Directory>> _sharedFolders() async {
    final temporary = (await _findTemporary()).path;
    return [for (final name in _shared) Directory(p.join(temporary, name))];
  }
}
