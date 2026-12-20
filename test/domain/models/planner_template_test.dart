import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/domain/models/planner_template.dart';

void main() {
  test('a year planner has the year, 12 months and their weeks', () {
    final book = PlannerTemplate.book(start: DateTime(2027, 1));
    final kinds = book.map((page) => page.kind).toList();

    expect(kinds.first, PlannerPageKind.year);
    expect(kinds.where((kind) => kind == PlannerPageKind.month), hasLength(12));
    // Weeks from the one holding January 1 to the one holding December 31.
    final weeks = book.where((page) => page.kind == PlannerPageKind.week);
    expect(weeks.first.date, DateTime(2026, 12, 28));
    expect(weeks.last.covers(DateTime(2027, 12, 31)), isTrue);
    expect(weeks, hasLength(53));
    // Each month comes before its weeks.
    expect(book[1].date, DateTime(2027, 1));
    expect(book[2].kind, PlannerPageKind.week);
  });

  test('a school year with Sunday weeks and day pages', () {
    final book = PlannerTemplate.book(
      start: DateTime(2026, 8, 20),
      weekStartsMonday: false,
      hasWeeks: false,
      hasDays: true,
    );
    final days = book.where((page) => page.kind == PlannerPageKind.day);

    expect(book.first.date, DateTime(2026, 8));
    expect(book.first.lastDay, DateTime(2027, 7, 31));
    expect(book.where((page) => page.kind == PlannerPageKind.week), isEmpty);
    expect(days, hasLength(365));
    expect(days.first.date, DateTime(2026, 8));
    expect(book.first.weekOf(DateTime(2026, 8, 5)), DateTime(2026, 8, 2));
  });

  test('templates are saved and read back', () {
    final template = PlannerTemplate(
      kind: PlannerPageKind.week,
      date: DateTime(2027, 3, 1),
      weekStartsMonday: false,
      accent: PlannerTemplate.accents[2],
      hasDays: true,
    );

    expect(PlannerTemplate.fromJson(template.toJson()), template);
    expect(PlannerTemplate.fromJson({'kind': 'decade'}), isNull);
    expect(PlannerTemplate.fromJson(null), isNull);
  });
}
