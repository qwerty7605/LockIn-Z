import 'page_text.dart';
import 'text_look.dart';

/// What a notebook's contents page lists: a bookmark, or a title or heading
/// typed on the page at [index]. [level] is how far in it stands, from 0.
typedef ContentsEntry = ({int index, String name, int level});

/// The longest a line of it can be, in letters.
const _mostLetters = 200;

/// The most lines of a contents page, for a book with a heading everywhere.
const mostContentsEntries = 500;

/// What the pages of a notebook have to list, in order. Each has its
/// bookmark's name, null if it has none, and its texts. An unnamed bookmark
/// is listed only where the page has no heading to go by.
List<ContentsEntry> contentsOf(
  Iterable<({int index, String? bookmark, List<PageText> texts})> pages, {
  required String Function(int index, String name) bookmarkName,
}) {
  final entries = <ContentsEntry>[];
  for (final (:index, :bookmark, :texts) in pages) {
    final headings = <ContentsEntry>[];
    final inOrder = [...texts]
      ..sort((a, b) => a.y != b.y ? a.y.compareTo(b.y) : a.x.compareTo(b.x));
    for (final text in inOrder) {
      final look = text.look;
      if (look == null || look.isNote) continue;
      for (final (i, said) in text.content.split('\n').indexed) {
        final size = look.line(i).size;
        final name = _oneLine(said);
        if (size == LineSize.normal || name.isEmpty) continue;
        headings.add((index: index, name: name, level: size.index - 1));
      }
    }
    if (bookmark != null) {
      final name = _oneLine(bookmark);
      final isThere = headings.any(
        (heading) => heading.name.toLowerCase() == name.toLowerCase(),
      );
      if (name.isEmpty ? headings.isEmpty : !isThere) {
        entries.add((index: index, name: bookmarkName(index, name), level: 0));
      }
    }
    entries.addAll(headings);
    if (entries.length >= mostContentsEntries) break;
  }
  return entries.take(mostContentsEntries).toList();
}

String _oneLine(String text) {
  final line = text.replaceAll(RegExp(r'\s+'), ' ').trim();
  return line.length > _mostLetters ? line.substring(0, _mostLetters) : line;
}

/// What a contents page says at its top, by which it's known again.
const contentsTitle = 'Contents';

/// Whether [texts] are those of a contents page of notebook [notebookId].
bool isContentsPage(List<PageText> texts, String notebookId) =>
    texts.any(_isTitle) && texts.any((text) => _isEntry(text, notebookId));

bool _isTitle(PageText text) =>
    text.content == contentsTitle && text.look?.line(0).size == LineSize.title;

bool _isEntry(PageText text, String notebookId) =>
    text.link?.notebookId == notebookId && text.link?.pageId != null;

/// What goes from a contents page when it's made anew: not what the user
/// added to it.
List<PageText> madeForContents(List<PageText> texts, String notebookId) => [
  for (final text in texts)
    if (_isTitle(text) || _isEntry(text, notebookId)) text,
];
