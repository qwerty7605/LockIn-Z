import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:archive/archive_io.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Writes and reads notebook files, which are ZIP archives. What they hold
/// is up to NotebookFileRepository.
class NotebookArchive {
  /// Writes files to share in [exportDirectory], what goes in them to
  /// [stagingDirectory] first, and copies files out of notebook files to
  /// [importDirectory] before they're kept. All are by default in folders
  /// the system may clear.
  NotebookArchive({
    Future<Directory> Function()? exportDirectory,
    Future<Directory> Function()? stagingDirectory,
    Future<Directory> Function()? importDirectory,
  }) : _findExportDirectory = exportDirectory ?? _temporary('notebook-files'),
       _findStagingDirectory =
           stagingDirectory ?? _temporary('notebook-staging'),
       _findImportDirectory = importDirectory ?? _temporary('notebook-import');

  static Future<Directory> Function() _temporary(String name) =>
      () async => Directory(p.join((await getTemporaryDirectory()).path, name));

  final Future<Directory> Function() _findExportDirectory;
  final Future<Directory> Function() _findStagingDirectory;
  final Future<Directory> Function() _findImportDirectory;

  // Found on first use, so creating the archive touches no files.
  late final Future<Directory> _exportDirectory = _findExportDirectory();
  late final Future<Directory> _stagingDirectory = _findStagingDirectory();
  late final Future<Directory> _importDirectory = _findImportDirectory();

  /// Where to write a notebook file called [fileName] to share. Earlier
  /// ones are deleted: they have been shared already, and the system may
  /// clear this folder anyway.
  Future<String> newExportPath(String fileName) async {
    final directory = await _exportDirectory;
    if (await directory.exists()) await directory.delete(recursive: true);
    await directory.create(recursive: true);
    return p.join(directory.path, fileName);
  }

  /// Writes [bytes] to a file called [name], to add to a notebook file
  /// later without keeping them in memory, and returns its path. Deleted by
  /// [deleteStaged].
  Future<String> stage(String name, Uint8List bytes) async {
    final directory = await _stagingDirectory;
    await directory.create(recursive: true);
    final file = await File(p.join(directory.path, name)).writeAsBytes(bytes);
    return file.path;
  }

  /// Deletes the files [stage] wrote.
  Future<void> deleteStaged() async {
    final directory = await _stagingDirectory;
    if (await directory.exists()) await directory.delete(recursive: true);
  }

  /// The path of an empty folder to copy files out of a notebook file to,
  /// before they're kept. Deletes what an earlier import left there.
  Future<String> newImportDirectory() async {
    await deleteImportDirectory();
    return (await (await _importDirectory).create(recursive: true)).path;
  }

  /// Deletes the folder [newImportDirectory] made, and what's left in it.
  Future<void> deleteImportDirectory() async {
    final directory = await _importDirectory;
    if (await directory.exists()) await directory.delete(recursive: true);
  }

  /// Writes a ZIP archive at [path] holding [entries] and the files at the
  /// paths in [compressedFiles], compressed, then the files at the paths in
  /// [files], stored as they are: PDFs and audio are compressed already.
  /// Each file is named by its key. Runs on another isolate, so big files
  /// don't stall the app. If writing fails, nothing is left at [path].
  Future<void> write(
    String path, {
    required Map<String, Uint8List> entries,
    Map<String, String> compressedFiles = const {},
    Map<String, String> files = const {},
  }) => _writeOnIsolate(path, entries, compressedFiles, files);

  /// Reads the entries of the ZIP archive at [path] whose names are in
  /// [names], leaving out those it doesn't hold. Throws [FormatException]
  /// if [path] isn't a ZIP archive, or an entry is bigger than [maxSize]
  /// bytes.
  Future<Map<String, Uint8List>> read(
    String path,
    Set<String> names, {
    required int maxSize,
  }) => _readOnIsolate(path, names, maxSize);

  /// Copies entries of the ZIP archive at [path] out to files: each key of
  /// [files] is a path to write, and its value the entry to copy there.
  /// Entries the archive doesn't hold are skipped. Returns the paths
  /// written. Throws [FormatException] if [path] isn't a ZIP archive.
  Future<Set<String>> extract(String path, Map<String, String> files) =>
      _extractOnIsolate(path, files);

  // Static, so each isolate is sent only the arguments.
  static Future<void> _writeOnIsolate(
    String path,
    Map<String, Uint8List> entries,
    Map<String, String> compressedFiles,
    Map<String, String> files,
  ) => Isolate.run(() => _write(path, entries, compressedFiles, files));

  static Future<Map<String, Uint8List>> _readOnIsolate(
    String path,
    Set<String> names,
    int maxSize,
  ) => Isolate.run(() => _read(path, names, maxSize));

  static Future<Set<String>> _extractOnIsolate(
    String path,
    Map<String, String> files,
  ) => Isolate.run(() => _extract(path, files));
}

void _write(
  String path,
  Map<String, Uint8List> entries,
  Map<String, String> compressedFiles,
  Map<String, String> files,
) {
  final encoder = ZipFileEncoder()..create(path);
  var closing = false;
  try {
    for (final MapEntry(key: name, value: bytes) in entries.entries) {
      encoder.addArchiveFile(ArchiveFile.bytes(name, bytes));
    }
    for (final MapEntry(key: name, value: source) in compressedFiles.entries) {
      encoder.addFileSync(File(source), name);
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

Map<String, Uint8List> _read(String path, Set<String> names, int maxSize) =>
    _withZip(path, (zip) {
      final entries = <String, Uint8List>{};
      for (final file in zip.files) {
        if (!file.isFile || !names.contains(file.name)) continue;
        if (file.size > maxSize) {
          throw FormatException('${file.name} is too big: ${file.size} bytes');
        }
        entries[file.name] = file.content;
      }
      return entries;
    });

Set<String> _extract(String path, Map<String, String> files) =>
    _withZip(path, (zip) {
      final written = <String>{};
      for (final MapEntry(key: target, value: name) in files.entries) {
        final file = zip.findFile(name);
        if (file == null || !file.isFile) continue;
        final output = OutputFileStream(target);
        try {
          file.writeContent(output);
        } finally {
          output.closeSync();
        }
        written.add(target);
      }
      return written;
    });

/// Runs [read] on the ZIP archive at [path], then closes the file. Throws
/// [FormatException] if it isn't one, which the decoder would read as
/// empty.
T _withZip<T>(String path, T Function(Archive zip) read) {
  final file = File(path).openSync();
  try {
    final start = file.readSync(2);
    // Every ZIP archive starts with "PK".
    if (start.length < 2 || start[0] != 0x50 || start[1] != 0x4B) {
      throw const FormatException('Not a ZIP archive');
    }
  } finally {
    file.closeSync();
  }
  final input = InputFileStream(path);
  try {
    return read(ZipDecoder().decodeStream(input));
  } finally {
    input.closeSync();
  }
}
