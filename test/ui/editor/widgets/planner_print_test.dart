import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/domain/models/page_paper.dart';
import 'package:lockin_z/domain/models/plan_item.dart';
import 'package:lockin_z/domain/models/subject.dart';
import 'package:lockin_z/ui/core/readable_color.dart';
import 'package:lockin_z/ui/editor/widgets/planner_print.dart';

void main() {
  const a4 = Size(595.28, 841.89);
  final january = PlannerTemplate(
    kind: PlannerPageKind.month,
    date: DateTime(2027, 1),
  );

  test('titles name the page', () {
    expect(plannerTitle(january), 'January 2027');
    expect(
      plannerTitle(january.other(PlannerPageKind.week, DateTime(2026, 12, 28))),
      'Dec 28, 2026 – Jan 3, 2027',
    );
    expect(
      plannerTitle(january.other(PlannerPageKind.week, DateTime(2027, 1, 4))),
      'Jan 4 – 10, 2027',
    );
    expect(
      plannerTitle(january.other(PlannerPageKind.day, DateTime(2027, 1, 5))),
      'Tuesday, January 5, 2027',
    );
    expect(
      plannerTitle(january.other(PlannerPageKind.year, DateTime(2026, 8))),
      'August 2026 – July 2027',
    );
  });

  test("a month's days go to their day, its rows to their week, and its "
      'heading to the year', () {
    // Even in a planner made without day pages: a day gets its page when
    // it's opened.
    expect(january.hasDays, isFalse);
    final print = plannerPrint(january, a4);
    final fifth = print.links.firstWhere(
      (link) =>
          link.kind == PlannerPageKind.day && link.date == DateTime(2027, 1, 5),
    );
    final row = print.links.firstWhere(
      (link) =>
          link.kind == PlannerPageKind.week &&
          link.area.top <= fifth.area.top &&
          link.area.bottom > fifth.area.top,
    );

    expect(
      plannerLinkAt(january, a4, fifth.area.center)?.date,
      DateTime(2027, 1, 5),
    );
    expect(row.date, DateTime(2027, 1, 4));
    expect(
      plannerLinkAt(january, a4, const Offset(100, 50))?.kind,
      PlannerPageKind.year,
    );
    // Everything stays on the page.
    for (final label in print.labels) {
      expect(label.x + 1, inInclusiveRange(0, a4.width));
      expect(label.y, inInclusiveRange(0, a4.height));
    }
  });

  test("the year's months have a row for each of their weeks", () {
    final year = january.other(PlannerPageKind.year, DateTime(2027, 1));
    final print = plannerPrint(year, a4);
    // Where [month]'s rows are, and the top of its label [day].
    (Rect, double) place(int month, String day) {
      final box = print.links
          .firstWhere(
            (link) =>
                link.kind == PlannerPageKind.month &&
                link.date == DateTime(2027, month),
          )
          .area;
      final label = print.labels.lastWhere(
        (label) =>
            label.content == day && box.contains(Offset(label.x, label.y)),
      );
      return (
        Rect.fromLTRB(box.left, box.top + 36, box.right, box.bottom - 4),
        label.y,
      );
    }

    // February 2027 has four weeks, May six; both fill their boxes.
    for (final (month, first, last, weeks) in [
      (2, '1', '22', 4),
      (5, '1', '31', 6),
    ]) {
      final (rows, top) = place(month, first);
      final (_, bottom) = place(month, last);
      final row = rows.height / weeks;
      expect(top, inInclusiveRange(rows.top, rows.top + row));
      expect(bottom, inInclusiveRange(rows.bottom - row, rows.bottom));
    }
  });

  test("the year's days go to their day, and the rest of a month to it", () {
    final year = january.other(PlannerPageKind.year, DateTime(2027, 1));
    final print = plannerPrint(year, a4);
    final march = print.links
        .firstWhere(
          (link) =>
              link.kind == PlannerPageKind.month &&
              link.date == DateTime(2027, 3),
        )
        .area;
    final seventeenth = print.labels.firstWhere(
      (label) =>
          label.content == '17' && march.contains(Offset(label.x, label.y)),
    );

    final day = plannerLinkAt(
      year,
      a4,
      Offset(seventeenth.x + 3, seventeenth.y + 4),
    );
    expect(
      (day?.kind, day?.date),
      (PlannerPageKind.day, DateTime(2027, 3, 17)),
    );
    // The month's name goes to the month.
    final name = plannerLinkAt(year, a4, march.topLeft + const Offset(20, 8));
    expect(
      (name?.kind, name?.date),
      (PlannerPageKind.month, DateTime(2027, 3)),
    );
  });

  test("a week's days go to their day, even without day pages", () {
    final week = january.other(PlannerPageKind.week, DateTime(2027, 1, 4));
    expect(
      [
        for (final link in plannerPrint(week, a4).links)
          if (link.kind == PlannerPageKind.day) link.date.day,
      ],
      [4, 5, 6, 7, 8, 9, 10],
    );
  });

  test('a day adds pages of notes, which go back to it', () {
    final day = january.other(PlannerPageKind.day, DateTime(2027, 1, 5));
    final notes = january.other(PlannerPageKind.dayNotes, DateTime(2027, 1, 5));
    PlannerLink adds(PlannerTemplate page) => plannerPrint(
      page,
      a4,
    ).links.singleWhere((link) => link.kind == PlannerPageKind.dayNotes);

    for (final page in [day, notes]) {
      final link = adds(page);
      expect((link.date, link.paper), (DateTime(2027, 1, 5), PaperStyle.blank));
      expect(
        plannerPrint(page, a4).labels.where((l) => l.content == '+ Notes page'),
        hasLength(1),
      );
      // Big enough for a finger.
      expect(link.area.height, greaterThanOrEqualTo(24));
    }
    expect(plannerTitle(notes), 'Notes, Tuesday, Jan 5');
    final back = plannerLinkAt(notes, a4, const Offset(100, 50));
    expect(
      (back?.kind, back?.date),
      (PlannerPageKind.day, DateTime(2027, 1, 5)),
    );
    // No entries print on notes.
    expect(
      plannerEntries(notes, a4, [
        PlanItem(
          id: 'a',
          title: 'Quiz',
          kind: PlanKind.exam,
          startsAt: DateTime(2027, 1, 5, 9).toUtc(),
          createdAt: DateTime.utc(2026),
          updatedAt: DateTime.utc(2026),
        ),
      ], const {}),
      isEmpty,
    );
  });

  test('entries and study time show on their days', () {
    PlanItem item(String title, PlanKind kind, DateTime at) => PlanItem(
      id: title,
      title: title,
      kind: kind,
      startsAt: at.toUtc(),
      createdAt: DateTime.utc(2026),
      updatedAt: DateTime.utc(2026),
    );
    final items = [
      item('Biology', PlanKind.lesson, DateTime(2027, 1, 5, 9)),
      item('Essay', PlanKind.due, DateTime(2027, 1, 5, 17)),
      item('Later', PlanKind.event, DateTime(2027, 2, 1, 9)),
    ];
    final day = january.other(PlannerPageKind.day, DateTime(2027, 1, 5));
    final texts = plannerEntries(day, a4, items, const {
      '2027-01-05': 5400,
    }).map((label) => label.content);

    expect(texts, contains('9:00 AM Biology'));
    expect(texts, contains('5:00 PM Essay'));
    expect(texts, contains('1 h 30 min studied'));
    expect(texts.any((text) => text.contains('Later')), isFalse);
    final month = plannerEntries(january, a4, items, const {});
    expect(
      month.map((label) => label.content),
      containsAll(['Biology', 'Essay']),
    );

    // With subjects, the day says how long each one was studied.
    final bySubject = plannerEntries(
      day,
      a4,
      items,
      const {'2027-01-05': 5400},
      subjectLog: const {
        '2027-01-05': {'math': 3600, 'bio': 1200, 'gone': 600},
      },
      subjects: const [
        Subject(id: 'bio', name: 'Bio', color: 0xFF2E7D32),
        Subject(id: 'math', name: 'Math', color: 0xFF1E5BD8),
      ],
    ).map((label) => label.content);
    expect(
      bySubject,
      contains('1 h 30 min studied: Math 1 h 0 min, Bio 20 min'),
    );
  });

  test('every planner color prints text that reads easily', () {
    for (final accent in PlannerTemplate.accents) {
      for (final kind in PlannerPageKind.values) {
        final template = PlannerTemplate(
          kind: kind,
          date: DateTime(2027, 1, 4),
          accent: accent,
        );
        final labels = plannerPrint(template, a4).labels;
        // The title sits on the full color, and is large, which needs 3:1;
        // the rest is on white or a light tint of it, and needs 4.5:1.
        expect(
          contrastOf(Color(labels.first.color), Color(accent)),
          greaterThanOrEqualTo(3),
        );
        final tint = Color.lerp(Color(accent), const Color(0xFFFFFFFF), 0.82)!;
        for (final label in labels.skip(1)) {
          expect(
            contrastOf(Color(label.color), tint),
            greaterThanOrEqualTo(4.5),
            reason: '${label.content} on $kind',
          );
        }
      }
    }
  });

  group('binder', () {
    final book = PlannerTemplate.book(
      start: DateTime(2027, 1),
      binder: true,
      spreads: true,
    );

    test('tabs go to every month and to the sections', () {
      final right = book[3];
      expect(
        (right.kind, right.side),
        (PlannerPageKind.month, PlannerSide.right),
      );
      final months = plannerPrint(
        right,
        a4,
      ).links.where((link) => link.kind == PlannerPageKind.month).toList();
      expect(
        [for (final link in months) link.date.month],
        [for (var m = 1; m <= 12; m++) m],
      );
      // Down the outer edge.
      expect(months.every((link) => link.area.right > a4.width - 10), isTrue);

      final left = plannerPrint(book[2], a4).links;
      for (final kind in [
        PlannerPageKind.year,
        PlannerPageKind.todo,
        PlannerPageKind.stickers,
        PlannerPageKind.notes,
      ]) {
        expect(
          left.where((link) => link.kind == kind && link.area.left < 10),
          hasLength(1),
          reason: kind.name,
        );
      }
    });

    test('a day on either side of a spread shows its date', () {
      final days = PlannerTemplate.book(
        start: DateTime(2027, 1),
        binder: true,
        spreads: true,
        hasDays: true,
      ).where((page) => page.kind == PlannerPageKind.day);
      for (final side in [PlannerSide.left, PlannerSide.right]) {
        final day = days.firstWhere((page) => page.side == side);
        expect(
          plannerPrint(day, a4).labels.map((label) => label.content),
          contains(plannerTitle(day).toUpperCase()),
          reason: side.name,
        );
      }
    });

    test("a spread's month shows each day once over its two pages", () {
      int days(PlannerTemplate page) => plannerPrint(
        page,
        a4,
      ).labels.where((label) => int.tryParse(label.content) != null).length;

      expect(days(book[2]) + days(book[3]), 31);
    });

    test("entries show on the half of the month with their day", () {
      final items = [
        PlanItem(
          id: 'a',
          title: 'Sunday exam',
          kind: PlanKind.exam,
          startsAt: DateTime(2027, 1, 3, 9).toUtc(),
          createdAt: DateTime.utc(2026),
          updatedAt: DateTime.utc(2026),
        ),
      ];
      String texts(PlannerTemplate page) => [
        for (final label in plannerEntries(page, a4, items, const {}))
          label.content,
      ].join();

      expect(texts(book[2]), isNot(contains('Sunday exam')));
      expect(texts(book[3]), contains('Sunday exam'));
    });

    test('the notes section adds pages of the paper tapped', () {
      final papers = plannerPrint(book.last, a4).links
          .where((link) => link.paper != null)
          .map((link) => link.paper)
          .toList();
      expect(papers, PlannerTemplate.notesPapers);
    });

    test('undated pages have no day numbers or entries', () {
      final undated = PlannerTemplate.book(
        start: DateTime(2027, 1),
        binder: true,
        undated: true,
      );
      final month = undated[1];
      expect(plannerTitle(month), 'January');
      expect(
        plannerPrint(
          month,
          a4,
        ).labels.where((label) => int.tryParse(label.content) != null),
        isEmpty,
      );
    });
  });
}
