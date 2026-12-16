/// A notebook as the rest of the app sees it, independent of the database.
class Notebook {
  const Notebook({
    required this.id,
    required this.title,
    required this.createdAt,
    required this.updatedAt,
  });

  /// The name used when the user leaves it empty.
  static const defaultTitle = 'Untitled notebook';

  final String id;
  final String title;
  final DateTime createdAt;

  /// When the notebook last changed. Used to sort the list and, later, to
  /// decide which copy wins when notebooks are imported or synced.
  final DateTime updatedAt;
}
