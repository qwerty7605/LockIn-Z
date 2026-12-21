/// The words in a notebook, for the AI to work on.
/// A page with words in a notebook's text: its number, as in "Page 1", and
/// how many letters of its words the text has.
typedef NotesPage = ({int number, int length});

class NotebookText {
  const NotebookText(
    this.text, {
    this.pages = const [],
    this.cutShort = false,
    this.handwritingUnread = false,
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

  bool get isEmpty => text.trim().isEmpty;
}
