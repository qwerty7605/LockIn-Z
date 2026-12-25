import 'dart:async';
import 'dart:typed_data';

import 'package:lockin_z/data/services/notebook_archive.dart';
import 'package:lockin_z/data/services/opened_files.dart';
import 'package:lockin_z/domain/models/notebook_file.dart';

/// Writes no files: keeps what each notebook file would hold, by path, and
/// reads files back from that.
class FakeNotebookArchive implements NotebookArchive {
  /// What writing throws, if anything.
  Object? writeError;

  final written =
      <String, ({Map<String, Uint8List> entries, Map<String, String> files})>{};

  /// What was copied out of files: each path written, with its entry.
  final extracted = <String, String>{};

  /// What [stage] wrote, by path, until [deleteStaged].
  final staged = <String, Uint8List>{};

  @override
  Future<String> newExportPath(String fileName) async => '/exports/$fileName';

  @override
  Future<String> stage(String name, Uint8List bytes) async {
    staged['/staged/$name'] = bytes;
    return '/staged/$name';
  }

  @override
  Future<void> deleteStaged() async => staged.clear();

  @override
  Future<void> write(
    String path, {
    required Map<String, Uint8List> entries,
    Map<String, String> compressedFiles = const {},
    Map<String, String> files = const {},
    UnchangedEntries? unchanged,
  }) async {
    if (writeError case final error?) throw error;
    written[path] = (
      entries: {
        ...entries,
        if (unchanged case (path: final from, :final names)?)
          for (final name in names) name: written[from]!.entries[name]!,
        for (final MapEntry(key: name, value: source)
            in compressedFiles.entries)
          name: staged[source]!,
      },
      files: files,
    );
  }

  @override
  Future<void> check(String path) async {
    if (!written.containsKey(path)) {
      throw const FormatException('Not a ZIP archive');
    }
  }

  @override
  Future<String> newImportDirectory() async => '/import';

  @override
  Future<void> deleteImportDirectory() async {}

  @override
  Future<Map<String, Uint8List>> read(
    String path,
    Set<String> names, {
    required int maxSize,
  }) async {
    final file = written[path];
    if (file == null) throw const FormatException('Not a ZIP archive');
    return {
      for (final MapEntry(key: name, value: bytes) in file.entries.entries)
        if (names.contains(name)) name: bytes,
    };
  }

  @override
  Future<Set<String>> extract(String path, Map<String, String> files) async {
    final file = written[path];
    if (file == null) throw const FormatException('Not a ZIP archive');
    final copied = <String>{};
    for (final MapEntry(key: target, value: name) in files.entries) {
      if (file.files.containsKey(name)) {
        extracted[target] = name;
        copied.add(target);
      }
    }
    return copied;
  }
}

/// Files "opened" from other apps, which tests add to [waiting].
class FakeOpenedFiles implements OpenedFiles {
  final waiting = <OpenedFile>[];
  final _opened = StreamController<void>.broadcast();

  /// Another app opens [file].
  void open(OpenedFile file) {
    waiting.add(file);
    _opened.add(null);
  }

  @override
  Stream<void> get opened => _opened.stream;

  @override
  Future<OpenedFile?> take() async =>
      waiting.isEmpty ? null : waiting.removeAt(0);
}
