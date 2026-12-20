/// A page whose words have what was searched for.
class NoteMatch {
  const NoteMatch({
    required this.notebookId,
    required this.notebookTitle,
    required this.pageIndex,
    required this.before,
    required this.match,
    required this.after,
  });

  final String notebookId;
  final String notebookTitle;

  /// Where the page is in its notebook, from 0.
  final int pageIndex;

  /// The words around the first match, split so it can be highlighted.
  final String before;
  final String match;
  final String after;
}
