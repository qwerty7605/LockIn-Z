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

  test('a binder book splits years, months and weeks over spreads', () {
    final book = PlannerTemplate.book(
      start: DateTime(2027, 1),
      binder: true,
      rainbow: true,
      spreads: true,
    );
    String name(PlannerTemplate page) => '${page.kind.name}:${page.side.name}';

    expect(book.take(6).map(name), [
      'year:left',
      'year:right',
      'month:left',
      'month:right',
      'week:left',
      'week:right',
    ]);
    expect(book.skip(book.length - 3).map(name), [
      'todo:left',
      'stickers:right',
      'notes:left',
    ]);
    expect(book.every((page) => page.binder && page.rainbow), isTrue);
    expect(book.every((page) => page.start == DateTime(2027)), isTrue);
    final notes = book.last;
    expect(notes.notesPage(notes).side, PlannerSide.right);
    expect(notes.notesPage(notes).kind, PlannerPageKind.paper);
    // Sections aren't about dates.
    expect(notes.covers(DateTime(2027)), isFalse);
  });

  test('an undated book has twelve months of five weeks', () {
    final book = PlannerTemplate.book(
      start: DateTime(2027, 6),
      binder: true,
      undated: true,
      hasDays: true,
    );
    final months = book.where((page) => page.kind == PlannerPageKind.month);
    final weeks = book.where((page) => page.kind == PlannerPageKind.week);

    expect(months.first.date, DateTime(PlannerTemplate.undatedYear));
    expect(months, hasLength(12));
    expect(weeks, hasLength(60));
    expect(book.where((page) => page.kind == PlannerPageKind.day), isEmpty);
    expect(book.every((page) => page.undated), isTrue);
  });

  test('binder templates are saved and read back', () {
    final template = PlannerTemplate(
      kind: PlannerPageKind.month,
      date: DateTime(2027, 3),
      binder: true,
      rainbow: true,
      side: PlannerSide.right,
      undated: true,
      start: DateTime(2027),
    );

    expect(PlannerTemplate.fromJson(template.toJson()), template);
    // Older planners read as before.
    expect(
      PlannerTemplate.fromJson({'kind': 'month', 'date': '2027-03-01'}),
      PlannerTemplate(kind: PlannerPageKind.month, date: DateTime(2027, 3)),
    );
  });

  test("a planner's day pages and clock are kept on every page", () {
    const day = DayPageLayout(
      firstHour: 7,
      lastHour: 21,
      parts: {DayPart.schedule, DayPart.top3, DayPart.mood},
    );
    final book = PlannerTemplate.book(
      start: DateTime(2027, 1),
      binder: true,
      day: day,
      clock24: true,
    );

    for (final page in book) {
      expect((page.day, page.clock24), (day, true));
    }
    final made = book.first.other(PlannerPageKind.day, DateTime(2027, 1, 6));
    expect((made.day, made.clock24), (day, true));
    expect(PlannerTemplate.fromJson(made.toJson()), made);
    // Planners made before keep the usual day pages.
    expect(book.first.toJson().containsKey('day'), isTrue);
    expect(
      PlannerTemplate.book(start: DateTime(2027, 1)).first.toJson(),
      isNot(contains('day')),
    );

    final changed = made.withDayPages(const DayPageLayout(), clock24: false);
    expect(changed.day, const DayPageLayout());
    expect(changed.clock24, isFalse);
    expect(
      (changed.kind, changed.date, changed.binder),
      (made.kind, made.date, made.binder),
    );
  });

  test("day pages' layouts are read back, and odd ones made sensible", () {
    const layout = DayPageLayout(
      firstHour: 0,
      lastHour: 23,
      parts: {DayPart.water, DayPart.sleep},
    );
    expect(DayPageLayout.fromJson(layout.toJson()), layout);
    expect(DayPageLayout.fromJson(null), const DayPageLayout());
    expect(layout.hours, hasLength(24));
    // Too few hours, unknown parts and hours out of the day.
    expect(
      DayPageLayout.fromJson({
        'firstHour': 10,
        'lastHour': 11,
        'parts': ['todo', 'pets'],
      }),
      const DayPageLayout(firstHour: 10, lastHour: 23, parts: {DayPart.todo}),
    );
    expect(
      DayPageLayout.fromJson({'firstHour': 30, 'lastHour': 40}),
      const DayPageLayout(),
    );
    expect(const DayPageLayout().withPart(DayPart.notes, false).parts, {
      DayPart.schedule,
      DayPart.todo,
    });
  });

  test("a planner's own tabs are kept on its pages, and its sections' pages "
      'know theirs', () {
    const thesis = PlannerTab(id: 't', name: 'Thesis', color: 0xFF5B8DBE);
    const org = PlannerTab(id: 'o', name: 'Org', color: 0xFFE0A458);
    final notes = PlannerTemplate.book(
      start: DateTime(2027, 1),
      binder: true,
      spreads: true,
    ).last.withTabs(const [thesis, org]);
    expect(notes.tabs, [thesis, org]);
    expect((notes.section, notes.tab), (null, null));

    final first = notes.other(
      PlannerPageKind.notes,
      notes.start,
      section: thesis.id,
    );
    expect(first.tabs, [thesis, org]);
    expect(first.tab, thesis);
    // Its added pages are in the section too, on the other side.
    final added = first.notesPage(first);
    expect((added.kind, added.section), (PlannerPageKind.paper, thesis.id));
    expect(PlannerTemplate.fromJson(added.toJson()), added);
    expect(added, isNot(added.withTabs(const [thesis])));
    expect(first, isNot(notes.other(PlannerPageKind.notes, notes.start)));
    // Planners without them don't save them.
    expect(
      notes.withTabs(const []).toJson(),
      isNot(anyOf(contains('tabs'), contains('section'))),
    );
  });

  test("tabs that can't be read are left out", () {
    final json =
        PlannerTemplate.book(
            start: DateTime(2027, 1),
            binder: true,
          ).first.toJson()
          ..['tabs'] = [
            {'id': 't', 'name': 'Thesis', 'color': 0xFF5B8DBE},
            {'id': '', 'name': 'No ID', 'color': 0xFF5B8DBE},
            {'id': 'x', 'name': 'No color'},
            'Org',
          ]
          ..['section'] = 7;
    final template = PlannerTemplate.fromJson(json)!;
    expect(template.tabs, const [
      PlannerTab(id: 't', name: 'Thesis', color: 0xFF5B8DBE),
    ]);
    expect(template.section, isNull);
  });
}
