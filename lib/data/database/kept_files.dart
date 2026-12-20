import 'dart:convert';

import 'app_database.dart';

/// The IDs of the PDFs, images and recordings that saved versions of
/// notebooks show, so their files are kept while the versions are, even
/// after the notebooks stop showing them.
Future<Set<String>> filesKeptForHistory(AppDatabase db) async {
  final query = db.selectOnly(db.notebookVersions)
    ..addColumns([db.notebookVersions.files]);
  return {
    for (final row in await query.get())
      ...switch (jsonDecode(row.read(db.notebookVersions.files)!)) {
        final List<Object?> ids => ids.whereType<String>(),
        _ => const <String>[],
      },
  };
}
