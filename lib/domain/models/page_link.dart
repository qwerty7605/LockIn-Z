import 'outside_values.dart';

/// Where a link on a page leads: a notebook, or one page of one. A page is
/// found wherever it is, also once it has moved.
class PageLink {
  const PageLink({required this.notebookId, this.pageId});

  final String notebookId;

  /// Null for the notebook itself.
  final String? pageId;

  /// Reads what [toString] wrote. Null if it's anything else, as files from
  /// elsewhere can say anything here.
  static PageLink? parse(String? text) {
    if (text == null) return null;
    final ids = text.split('/');
    if (ids.length > 2 || !ids.every(isId)) return null;
    return PageLink(notebookId: ids.first, pageId: ids.elementAtOrNull(1));
  }

  /// This link in a copy of the notebook [from], which is the notebook [to]
  /// and has the pages [pageIds] gives by the ones they were. Links to other
  /// notebooks stay as they are.
  PageLink inCopy({
    required String from,
    required String to,
    required Map<String, String> pageIds,
  }) => switch (pageId) {
    null => notebookId == from ? PageLink(notebookId: to) : this,
    final page => switch (pageIds[page]) {
      null => this,
      final copy => PageLink(notebookId: to, pageId: copy),
    },
  };

  @override
  String toString() => [notebookId, ?pageId].join('/');

  @override
  bool operator ==(Object other) =>
      other is PageLink &&
      other.notebookId == notebookId &&
      other.pageId == pageId;

  @override
  int get hashCode => Object.hash(notebookId, pageId);
}
