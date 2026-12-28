import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/domain/models/page_table.dart';
import 'package:lockin_z/domain/models/page_text.dart';
import 'package:lockin_z/ui/editor/ink/page_image_frame.dart';
import 'package:lockin_z/ui/editor/ink/selection_painter.dart';
import 'package:lockin_z/ui/editor/ink/selection_transform.dart';
import 'package:lockin_z/ui/editor/ink/table_layout.dart';
import 'package:lockin_z/ui/editor/ink/text_layout.dart';

void main() {
  PageText tableOf(String content, {double rotation = 0}) => fitted(
    PageText(
      id: 't',
      pageId: 'p',
      content: content,
      fontSize: 10,
      color: 0xFF000000,
      x: 100,
      y: 100,
      width: 200,
      height: 10,
      rotation: rotation,
      table: PageTable(columns: const [1, 3], rowHeight: 30, hasHeader: true),
      addedAt: DateTime.utc(2026, 12, 28),
    ),
  );

  test('has a row for each line, as high as what it says needs', () {
    final text = tableOf('a\tb\n\t\nc\t${'long words ' * 40}');
    final layout = TableLayout(text);
    expect(layout.across, [0, 50, 200]);
    expect(layout.down.take(3), [0, 30, 60]);
    expect(layout.down.last, greaterThan(120));
    expect(text.height, layout.height);
  });

  test('cells are inside their own, and know where their words are', () {
    final text = tableOf('a\tb\n\tc');
    final cells = TableLayout(text).cells;
    expect([for (final cell in cells) cell.text.content], ['a', 'b', 'c']);
    for (final cell in cells) {
      expect(
        text.content.substring(cell.start, cell.start + 1),
        cell.text.content,
      );
      expect(text.frame.contains(cell.text.frame.center), isTrue);
    }
    expect(cells[0].text.x, lessThan(150));
    expect(cells[1].text.x, greaterThan(150));
    expect(cells[2].text.y, greaterThan(130));
  });

  test('cells turn with the table', () {
    final text = tableOf('a\tb', rotation: math.pi / 2);
    final cells = TableLayout(text).cells;
    // On its side, the second column is below the first.
    expect(
      cells[1].text.frame.center.dy,
      greaterThan(cells[0].text.frame.center.dy + 20),
    );
    expect(cells[0].text.rotation, closeTo(math.pi / 2, 1e-9));
  });

  test('a PDF gets its words and its lines', () {
    final text = tableOf('a\tb\n\t');
    expect([for (final plain in plainTextsOf(text)) plain.content], ['a', 'b']);
    // The first row's color, and the lines.
    expect(tableShapes(text), hasLength(2));
  });

  test('an empty one is still a grid', () {
    final text = tableOf('\t\n\t\n\t');
    expect(plainTextsOf(text), isEmpty);
    expect(text.height, 90);
  });

  test('pulling the bottom gives rows more room, a corner scales it all', () {
    final text = tableOf('a\tb\nc\td');
    final box = text.frame;
    final down = SelectionTransform.resize(
      box,
      const Offset(0, 60),
      handle: SelectionHandle.bottom,
    ).applyToText(text);
    expect(down.table!.rowHeight, closeTo(60, 0.5));
    expect(down.fontSize, 10);
    expect(down.width, closeTo(200, 0.01));
    expect(down.y, closeTo(100, 0.5));

    final corner = SelectionTransform.resize(
      box,
      const Offset(200, 60),
      handle: SelectionHandle.bottomRight,
    ).applyToText(text);
    expect(corner.fontSize, closeTo(20, 0.5));
    expect(corner.table!.rowHeight, closeTo(60, 1.5));
    expect(corner.width, closeTo(400, 8));
  });

  test('it can be pulled up and down, unlike other text', () {
    Iterable<SelectionHandle> handlesOf(PageText text) =>
        InkSelection(const [], texts: [text]).resizeHandles(pixel: 0.5).keys;
    final table = tableOf('a\tb\nc\td\ne\tf');
    expect(
      handlesOf(table),
      containsAll([SelectionHandle.top, SelectionHandle.bottom]),
    );
    final text = fitted(
      PageText(
        id: 't',
        pageId: 'p',
        content: 'a\nb\nc\nd\ne\nf',
        fontSize: 10,
        color: 0xFF000000,
        x: 100,
        y: 100,
        width: 200,
        height: 10,
        addedAt: DateTime.utc(2026, 12, 28),
      ),
    );
    expect(handlesOf(text), isNot(contains(SelectionHandle.bottom)));
    expect(handlesOf(text), contains(SelectionHandle.right));
  });
}
