import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:archive/archive_io.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Writes notebook files, which are ZIP archives. What they hold is up to
/// NotebookFileRepository.
class NotebookArchive {
  /// Writes files to share in [exportDirectory], or by default in a folder
  /// the system may clear.
  NotebookArchive({Future<Directory> Function()? exportDirectory})
    : _findExportDirectory = exportDirectory ?? _temporaryDirectory;

  static Future<Directory> _temporaryDirectory() async =>
      Directory(p.join((await getTemporaryDirectory()).path, 'notebook-files'));

  final Future<Directory> Function() _findExportDirectory;

  // Found on first use, so creating the archive touches no files.
  late final Future<Directory> _exportDirectory = _findExportDirectory();

  /// Where to write a notebook file called [fileName] to share. Earlier
  /// ones are deleted: they have been shared already, and the system may
  /// clear this folder anyway.
  Future<String> newExportPath(String fileName) async {
    final directory = await _exportDirectory;
    if (await directory.exists()) await directory.delete(recursive: true);
    await directory.create(recursive: true);
    return p.join(directory.path, fileName);
  }

  /// Writes a ZIP archive at [path] holding [entries], compressed, then
  /// the files at the paths in [files], each named by its key and stored as
  /// it is: PDFs and audio are compressed already. Runs on another isolate,
  /// so big files don't stall the app. If writing fails, nothing is left at
  /// [path].
  Future<void> write(
    String path, {
    required Map<String, Uint8List> entries,
    Map<String, String> files = const {},
  }) => _writeOnIsolate(path, entries, files);

  // Static, so the isolate is sent only the arguments.
  static Future<void> _writeOnIsolate(
    String path,
    Map<String, Uint8List> entries,
    Map<String, String> files,
  ) => Isolate.run(() => _write(path, entries, files));
}

void _write(
  String path,
  Map<String, Uint8List> entries,
  Map<String, String> files,
) {
  final encoder = ZipFileEncoder()..create(path);
  var closing = false;
  try {
    for (final MapEntry(key: name, value: bytes) in entries.entries) {
      encoder.addArchiveFile(ArchiveFile.bytes(name, bytes));
    }
    for (final MapEntry(key: name, value: source) in files.entries) {
      encoder.addFileSync(File(source), name, ZipFileEncoder.store);
    }
    closing = true;
    encoder.closeSync();
  } catch (_) {
    if (!closing) {
      try {
        encoder.closeSync();
      } catch (_) {
        // Deleted below either way.
      }
    }
    final file = File(path);
    if (file.existsSync()) file.deleteSync();
    rethrow;
  }
}
