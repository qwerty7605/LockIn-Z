import 'dart:convert';

import 'app_database.dart';

/// The IDs of the PDFs, images and recordings that saved versions of
/// notebooks show, and of the images undo can bring back, so their files
/// are kept while those are, even after the notebooks stop showing them.
Future<Set<String>> filesKeptForHistory(AppDatabase db) async {
  final versions = db.selectOnly(db.notebookVersions)
    ..addColumns([db.notebookVersions.files]);
  final undo = db.selectOnly(db.undoHistories)
    ..addColumns([db.undoHistories.files]);
  return {
    for (final row in await versions.get())
      ...fileIdsIn(row.read(db.notebookVersions.files)!),
    for (final row in await undo.get())
      ...fileIdsIn(row.read(db.undoHistories.files)!),
  };
}

/// The IDs in the JSON list [json] of files a version or undo needs.
Iterable<String> fileIdsIn(String json) => switch (jsonDecode(json)) {
  final List<Object?> ids => ids.whereType<String>(),
  _ => const [],
};
