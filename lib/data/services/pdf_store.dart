import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// The app's own copies of imported PDFs, each named by its ID, in storage
/// only the app can change. The user's originals can then be moved or
/// deleted, and are never modified.
class PdfStore {
  /// Keeps the files in [directory], or by default in the app's support
  /// folder.
  PdfStore({Future<Directory> Function()? directory})
    : _findDirectory = directory ?? _appDirectory;

  static Future<Directory> _appDirectory() async =>
      Directory(p.join((await getApplicationSupportDirectory()).path, 'pdfs'));

  final Future<Directory> Function() _findDirectory;

  // Found on first use, so creating the store touches no files.
  late final Future<Directory> _directory = _findDirectory();

  Future<String> pathOf(String fileId) async =>
      p.join((await _directory).path, '$fileId.pdf');

  /// Copies the file at [sourcePath] in as [fileId], and returns the copy's
  /// path.
  Future<String> copyIn(String fileId, String sourcePath) async {
    final directory = await _directory;
    await directory.create(recursive: true);
    final copy = await File(sourcePath).copy(await pathOf(fileId));
    return copy.path;
  }

  Future<void> delete(String fileId) async {
    final file = File(await pathOf(fileId));
    if (await file.exists()) await file.delete();
  }

  /// The IDs of all the PDFs kept.
  Future<Set<String>> fileIds() async {
    final directory = await _directory;
    if (!await directory.exists()) return {};
    return {
      await for (final entity in directory.list())
        if (entity is File && p.extension(entity.path) == '.pdf')
          p.basenameWithoutExtension(entity.path),
    };
  }
}
