import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/domain/models/page_paper.dart';
import 'package:lockin_z/domain/models/plan_item.dart';
import 'package:lockin_z/domain/models/repeat.dart';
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

  test('pages say when there is no class, and leave the classes out', () {
    PlanItem item(
      String title,
      PlanKind kind,
      DateTime at, {
      bool allDay = false,
    }) => PlanItem(
      id: title,
      title: title,
      kind: kind,
      startsAt: at.toUtc(),
      allDay: allDay,
      createdAt: DateTime.utc(2026),
      updatedAt: DateTime.utc(2026),
    );
    final items = [
      item('Biology', PlanKind.lesson, DateTime(2027, 1, 5, 9)),
      item('Study group', PlanKind.study, DateTime(2027, 1, 5, 15)),
      item('Typhoon', PlanKind.dayOff, DateTime(2027, 1, 5), allDay: true),
      item('Chemistry', PlanKind.lesson, DateTime(2027, 1, 6, 9)),
    ];
    Iterable<String> words(PlannerPageKind kind, DateTime date) =>
        plannerEntries(
          january.other(kind, date),
          a4,
          items,
          const {},
        ).map((label) => label.content);

    final day = words(PlannerPageKind.day, DateTime(2027, 1, 5));
    expect(day, containsAll(['No class: Typhoon', '3:00 PM Study group']));
    expect(day, isNot(contains('9:00 AM Biology')));

    final week = words(PlannerPageKind.week, DateTime(2027, 1, 4));
    expect(week, containsAll(['No class: Typhoon', '9:00 AM Chemistry']));
    expect(week, isNot(contains('9:00 AM Biology')));

    // A month's days have little room, so just why.
    final month = words(PlannerPageKind.month, DateTime(2027));
    expect(month, containsAll(['Typhoon', 'Study group', 'Chemistry']));
    expect(month, isNot(contains('Biology')));
  });

  test('a day page adds entries at its hours, and to-dos', () {
    final day = january.other(PlannerPageKind.day, DateTime(2027, 1, 5));
    final print = plannerPrint(day, a4);

    expect(
      [
        for (final link in print.links)
          if (link.add == PlannerAdd.atHour) link.date.hour,
      ],
      [for (var h = 6; h <= 22; h++) h],
    );
    // Tapping an hour adds something then.
    final three = print.labels.singleWhere((label) => label.content == '3 PM');
    final atThree = plannerLinkAt(day, a4, Offset(three.x + 4, three.y + 4));
    expect(
      (atThree?.add, atThree?.date),
      (PlannerAdd.atHour, DateTime(2027, 1, 5, 15)),
    );
    // Writing in the schedule doesn't.
    expect(plannerLinkAt(day, a4, Offset(three.x + 120, three.y + 10)), isNull);
    final todo = print.labels.singleWhere(
      (label) => label.content == '+ To-do',
    );
    final addsTodo = plannerLinkAt(day, a4, Offset(todo.x + 4, todo.y + 4));
    expect(
      (addsTodo?.add, addsTodo?.date),
      (PlannerAdd.todo, DateTime(2027, 1, 5)),
    );
    // Big enough for a finger.
    expect(addsTodo!.area.height, greaterThanOrEqualTo(24));

    // An undated planner's days aren't known.
    final undated = PlannerTemplate(
      kind: PlannerPageKind.day,
      date: DateTime(PlannerTemplate.undatedYear, 1, 5),
      undated: true,
    );
    expect(
      plannerPrint(undated, a4).links.where((link) => link.add != null),
      isEmpty,
    );
  });

  test("a day page's to-dos tick off in their boxes", () {
    PlanItem item(
      String title,
      PlanKind kind, {
      bool done = false,
      bool daily = false,
    }) => PlanItem(
      id: title,
      title: title,
      kind: kind,
      startsAt: DateTime(2027, 1, 5).toUtc(),
      allDay: true,
      done: done,
      repeat: daily ? const Repeat(every: RepeatEvery.day) : null,
      createdAt: DateTime.utc(2026),
      updatedAt: DateTime.utc(2026),
    );
    final items = [
      item('Read', PlanKind.todo),
      item('Essay', PlanKind.due, done: true),
      item('Gym', PlanKind.todo, daily: true),
      item('Fair', PlanKind.event),
    ];
    final day = january.other(PlannerPageKind.day, DateTime(2027, 1, 5));
    final labels = plannerEntries(day, a4, items, const {});
    Offset boxOf(String title) {
      final label = labels.singleWhere((label) => label.content == title);
      return Offset(label.x - 11, label.y + 5);
    }

    expect(plannerTickAt(day, a4, items, boxOf('Read'))?.id, 'Read');
    // Ticked again, it's taken back.
    expect(plannerTickAt(day, a4, items, boxOf('Essay'))?.id, 'Essay');
    // Repeating to-dos and what isn't done aren't ticked on a page.
    expect(plannerTickAt(day, a4, items, boxOf('Gym')), isNull);
    expect(plannerTickAt(day, a4, items, boxOf('Fair')), isNull);
    // Writing on a to-do's line doesn't tick it.
    expect(
      plannerTickAt(day, a4, items, boxOf('Read') + const Offset(60, 0)),
      isNull,
    );
    // Nor do other pages.
    expect(plannerTickAt(january, a4, items, boxOf('Read')), isNull);

    // What's done is ticked in its box.
    final tick = labels.singleWhere((label) => label.content == '✓');
    final essay = boxOf('Essay');
    expect(
      Rect.fromLTWH(tick.x, tick.y, tick.width, tick.height).contains(essay),
      isTrue,
    );
  });

  group('day pages of their own', () {
    PlanItem item(
      String title,
      PlanKind kind,
      DateTime at, {
      bool allDay = false,
    }) => PlanItem(
      id: title,
      title: title,
      kind: kind,
      startsAt: at.toUtc(),
      allDay: allDay,
      createdAt: DateTime.utc(2026),
      updatedAt: DateTime.utc(2026),
    );
    PlannerTemplate dayWith(
      Set<DayPart> parts, {
      int first = 6,
      int last = 22,
      bool clock24 = false,
    }) => PlannerTemplate(
      kind: PlannerPageKind.day,
      date: DateTime(2027, 1, 5),
      day: DayPageLayout(firstHour: first, lastHour: last, parts: parts),
      clock24: clock24,
    );
    Iterable<String> words(PlannerTemplate page) =>
        plannerPrint(page, a4).labels.map((label) => label.content);

    test('show the hours and parts picked, on a 24-hour clock', () {
      final page = dayWith(
        {
          DayPart.schedule,
          DayPart.top3,
          DayPart.todo,
          DayPart.water,
          DayPart.mood,
          DayPart.sleep,
        },
        first: 8,
        last: 17,
        clock24: true,
      );

      expect(
        words(page),
        containsAll([
          '08:00',
          '17:00',
          'Top 3 today',
          '1',
          '2',
          '3',
          'To do',
          'Water',
          'Mood',
          'Sleep',
          '21',
          '0',
          '8',
          '+ Notes page',
        ]),
      );
      expect(words(page), isNot(contains('07:00')));
      expect(words(page), isNot(contains('18:00')));
      expect(words(page), isNot(contains('Notes')));
      expect(
        [
          for (final link in plannerPrint(page, a4).links)
            if (link.add == PlannerAdd.atHour) link.date.hour,
        ],
        [for (var h = 8; h <= 17; h++) h],
      );
      final entries = plannerEntries(page, a4, [
        item('Choir', PlanKind.event, DateTime(2027, 1, 5, 15, 30)),
      ], const {}).map((label) => label.content);
      expect(entries, contains('15:30 Choir'));
    });

    test("parts don't overlap, and the to-do list makes room", () {
      final page = dayWith({...DayPart.values});
      final body = Rect.fromLTRB(0, 0, a4.width, a4.height);
      final parts = dayParts(page, body);
      final areas = [
        parts.schedule!,
        parts.top3!,
        parts.todo!,
        parts.notes!,
        ...parts.trackers.values,
      ];
      for (final (i, a) in areas.indexed) {
        expect(body.expandToInclude(a), body, reason: '$a');
        for (final b in areas.skip(i + 1)) {
          expect(a.overlaps(b), isFalse, reason: '$a and $b');
        }
      }
      expect(parts.trackers.keys, DayPart.trackers);

      // A short page has fewer to-dos, and no room for notes.
      final short = dayParts(page, const Rect.fromLTWH(0, 0, 400, 280));
      expect(short.todoRows, lessThan(10));
      expect(short.todoRows, greaterThanOrEqualTo(1));
      expect(short.notes, isNull);
    });

    test('without a schedule, what has an hour goes in the to-do list', () {
      final page = dayWith({DayPart.todo, DayPart.notes});
      final texts = plannerEntries(
        page,
        a4,
        [item('Biology', PlanKind.lesson, DateTime(2027, 1, 5, 9))],
        const {'2027-01-05': 3600},
      ).map((label) => label.content);

      expect(words(page), isNot(contains('Schedule')));
      expect(texts, containsAll(['9:00 AM Biology', '1 h 0 min studied']));
    });

    test('without a to-do list, to-dos go at their hour', () {
      final page = dayWith({DayPart.schedule});
      final labels = plannerEntries(
        page,
        a4,
        [
          item('Essay', PlanKind.due, DateTime(2027, 1, 5, 10)),
          item('Fair', PlanKind.event, DateTime(2027, 1, 5), allDay: true),
        ],
        const {'2027-01-05': 600},
      );
      final texts = labels.map((label) => label.content);

      expect(texts, contains('10:00 AM Essay'));
      expect(texts.any((text) => text.contains('Fair')), isFalse);
      expect(words(page), isNot(contains('To do')));
      // "+ Notes page" stays, at the right of the schedule's heading, so the
      // time studied goes in the page's heading.
      final studied = labels.singleWhere((l) => l.content == '10 min studied');
      final notesPage = plannerPrint(
        page,
        a4,
      ).labels.singleWhere((l) => l.content == '+ Notes page');
      expect(studied.y, lessThan(notesPage.y - 10));
      expect(
        plannerTickAt(page, a4, [
          item('Essay', PlanKind.due, DateTime(2027, 1, 5, 10)),
        ], Offset(notesPage.x, notesPage.y)),
        isNull,
      );
    });
  });

  test('entries read easily on the colors of the days', () {
    for (final kind in [PlannerPageKind.month, PlannerPageKind.week]) {
      final template = PlannerTemplate(
        kind: kind,
        date: DateTime(2027, 1, 4),
        accent: PlannerTemplate.rainbowAccent,
        rainbow: true,
      );
      final marks = plannerPrint(template, a4).marks;
      for (final planKind in PlanKind.builtIn) {
        final entries = plannerEntries(template, a4, [
          for (var i = 0; i < 7; i++)
            PlanItem(
              id: '$i',
              title: 'Entry $i',
              kind: planKind,
              startsAt: DateTime(2027, 1, 4 + i, 9).toUtc(),
              createdAt: DateTime.utc(2026),
              updatedAt: DateTime.utc(2026),
            ),
        ], const {});
        final papers = <Color>{};
        for (final entry in entries) {
          // The last thing drawn there that covers the words.
          final paper = marks
              .lastWhere(
                (mark) =>
                    mark.points.length == 2 &&
                    mark.points.first.dx <= entry.x &&
                    mark.points.last.dx >= entry.x + 10 &&
                    (mark.points.first.dy - entry.y - 4).abs() < mark.width / 2,
              )
              .color;
          papers.add(paper);
          expect(
            contrastOf(Color(entry.color), paper),
            greaterThanOrEqualTo(4.5),
            reason: '${entry.content}, $planKind on $kind',
          );
        }
        expect(papers, hasLength(7), reason: 'a color for each day');
      }
    }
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

    group('tabs of your own', () {
      const tabs = [
        PlannerTab(id: 't', name: 'Thesis', color: 0xFF5B8DBE),
        PlannerTab(id: 'o', name: 'Organization', color: 0xFFE0A458),
      ];
      final page = PlannerTemplate.book(
        start: DateTime(2027, 1),
        binder: true,
      ).first.withTabs(tabs);
      final spread = book[2].withTabs(tabs);

      test('go after the planner\'s own and to their sections', () {
        for (final template in [page, spread]) {
          const kinds = {
            PlannerPageKind.year,
            PlannerPageKind.todo,
            PlannerPageKind.stickers,
            PlannerPageKind.notes,
          };
          // The tabs come first; a month's title goes to the year too.
          final sections = plannerPrint(template, a4).links
              .where((link) => kinds.contains(link.kind) && link.paper == null)
              .take(6)
              .toList();
          expect(
            [for (final link in sections) (link.kind, link.section)],
            [
              (PlannerPageKind.year, null),
              (PlannerPageKind.todo, null),
              (PlannerPageKind.stickers, null),
              (PlannerPageKind.notes, null),
              (PlannerPageKind.notes, 't'),
              (PlannerPageKind.notes, 'o'),
            ],
            reason: template.side.name,
          );
          final areas = [for (final link in sections) link.area];
          for (final (i, area) in areas.indexed) {
            expect((Offset.zero & a4).intersect(area), area, reason: '$area');
            for (final other in areas.skip(i + 1)) {
              expect(area.overlaps(other), isFalse);
            }
          }
        }
        // Six fit on a page.
        final many = page.withTabs([
          for (var i = 0; i < PlannerTab.most; i++)
            PlannerTab(id: '$i', name: 'Tab $i', color: 0xFF5B8DBE),
        ]);
        final first = plannerPrint(
          many,
          a4,
        ).links.firstWhere((link) => link.kind == PlannerPageKind.year);
        expect(first.area.left, greaterThan(0));
      });

      test('show their names, cut short to fit', () {
        List<String> labels(PlannerTemplate template) => [
          for (final label in plannerPrint(template, a4).labels) label.content,
        ];
        expect(
          labels(page),
          containsAll(['Stickers', 'Thesis', 'Organization']),
        );
        // A spread's tabs are narrower.
        expect(labels(spread), containsAll(['Stickers', 'Thesis', 'Organi…']));
      });

      test("a tab's section is named after it, and adds pages to it", () {
        final section = spread.other(
          PlannerPageKind.notes,
          spread.start,
          section: 't',
        );
        expect(plannerTitle(section), 'Thesis');
        final print = plannerPrint(section, a4);
        expect(print.labels.map((label) => label.content), contains('THESIS'));
        final papers = print.links.where((link) => link.paper != null);
        expect(papers, hasLength(PlannerTemplate.notesPapers.length));
        expect(papers.every((link) => link.section == 't'), isTrue);
      });

      test('names read easily on every color, marked or not', () {
        for (final color in PlannerTemplate.accents) {
          final tab = PlannerTab(id: 't', name: 'Thesis', color: color);
          final mine = page.withTabs([tab]);
          for (final template in [
            mine,
            mine.other(PlannerPageKind.notes, mine.start, section: 't'),
          ]) {
            final print = plannerPrint(template, a4);
            final area = print.links
                .firstWhere((link) => link.section == 't')
                .area;
            final fill = print.marks.firstWhere(
              (mark) =>
                  mark.points.length == 2 &&
                  mark.points.first == Offset(area.left, area.center.dy) &&
                  mark.points.last == Offset(area.right, area.center.dy),
            );
            final name = print.labels.firstWhere(
              (label) => label.content == 'Thesis',
            );
            expect(
              contrastOf(Color(name.color), fill.color),
              greaterThanOrEqualTo(4.5),
              reason: color.toRadixString(16),
            );
          }
        }
      });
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
