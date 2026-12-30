import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/domain/models/page_link.dart';

import '../../helpers/hostile_notebook.dart';

void main() {
  final [notebook, page, copy, pageCopy] = [
    for (var i = 1; i <= 4; i++) hostileId(i),
  ];

  test('is read as it was written', () {
    for (final link in [
      PageLink(notebookId: notebook),
      PageLink(notebookId: notebook, pageId: page),
    ]) {
      expect(PageLink.parse('$link'), link);
    }
  });

  test('anything else is no link', () {
    for (final text in [
      null,
      '',
      '/',
      'https://example.com',
      '$notebook/',
      '/$page',
      '$notebook/$page/$page',
      '../$notebook',
      "$notebook' OR 1=1",
    ]) {
      expect(PageLink.parse(text), isNull, reason: '$text');
    }
  });

  test('leads within the copy of a notebook, and elsewhere as before', () {
    PageLink copied(PageLink link) =>
        link.inCopy(from: notebook, to: copy, pageIds: {page: pageCopy});
    expect(
      copied(PageLink(notebookId: notebook, pageId: page)),
      PageLink(notebookId: copy, pageId: pageCopy),
    );
    expect(copied(PageLink(notebookId: notebook)), PageLink(notebookId: copy));
    final other = PageLink(notebookId: hostileId(8), pageId: hostileId(9));
    expect(copied(other), other);
  });
}
