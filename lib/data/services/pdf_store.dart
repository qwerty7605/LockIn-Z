import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'file_names.dart';
import 'move_file.dart';
import 'pdf_readings.dart';

/// The app's own copies of imported PDFs, each named by its ID, in storage
/// only the app can change. The user's originals can then be moved or
/// deleted, and are never modified.
class PdfStore {
  /// Keeps the files in [directory], or by default in the app's support
  /// folder.
  PdfStore({
    Future<Directory> Function()? directory,
    Future<Directory> Function()? exportDirectory,
  }) : _findDirectory = directory ?? _appDirectory,
       _findExportDirectory = exportDirectory ?? _temporaryDirectory;

  static Future<Directory> _appDirectory() async =>
      Directory(p.join((await getApplicationSupportDirectory()).path, 'pdfs'));

  static Future<Directory> _temporaryDirectory() async =>
      Directory(p.join((await getTemporaryDirectory()).path, 'exports'));

  final Future<Directory> Function() _findDirectory;
  final Future<Directory> Function() _findExportDirectory;

  // Found on first use, so creating the store touches no files.
  late final Future<Directory> _directory = _findDirectory();
  late final Future<Directory> _exportDirectory = _findExportDirectory();

  /// Which of the PDFs are being read, and which are left out.
  late final readings = PdfReadings(() => _directory);

  Future<String> pathOf(String fileId) async =>
      p.join((await _directory).path, '${safeFileId(fileId)}.pdf');

  /// Copies the file at [sourcePath] in as [fileId], and returns the copy's
  /// path.
  Future<String> copyIn(String fileId, String sourcePath) async {
    final directory = await _directory;
    await directory.create(recursive: true);
    final copy = await File(sourcePath).copy(await pathOf(fileId));
    return copy.path;
  }

  /// Keeps the file at [sourcePath] as [fileId], moving it here.
  Future<void> moveIn(String fileId, String sourcePath) async =>
      moveFileIn(sourcePath, await pathOf(fileId));

  /// Those of the PDFs [fileIds] that are the same as the file at [path], to
  /// the last byte.
  Future<List<String>> sameAs(String path, Iterable<String> fileIds) async {
    final length = await File(path).length();
    final alike = <String, String>{};
    for (final fileId in fileIds) {
      final kept = File(await pathOf(fileId));
      if (await kept.exists() && await kept.length() == length) {
        alike[fileId] = kept.path;
      }
    }
    if (alike.isEmpty) return const [];
    // Big ones take a moment to go through.
    return Isolate.run(
      () => [
        for (final MapEntry(key: fileId, value: kept) in alike.entries)
          if (_areSame(path, kept)) fileId,
      ],
    );
  }

  /// Whether the files at [a] and [b], which are as long, hold the same.
  static bool _areSame(String a, String b) {
    final one = File(a).openSync();
    try {
      final other = File(b).openSync();
      try {
        final (here, there) = (Uint8List(_compared), Uint8List(_compared));
        while (true) {
          final count = one.readIntoSync(here);
          if (count != other.readIntoSync(there)) return false;
          for (var i = 0; i < count; i++) {
            if (here[i] != there[i]) return false;
          }
          if (count == 0) return true;
        }
      } finally {
        other.closeSync();
      }
    } finally {
      one.closeSync();
    }
  }

  /// How many bytes are compared at a time.
  static const _compared = 1 << 20;

  Future<void> delete(String fileId) async {
    final file = File(await pathOf(fileId));
    if (await file.exists()) await file.delete();
    await readings.allow(fileId);
  }

  /// Where to write an exported PDF called [fileName]. Earlier exports are
  /// deleted: they have been shared already, and the system may clear
  /// this folder anyway.
  Future<String> newExportPath(String fileName) async {
    final directory = await _exportDirectory;
    if (await directory.exists()) await directory.delete(recursive: true);
    await directory.create(recursive: true);
    return p.join(directory.path, fileName);
  }

  /// Writes [bytes] to a file called [fileName] beside the latest export,
  /// and returns its path.
  Future<String> addExport(String fileName, Uint8List bytes) async {
    final directory = await _exportDirectory;
    await directory.create(recursive: true);
    final file = File(p.join(directory.path, fileName));
    await file.writeAsBytes(bytes);
    return file.path;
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
