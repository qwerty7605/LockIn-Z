/// The words in a notebook, for the AI to work on.
class NotebookText {
  const NotebookText(
    this.text, {
    this.cutShort = false,
    this.handwritingUnread = false,
  });

  /// Each page's words under its number, like "Page 1".
  final String text;

  /// Whether the end was left out, as there was more than the AI reads at
  /// once.
  final bool cutShort;

  /// Whether some handwriting was left out, as its language isn't on the
  /// phone yet.
  final bool handwritingUnread;

  bool get isEmpty => text.trim().isEmpty;
}
