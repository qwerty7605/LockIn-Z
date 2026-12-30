import 'dart:io';
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:archive/archive_io.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Writes and reads notebook files, which are ZIP archives. What they hold
/// is up to NotebookFileRepository.
///
/// A small ZIP archive can unpack to fill the whole phone. How big each
/// entry is, the archive says itself, and the decoder stops an entry that
/// turns out bigger; so what an archive says is checked before anything is
/// unpacked, against what the app's own files can be.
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

  /// How many bytes were copied out since [newImportDirectory].
  var _copiedOut = 0;

  /// The path of an empty folder to copy files out of a notebook file to,
  /// before they're kept. Deletes what an earlier import left there.
  Future<String> newImportDirectory() async {
    await deleteImportDirectory();
    _copiedOut = 0;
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
  /// Each file is named by its key. Entries that are the same in a ZIP
  /// archive written before are copied from [unchanged], still compressed;
  /// throws [FormatException] if one isn't there whole. Runs on another
  /// isolate, so big files don't stall the app. If writing fails, nothing is
  /// left at [path].
  Future<void> write(
    String path, {
    required Map<String, Uint8List> entries,
    Map<String, String> compressedFiles = const {},
    Map<String, String> files = const {},
    UnchangedEntries? unchanged,
  }) => _writeOnIsolate(path, entries, compressedFiles, files, unchanged);

  /// Reads the entries of the ZIP archive at [path] whose names are in
  /// [names], leaving out those it doesn't hold. Throws [FormatException]
  /// if [path] isn't a ZIP archive, or an entry is bigger than [maxSize]
  /// bytes or far bigger than it is in the archive.
  Future<Map<String, Uint8List>> read(
    String path,
    Set<String> names, {
    required int maxSize,
  }) => _readOnIsolate(path, names, maxSize);

  /// Reads all that's in the ZIP archive at [path] once, keeping nothing.
  /// Throws [FormatException] if any of it is damaged.
  Future<void> check(String path) => _checkOnIsolate(path);

  /// Copies entries of the ZIP archive at [path] out to files: each key of
  /// [files] is a path to write, and its value the entry to copy there.
  /// Entries the archive doesn't hold are skipped. Returns the paths
  /// written. Throws [FormatException] if [path] isn't a ZIP archive, or
  /// what's copied out since [newImportDirectory] would be far bigger than
  /// it.
  Future<Set<String>> extract(String path, Map<String, String> files) async {
    final (:written, :size) = await _extractOnIsolate(path, files, _copiedOut);
    _copiedOut = size;
    return written;
  }

  // Static, so each isolate is sent only the arguments.
  static Future<void> _writeOnIsolate(
    String path,
    Map<String, Uint8List> entries,
    Map<String, String> compressedFiles,
    Map<String, String> files,
    UnchangedEntries? unchanged,
  ) => Isolate.run(
    () => _write(path, entries, compressedFiles, files, unchanged),
  );

  static Future<Map<String, Uint8List>> _readOnIsolate(
    String path,
    Set<String> names,
    int maxSize,
  ) => Isolate.run(() => _read(path, names, maxSize));

  static Future<void> _checkOnIsolate(String path) => Isolate.run(
    () => _withZip(path, (zip) => zip.files.forEach(_checkWhole)),
  );

  static Future<({Set<String> written, int size})> _extractOnIsolate(
    String path,
    Map<String, String> files,
    int copiedOut,
  ) => Isolate.run(() => _extract(path, files, copiedOut));
}

/// Entries to copy from the ZIP archive at [path], by name.
typedef UnchangedEntries = ({String path, Set<String> names});

/// How many times bigger than in the archive an entry may be, past
/// [_alwaysFine] bytes. Notebooks unpack to a few times their size.
const _mostTimes = 100;

/// How many times bigger than the archive all that's copied out of it may
/// be, past [_alwaysFine] bytes. PDFs, pictures and recordings are stored
/// as they are, so they take up about as much as the archive itself.
const _mostTimesCopied = 10;

/// The bytes any archive may unpack to: little enough for any phone.
const _alwaysFine = 32 << 20;

void _write(
  String path,
  Map<String, Uint8List> entries,
  Map<String, String> compressedFiles,
  Map<String, String> files,
  UnchangedEntries? unchanged,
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
    if (unchanged case (path: final from, :final names)?) {
      _withZip(from, (zip) => _copyEntries(zip, names, encoder));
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

/// Adds the entries of [zip] called [names] to [encoder] as they are, once
/// what's in them is sure to be whole.
void _copyEntries(Archive zip, Set<String> names, ZipFileEncoder encoder) {
  for (final name in names) {
    final file = zip.findFile(name);
    if (file == null || !file.isFile) {
      throw FormatException('$name is missing');
    }
    _checkWhole(file);
    encoder.addArchiveFile(file);
  }
}

/// Throws [FormatException] if [file] isn't what was put in its archive.
void _checkWhole(ArchiveFile file) {
  _checkSize(file);
  // Unpacked a little at a time, and kept nowhere.
  if (file.crc32 == null || ZipEncoder().getFileCrc32(file) != file.crc32) {
    throw FormatException('${file.name} is damaged');
  }
}

Map<String, Uint8List> _read(String path, Set<String> names, int maxSize) =>
    _withZip(path, (zip) {
      final entries = <String, Uint8List>{};
      for (final file in zip.files) {
        if (!file.isFile || !names.contains(file.name)) continue;
        _checkSize(file, maxSize);
        entries[file.name] = file.content;
      }
      return entries;
    });

/// Throws [FormatException] if [file] unpacks to more than [maxSize] bytes,
/// or to far more than it is in its archive.
void _checkSize(ArchiveFile file, [int? maxSize]) {
  final packed = file.rawContent?.length ?? 0;
  final most = math.max(_alwaysFine, packed * _mostTimes);
  // Below 0 is what the decoder makes of sizes past what it can count.
  if (file.size < 0 || file.size > math.min(maxSize ?? most, most)) {
    throw FormatException('${file.name} is too big: ${file.size} bytes');
  }
}

({Set<String> written, int size}) _extract(
  String path,
  Map<String, String> files,
  int copiedOut,
) => _withZip(path, (zip) {
  final most = math.max(
    _alwaysFine,
    File(path).lengthSync() * _mostTimesCopied,
  );
  final written = <String>{};
  for (final MapEntry(key: target, value: name) in files.entries) {
    final file = zip.findFile(name);
    if (file == null || !file.isFile) continue;
    copiedOut += file.size;
    if (file.size < 0 || copiedOut > most) {
      throw FormatException('$name is too big: ${file.size} bytes');
    }
    final output = OutputFileStream(target);
    try {
      file.writeContent(output);
    } finally {
      output.closeSync();
    }
    written.add(target);
  }
  return (written: written, size: copiedOut);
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
