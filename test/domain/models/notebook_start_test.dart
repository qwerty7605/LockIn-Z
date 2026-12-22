import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/domain/models/notebook_start.dart';

void main() {
  test('starts as a blank A4 page standing up', () {
    const start = NotebookStart();
    expect(start.paper, const PagePaper());
    expect(
      (start.width, start.height),
      (PageSize.a4.width, PageSize.a4.height),
    );
  });

  test('a page on its side is wider than tall', () {
    const start = NotebookStart(size: PageSize.long, sideways: true);
    expect((start.width, start.height), (936, 612));
  });

  test('is kept, and keeps what is usable of a damaged one', () {
    const start = NotebookStart(
      paper: PagePaper(
        style: PaperStyle.twoColumns,
        spacing: 8.5,
        color: 0xFFE3F4E8,
        lineColor: 0xFFA5CDA8,
      ),
      size: PageSize.phone,
      sideways: true,
    );
    expect(NotebookStart.fromJson(start.toJson()), start);
    expect(const NotebookStart().toJson(), {'style': 'blank', 'size': 'a4'});

    final damaged = NotebookStart.fromJson(const {
      'style': 'origami',
      'spacing': 99,
      'size': 'tabloid',
      'color': 'pink',
    });
    expect(damaged.paper.style, PaperStyle.blank);
    expect(damaged.paper.spacing, PagePaper.maxSpacing);
    expect(damaged.size, PageSize.a4);
    expect(damaged.paper.color, PagePaper.white);
    expect(NotebookStart.fromJson(null), const NotebookStart());
  });

  test('never keeps a planner page', () {
    final start = const NotebookStart().copyWith(
      paper: const PagePaper(style: PaperStyle.lined)
          .withTemplate(PlannerTemplate.book(start: DateTime(2027)).first),
    );
    expect(start.paper.template, isNull);
    expect(start.paper.style, PaperStyle.lined);
  });

  test('keeps the design the first page is made from', () {
    const start = NotebookStart(size: PageSize.long, design: 'cornell');

    expect(NotebookStart.fromJson(start.toJson()), start);
    expect(start.copyWith(sideways: true).design, 'cornell');
    expect(start.withDesign(null).design, isNull);
    expect(start.withDesign(null).size, PageSize.long);
    expect(NotebookStart.fromJson({'design': ''}).design, isNull);
    expect(start, isNot(start.withDesign('other')));
  });
}
