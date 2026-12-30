import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/domain/models/contents_page.dart';
import 'package:lockin_z/domain/models/page_text.dart';
import 'package:lockin_z/domain/models/text_look.dart';

void main() {
  PageText text(String content, {double y = 0, List<LineLook>? lines}) =>
      PageText(
        id: content,
        pageId: 'page',
        content: content,
        fontSize: 12,
        color: 0xFF000000,
        x: 0,
        y: y,
        width: 100,
        height: 20,
        look: lines == null ? null : TextLook(lines: lines),
        addedAt: DateTime.utc(2026, 12, 28),
      );
  const title = LineLook(size: LineSize.title);
  const heading = LineLook(size: LineSize.heading);

  List<ContentsEntry> list(
    List<({String? bookmark, List<PageText> texts})> pages,
  ) => contentsOf([
    for (final (index, page) in pages.indexed)
      (index: index, bookmark: page.bookmark, texts: page.texts),
  ], bookmarkName: (index, name) => name.isEmpty ? 'Page ${index + 1}' : name);

  test('lists bookmarks and headings from the top of each page down', () {
    expect(
      list([
        (
          bookmark: 'Exam notes',
          texts: [
            text('Cells', y: 300, lines: [heading]),
            text('Biology\nplain', y: 10, lines: [title]),
            text('nothing special'),
          ],
        ),
        (bookmark: null, texts: []),
        (bookmark: '', texts: []),
      ]),
      [
        (index: 0, name: 'Exam notes', level: 0),
        (index: 0, name: 'Biology', level: 0),
        (index: 0, name: 'Cells', level: 1),
        (index: 2, name: 'Page 3', level: 0),
      ],
    );
  });

  test('lists nothing twice', () {
    final page = [
      text('Biology', lines: [title]),
    ];

    expect(list([(bookmark: 'biology', texts: page)]), hasLength(1));
    expect(list([(bookmark: '', texts: page)]).single.name, 'Biology');
  });

  test('leaves out sticky notes, and ends somewhere', () {
    expect(
      list([
        (
          bookmark: null,
          texts: [text('note').copyWith(look: () => TextLook.note)],
        ),
        (
          bookmark: null,
          texts: [
            text(
              List.filled(900, 'x' * 900).join('\n'),
              lines: List.filled(900, heading),
            ),
          ],
        ),
      ]),
      hasLength(mostContentsEntries),
    );
  });
}
