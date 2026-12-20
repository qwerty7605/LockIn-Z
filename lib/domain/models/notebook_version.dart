/// A copy of a notebook as it was at [savedAt], to look back at and bring
/// back.
class NotebookVersion {
  const NotebookVersion({
    required this.id,
    required this.notebookId,
    required this.title,
    required this.pageCount,
    required this.savedAt,
    required this.editedAt,
  });

  final String id;
  final String notebookId;

  /// The notebook's name then.
  final String title;
  final int pageCount;

  /// When the copy was made.
  final DateTime savedAt;

  /// When the notebook had last been changed before that.
  final DateTime editedAt;
}
