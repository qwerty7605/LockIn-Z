/// What the app keeps on the device, in the order it's always listed.
enum StorageKind { recordings, pdfs, pictures, writing, versions, other }

/// The room the app takes on the device, in bytes.
class StorageUse {
  const StorageUse({
    required this.notebooks,
    this.other = 0,
    this.shared = 0,
    this.copies = 0,
  });

  /// Every notebook, those in Recently deleted too, the biggest first.
  final List<NotebookStorage> notebooks;

  /// What's in no notebook, such as stickers, covers, the planner and the
  /// app's settings, with [shared].
  final int other;

  /// Files made to share or save, kept until the next one is made.
  final int shared;

  /// The backups, and the copies of PDFs, pictures and recordings, in the
  /// device's Documents folder. They aren't in [total]: they stay when the
  /// app is deleted.
  final int copies;

  int get total => StorageKind.values.fold(0, (sum, kind) => sum + of(kind));

  int of(StorageKind kind) => kind == StorageKind.other
      ? other
      : notebooks.fold(0, (sum, notebook) => sum + notebook.of(kind));

  /// The room Recently deleted takes.
  int get deleted => notebooks.fold(
    0,
    (sum, notebook) => sum + (notebook.isDeleted ? notebook.total : 0),
  );
}

/// The room a notebook takes, in bytes.
class NotebookStorage {
  const NotebookStorage({
    required this.id,
    required this.title,
    required this.sizes,
    this.isDeleted = false,
  });

  final String id;
  final String title;

  /// By kind, without those it has nothing of.
  final Map<StorageKind, int> sizes;

  /// Whether it's in Recently deleted.
  final bool isDeleted;

  int get total => sizes.values.fold(0, (sum, size) => sum + size);

  int of(StorageKind kind) => sizes[kind] ?? 0;
}
