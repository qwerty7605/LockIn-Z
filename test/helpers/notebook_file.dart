import 'dart:typed_data';

import 'package:lockin_z/data/services/notebook_archive.dart';

/// Writes no files: keeps what each notebook file would hold, by path.
class FakeNotebookArchive implements NotebookArchive {
  /// What writing throws, if anything.
  Object? writeError;

  final written =
      <String, ({Map<String, Uint8List> entries, Map<String, String> files})>{};

  @override
  Future<String> newExportPath(String fileName) async => '/exports/$fileName';

  @override
  Future<void> write(
    String path, {
    required Map<String, Uint8List> entries,
    Map<String, String> files = const {},
  }) async {
    if (writeError case final error?) throw error;
    written[path] = (entries: entries, files: files);
  }
}
