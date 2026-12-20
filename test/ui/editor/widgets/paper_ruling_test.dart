import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/domain/models/page_paper.dart';
import 'package:lockin_z/ui/editor/widgets/paper_ruling.dart';

void main() {
  const a4 = Size(595, 842);
  List<RulingMarks> marks(PaperStyle style) =>
      paperRuling(PagePaper(style: style), a4);
  bool onPage(Offset point) =>
      point.dx >= 0 &&
      point.dx <= a4.width &&
      point.dy >= 0 &&
      point.dy <= a4.height;

  test('every style stays on the page', () {
    for (final style in PaperStyle.values) {
      for (final group in marks(style)) {
        expect(group.points.every(onPage), isTrue, reason: style.name);
        if (!group.areDots) expect(group.points.length.isEven, isTrue);
      }
    }
  });

  test('Cornell notes have a cue column and a summary', () {
    final (:cueRight, :summaryTop) = cornellParts(a4);
    final frame = marks(PaperStyle.cornell).last.points;
    expect(frame, contains(Offset(cueRight, summaryTop)));
    expect(frame, contains(Offset(a4.width, summaryTop)));
  });

  test('music has staves of five lines', () {
    final lines = marks(PaperStyle.music).single.points;
    final ys = {for (final point in lines) point.dy}.toList()..sort();
    expect(ys.length % 5, 0);
    final spacing = const PagePaper(style: PaperStyle.music).spacingPoints;
    expect(ys[1] - ys[0], closeTo(spacing, 0.001));
    expect(ys[5] - ys[4], greaterThan(spacing * 2));
  });

  test('a checklist has a box on every line but the first', () {
    final [lines, boxes] = marks(PaperStyle.checklist);
    expect(boxes.points.length, (lines.points.length ~/ 2 - 1) * 8);
  });

  test('triangle dots shift every other row by half', () {
    final dots = marks(PaperStyle.isometric).single.points;
    final rows = <double, List<double>>{};
    for (final dot in dots) {
      (rows[dot.dy] ??= []).add(dot.dx);
    }
    final [first, second, ...] = rows.values.toList();
    expect(
      second.first - first.first,
      closeTo((first[1] - first[0]) / 2, 0.001),
    );
  });
}
