/// A page with words in a notebook's text: its number, as in "Page 1", and
/// how many letters of its words the text has.
typedef NotesPage = ({int number, int length});

/// Pages of a notebook from [first] to [last], by their numbers and with both
/// of them.
typedef PageRange = ({int first, int last});

extension PagesOfRange on PageRange {
  bool has(int number) => number >= first && number <= last;
}

/// About how much there is to read on a notebook's pages, to tell before the
/// AI gets it.
class NotesSize {
  const NotesSize(this.pages, {required this.atOnce});

  /// About how many letters each page has, and how many bytes they take.
  final List<({int letters, int bytes})> pages;

  /// The most letters the AI gets at once.
  final int atOnce;

  /// About how many tokens the AI gets of the pages in [range].
  int tokens(PageRange range) {
    var letters = 0;
    var bytes = 0;
    for (final (_, page) in _pagesOf(range)) {
      letters += page.letters;
      bytes += page.bytes;
    }
    if (letters > atOnce) bytes = bytes * atOnce ~/ letters;
    // In most languages a token is some four bytes: four letters of English,
    // two of Russian or Arabic, and between one and two of Chinese or Hindi.
    return bytes ~/ 4;
  }

  /// About which page the AI would stop at, as it gets no more than [atOnce];
  /// null if it gets all of [range].
  int? stopsAt(PageRange range) {
    var letters = 0;
    for (final (number, page) in _pagesOf(range)) {
      letters += page.letters;
      if (letters > atOnce) return number;
    }
    return null;
  }

  Iterable<(int, ({int letters, int bytes}))> _pagesOf(PageRange range) sync* {
    for (final (index, page) in pages.indexed) {
      if (range.has(index + 1)) yield (index + 1, page);
    }
  }
}

/// The scanned page being read, counted among those to read, and how many
/// those are.
typedef ScanProgress = ({int page, int pages});

/// Gets each scanned page before it's read, which can take minutes for all
/// of them, and null once they are. Reading stops with a
/// [ReadingStoppedException] if it returns false.
typedef OnScan = bool Function(ScanProgress? progress);

/// Thrown when reading scanned pages was stopped. Those read stay read.
class ReadingStoppedException implements Exception {
  const ReadingStoppedException();

  @override
  String toString() => 'ReadingStoppedException';
}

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

  /// Whether there are pictures or PDF pages in the notebook. Not all have
  /// words that can be read.
  final bool hasPictures;

  bool get isEmpty => text.trim().isEmpty;
}
