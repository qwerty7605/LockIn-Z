/// A page with words in a notebook's text: its number, as in "Page 1", and
/// how many letters of its words the text has.
typedef NotesPage = ({int number, int length});

/// The words in a notebook, for the AI to work on.
class NotebookText {
  const NotebookText(
    this.text, {
    this.pages = const [],
    this.cutShort = false,
    this.handwritingUnread = false,
    this.hasPictures = false,
  });

  /// Each page's words under its number, like "Page 1".
  final String text;

  /// The pages in [text], in order.
  final List<NotesPage> pages;

  /// Whether the end was left out, as there was more than the AI reads at
  /// once.
  final bool cutShort;

  /// Whether some handwriting was left out, as its language isn't on the
  /// phone yet.
  final bool handwritingUnread;

  /// Whether there are pictures in the notebook. Not all have words that can
  /// be read.
  final bool hasPictures;

  bool get isEmpty => text.trim().isEmpty;
}
