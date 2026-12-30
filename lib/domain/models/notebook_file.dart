import 'notebook.dart';

/// Notebook files: `.lockinz` files holding whole notebooks, with their
/// ink, PDFs and recordings, to move them to another phone or person.
abstract final class NotebookFile {
  static const extension = 'lockinz';

  /// What notebook files are shared as. They're ZIP archives.
  static const mimeType = 'application/zip';

  /// What notebook files may arrive as. Systems call files they don't know
  /// `application/octet-stream`.
  static const mimeTypes = [
    mimeType,
    'application/x-zip-compressed',
    'application/octet-stream',
  ];
}

/// A notebook in a notebook file, read before importing it.
class NotebookFileEntry {
  const NotebookFileEntry({
    required this.id,
    required this.title,
    required this.updatedAt,
    this.isDeleted = false,
    this.existing,
    this.isDeletedHere = false,
  });

  final String id;
  final String title;
  final DateTime updatedAt;

  /// Whether it was in Recently deleted when the file was made.
  final bool isDeleted;

  /// The same notebook here, if it's here already.
  final Notebook? existing;

  /// Whether that one is in Recently deleted. It makes room for this one
  /// without asking, unless it's newer: then it stays there.
  final bool isDeletedHere;
}

/// What a notebook file holds, read before importing it.
class NotebookFileSummary {
  const NotebookFileSummary(
    this.notebooks, {
    this.hasSettings = false,
    this.hasStickers = false,
    this.filesElsewhere = 0,
  });

  final List<NotebookFileEntry> notebooks;

  /// Whether the file is a backup, with settings to restore too.
  final bool hasSettings;

  /// Whether the file is a backup with stickers, which importing adds to
  /// the collection here.
  final bool hasStickers;

  /// How many of its PDFs, images and recordings are neither in the file nor
  /// here. Backups the app makes by itself leave them out: their copies are
  /// in the `LockIn Z` folder the backup is in.
  final int filesElsewhere;

  /// The notebooks in the file that are here already, but for those in
  /// Recently deleted.
  List<NotebookFileEntry> get existing => [
    for (final notebook in notebooks)
      if (notebook.existing != null && !notebook.isDeletedHere) notebook,
  ];
}

/// What to do with notebooks from a file that are here already.
enum ExistingNotebooks {
  /// Replace them with the file's copies.
  replace,

  /// Keep them, and import the file's copies as new notebooks.
  keepBoth,
}

/// Why a notebook file can't be imported.
enum NotebookFileProblem {
  /// It isn't a notebook file, or it's damaged.
  unreadable,

  /// It needs a newer version of the app.
  tooNew,
}

/// Thrown when a notebook file can't be imported.
class NotebookFileException implements Exception {
  const NotebookFileException(this.problem, [this.cause]);

  final NotebookFileProblem problem;
  final Object? cause;

  @override
  String toString() => 'NotebookFileException(${problem.name}): $cause';
}
