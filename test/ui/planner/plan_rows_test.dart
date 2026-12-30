import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/repositories/planner_repository.dart';
import 'package:lockin_z/domain/models/plan_item.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/database.dart';
import '../../helpers/fonts.dart';
import '../../helpers/planner.dart';

void main() {
  // How wide the columns are depends on the words.
  setUpAll(loadRealFonts);

  testWidgetsWithDatabase("the day's plans line up in columns", (
    tester,
    db,
  ) async {
    final now = DateTime(2027, 1, 4);
    final repository = PlannerRepository(db);
    Future<void> add(
      String title,
      PlanKind kind, {
      int? hour,
      bool ends = false,
      bool reminds = false,
    }) => repository.add(
      PlanItem(
        id: '',
        title: title,
        kind: kind,
        startsAt: DateTime(2027, 1, 4, hour ?? 0).toUtc(),
        endsAt: ends ? DateTime(2027, 1, 4, hour! + 1, 30).toUtc() : null,
        allDay: hour == null,
        remindBefore: reminds ? const Duration(minutes: 30) : null,
        createdAt: now,
        updatedAt: now,
      ),
    );
    await add('Fair', PlanKind.event);
    await add('Biology', PlanKind.lesson, hour: 8, ends: true, reminds: true);
    await add('Quiz', PlanKind.exam, hour: 10, ends: true, reminds: true);
    await add('Essay', PlanKind.due, hour: 13);
    // Phones of every width, and a tablet.
    for (final size in const [
      Size(360, 800),
      Size(412, 900),
      Size(1280, 800),
    ]) {
      await pumpPlanner(
        tester,
        db,
        size: size,
        day: now,
        clock: () => DateTime(2026, 12),
      );
      await settle(tester);
      expect(tester.takeException(), isNull);
      double left(String title, String words) =>
          tester.getTopLeft(inRow(title, words)).dx;
      double right(String title, String words) =>
          tester.getTopRight(inRow(title, words)).dx;
      // When it is, with the end under the start.
      final whens = {
        left('Fair', 'All day'),
        left('Biology', '8:00 AM'),
        left('Biology', '9:30 AM'),
        left('Quiz', '10:00 AM'),
        left('Quiz', '11:30 AM'),
        left('Essay', '1:00 PM'),
      };
      expect(whens, hasLength(1));
      // What it is, with its kind under the title.
      final whats = {
        left('Fair', 'Fair'),
        left('Biology', 'Biology'),
        left('Biology', 'Class'),
        left('Quiz', 'Quiz'),
        left('Quiz', 'Exam'),
        left('Essay', 'Essay'),
      };
      expect(whats, hasLength(1));
      expect(whats.single, greaterThan(right('Quiz', '10:00 AM')));
      // When it reminds, at the end.
      expect(right('Biology', '7:30 AM'), right('Quiz', '9:30 AM'));
      expect(
        left('Biology', '7:30 AM'),
        greaterThan(right('Biology', 'Biology')),
      );
      // As far from one side of the page as from the other.
      final card = tester.getRect(
        find.ancestor(of: planRow('Quiz'), matching: find.byType(Card)).first,
      );
      final page = tester.getRect(
        find
            .ancestor(of: planRow('Quiz'), matching: find.byType(ListView))
            .first,
      );
      expect(
        card.left - page.left,
        moreOrLessEquals(page.right - card.right, epsilon: 0.5),
      );
      expect(card.left - page.left, greaterThanOrEqualTo(16));
    }
  });

  testWidgetsWithDatabase("the day's plans and what's coming up line up", (
    tester,
    db,
  ) async {
    final today = DateTime(2027, 1, 4);
    Future<void> add(String title, DateTime at, {bool reminds = false}) =>
        PlannerRepository(db).add(
          PlanItem(
            id: '',
            title: title,
            kind: PlanKind.exam,
            startsAt: at.toUtc(),
            remindBefore: reminds ? const Duration(minutes: 30) : null,
            createdAt: today,
            updatedAt: today,
          ),
        );
    await add('Quiz', DateTime(2027, 1, 4, 8), reminds: true);
    await add('Finals', DateTime(2027, 1, 17, 8));
    for (final width in const [360.0, 412.0]) {
      await pumpPlanner(
        tester,
        db,
        size: Size(width, 1400),
        day: today,
        clock: () => DateTime(2027, 1, 4, 7),
      );
      await settle(tester);
      expect(inRow('Finals', 'In 13 days'), findsOne);
      expect(
        tester.getTopLeft(inRow('Quiz', 'Exam')).dx,
        tester.getTopLeft(inRow('Finals', 'Exam')).dx,
        reason: '$width',
      );
      expect(tester.takeException(), isNull);
    }
  });

  testWidgetsWithDatabase('very big words go under each other instead', (
    tester,
    db,
  ) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final now = DateTime(2027, 1, 4);
    await PlannerRepository(db).add(
      PlanItem(
        id: '',
        title: 'Biology',
        kind: PlanKind.lesson,
        startsAt: DateTime(2027, 1, 4, 8).toUtc(),
        endsAt: DateTime(2027, 1, 4, 9, 30).toUtc(),
        remindBefore: const Duration(minutes: 30),
        createdAt: now,
        updatedAt: now,
      ),
    );
    await pumpPlanner(
      tester,
      db,
      size: const Size(360, 800),
      day: now,
      clock: () => DateTime(2026, 12),
    );
    await settle(tester);
    expect(tester.takeException(), isNull);
    await tester.scrollUntilVisible(find.text('Biology'), 200);
    final when = tester.getTopLeft(inRow('Biology', '8:00 AM – 9:30 AM'));
    final title = tester.getTopLeft(inRow('Biology', 'Biology'));
    expect(title.dx, when.dx);
    expect(title.dy, greaterThan(when.dy));
    expect(
      tester.getTopLeft(inRow('Biology', '7:30 AM')).dy,
      greaterThan(title.dy),
    );
  });
}
