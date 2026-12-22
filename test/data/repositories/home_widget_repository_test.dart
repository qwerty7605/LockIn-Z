import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/repositories/home_widget_repository.dart';
import 'package:lockin_z/domain/models/plan_item.dart';
import 'package:lockin_z/domain/models/repeat.dart';
import 'package:lockin_z/domain/models/study_timer.dart';

void main() {
  final now = DateTime(2026, 12, 21, 8); // Monday
  PlanItem item(
    String title,
    PlanKind kind,
    DateTime startsAt, {
    bool allDay = false,
    bool weekly = false,
    bool done = false,
  }) => PlanItem(
    id: title,
    title: title,
    kind: kind,
    startsAt: startsAt.toUtc(),
    allDay: allDay,
    repeat: weekly ? Repeat.weekly : null,
    done: done,
    createdAt: DateTime.utc(2026),
    updatedAt: DateTime.utc(2026),
  );

  test("gives the widget each day's plan and study time", () {
    final items = [
      item(
        'Cell biology',
        PlanKind.lesson,
        DateTime(2026, 12, 14, 9),
        weekly: true,
      ),
      item('Essay', PlanKind.due, DateTime(2026, 12, 21), allDay: true),
      item('Old to-do', PlanKind.todo, DateTime(2026, 12, 21, 7), done: true),
      item('Chemistry', PlanKind.exam, DateTime(2026, 12, 22, 13, 30)),
    ];
    final timer = StudyTimer(
      endsAt: now.toUtc().add(const Duration(minutes: 5)),
      focusLog: const {'2026-12-21': 1500},
    );

    final values = HomeWidgetRepository.valuesFor(items, timer, now);

    expect(jsonDecode(values['plan_2026-12-21']! as String), [
      {'m': -1, 't': 'Due · Essay'},
      {'m': 540, 't': 'Class · Cell biology'},
    ]);
    expect(jsonDecode(values['plan_2026-12-22']! as String), [
      {'m': 810, 't': 'Exam · Chemistry'},
    ]);
    expect(values['plan_2026-12-23'], '[]');
    expect(values['study_2026-12-21'], 25);
    expect(
      values['focus_ends'],
      now.toUtc().add(const Duration(minutes: 5)).millisecondsSinceEpoch,
    );
  });
}
