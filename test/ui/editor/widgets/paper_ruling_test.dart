import 'dart:math' as math;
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

  test('a page as big as a wall is ruled in no time', () {
    const wall = Size(14400, 14400);
    final time = Stopwatch()..start();
    for (final style in PaperStyle.values) {
      final groups = paperRuling(PagePaper(style: style, spacing: 0.01), wall);
      expect(
        groups.fold(0, (sum, group) => sum + group.points.length),
        lessThan(3000000),
        reason: style.name,
      );
    }
    expect(time.elapsed, lessThan(const Duration(seconds: 5)));
  });

  group('writing', () {
    /// The lines across the page of [style], from the top.
    List<double> linesOf(PaperStyle style) => {
      for (final group in marks(style))
        if (!group.areDots)
          for (var i = 0; i + 1 < group.points.length; i += 2)
            if (group.points[i].dy == group.points[i + 1].dy)
              group.points[i].dy,
    }.toList()..sort();

    test('goes from line to line on paper with lines', () {
      for (final style in [
        PaperStyle.lined,
        PaperStyle.cornell,
        PaperStyle.checklist,
        PaperStyle.twoColumns,
        PaperStyle.calligraphy,
        PaperStyle.handwriting,
        PaperStyle.music,
      ]) {
        final paper = PagePaper(style: style);
        final lines = linesOf(style);
        final next = writingLineOn(paper, usual: 5);
        // From any line, but the last ones, the next is a line as well.
        for (final line in lines.where((line) => line < 500)) {
          expect(
            lines.any((other) => (other - line - next).abs() < 0.001),
            isTrue,
            reason: '${style.name} from $line by $next',
          );
        }
      }
    });

    test('goes down whole squares, or as far as the user picked', () {
      const grid = PagePaper(style: PaperStyle.grid);
      final square = grid.spacingPoints;
      expect(writingLineOn(grid, usual: square * 2.2), square * 2);
      expect(writingLineOn(grid, usual: 1), square);
      expect(
        writingLineOn(const PagePaper(style: PaperStyle.blank), usual: 25),
        25,
      );
    });

    test('starts on a line, right of the margin', () {
      for (final style in PaperStyle.values) {
        final (:left, :line) = writingStartOn(PagePaper(style: style), a4);
        expect(left, inInclusiveRange(0, a4.width / 2));
        if (line == null) continue;
        expect(
          linesOf(style).any((other) => (other - line).abs() < 0.001),
          isTrue,
          reason: style.name,
        );
      }
      expect(
        writingStartOn(const PagePaper(style: PaperStyle.lined), a4).left,
        paperMarginLine,
      );
    });

    test('starts away from the edges on paper without lines', () {
      const blank = PagePaper(style: PaperStyle.blank);
      expect(writingStartOn(blank, a4), (left: 36, line: null));
      // Less on small pages.
      expect(writingStartOn(blank, const Size(200, 300)).left, 20);
    });
  });

  test('every style stays on the page', () {
    for (final style in PaperStyle.values) {
      for (final group in marks(style)) {
        expect(group.points.every(onPage), isTrue, reason: style.name);
        if (!group.areDots) expect(group.points.length.isEven, isTrue);
      }
    }
  });

  List<(Offset, Offset)> segments(List<Offset> points) => [
    for (var i = 0; i + 1 < points.length; i += 2) (points[i], points[i + 1]),
  ];

  test('a bold grid makes every fifth line bolder', () {
    final [thin, bold] = marks(PaperStyle.boldGrid);
    expect(bold.width, greaterThan(thin.width));
    final spacing = const PagePaper(style: PaperStyle.boldGrid).spacingPoints;
    final boldXs = {
      for (final (from, to) in segments(bold.points))
        if (from.dx == to.dx) from.dx,
    };
    expect(boldXs.first, closeTo(spacing * 5, 0.001));
    expect(
      segments(thin.points).length,
      greaterThan(segments(bold.points).length * 3),
    );
  });

  test('hexagons tile the page with sides of the same length', () {
    final side = const PagePaper(style: PaperStyle.hexagons).spacingPoints;
    final lines = segments(marks(PaperStyle.hexagons).single.points);
    final whole = [
      for (final (from, to) in lines)
        if (from.dx > 0 && to.dx > 0 && from.dx < a4.width && to.dx < a4.width)
          if (from.dy > 0 &&
              to.dy > 0 &&
              from.dy < a4.height &&
              to.dy < a4.height)
            (to - from).distance,
    ];
    expect(whole, isNotEmpty);
    expect(whole.every((length) => (length - side).abs() < 0.001), isTrue);
  });

  test('handwriting lines have a dashed line halfway between solid ones', () {
    final [solid, dashed, margin] = marks(PaperStyle.handwriting);
    final spacing = const PagePaper(style: PaperStyle.handwriting)
        .spacingPoints;
    final solidYs = {for (final point in solid.points) point.dy}.toList()
      ..sort();
    final dashedYs = {for (final point in dashed.points) point.dy}.toList()
      ..sort();
    expect(solidYs[1] - solidYs[0], closeTo(spacing, 0.001));
    expect(dashedYs.first, closeTo(solidYs[0] + spacing / 2, 0.001));
    expect(dashed.points.length, greaterThan(solid.points.length * 10));
    expect(margin.points.first.dx, paperMarginLine);
  });

  test('two columns split the page down the middle', () {
    final [rows, middle] = marks(PaperStyle.twoColumns);
    expect(rows.points.first.dy, paperTopSpace);
    expect(middle.points.map((point) => point.dx).toSet(), {a4.width / 2});
  });

  test('calligraphy lines slant like italic letters', () {
    final [_, slants] = marks(PaperStyle.calligraphy);
    final lines = segments(slants.points);
    expect(lines.length, greaterThan(10));
    for (final (from, to) in lines) {
      final angle =
          math.atan2(from.dy - to.dy, to.dx - from.dx) * 180 / math.pi;
      expect(angle, closeTo(55, 0.01));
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
