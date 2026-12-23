import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/planner_repository.dart';
import 'package:lockin_z/data/repositories/reminder_repository.dart';
import 'package:lockin_z/data/repositories/schedule_repository.dart';
import 'package:lockin_z/data/services/picture_gallery.dart';
import 'package:lockin_z/ui/schedule/view_models/schedule_view_model.dart';

import '../../helpers/alarms.dart';
import '../../helpers/reminders.dart';

class _FakeGallery implements PictureGallery {
  final names = <String>[];

  @override
  Future<void> savePng(Uint8List bytes, {required String name}) async {
    names.add(name);
  }
}

void main() {
  late AppDatabase db;
  late ScheduleRepository schedules;
  late _FakeGallery gallery;
  late FakeReminders reminders;
  late FakeAlarms alarms;
  late ScheduleViewModel viewModel;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    schedules = ScheduleRepository(db);
    gallery = _FakeGallery();
    reminders = FakeReminders();
    alarms = FakeAlarms();
    viewModel = ScheduleViewModel(
      scheduleRepository: schedules,
      plannerRepository: PlannerRepository(db),
      reminderRepository: ReminderRepository(
        reminders,
        alarms: alarms,
        clock: () => DateTime(2026, 8, 10, 9).toUtc(),
      ),
      gallery: gallery,
      clock: () => DateTime(2026, 8, 10, 9, 5, 3),
    );
  });

  tearDown(() async {
    viewModel.dispose();
    await db.close();
  });

  test('reading the same classes again adds only new ones', () async {
    const load =
        'IT 101\tIntro to Computing\tMTh 7:30-9 am\tCON101A\n'
        'GEC 5\tPurposive Communication\tW 1-3 pm\tACAD201A\n';
    expect(await viewModel.readText(load), (found: 2, added: 2));
    expect(await viewModel.readText(load), (found: 2, added: 0));
    expect(
      await viewModel.readText(
        'GEC 5\tPurposive Communication\tW 1-3 pm\tACAD201A\n'
        'PE 1\tMovement\tS 8-10 am\tGYM\n',
      ),
      (found: 2, added: 1),
    );
    final classes = (await schedules.schedules()).single.classes;
    expect(
      [for (final each in classes) each.code],
      ['IT 101', 'GEC 5', 'PE 1'],
    );
  });

  test('a saved picture is named after its schedule and the time', () async {
    await viewModel.readText('IT 101\tIntro to Computing\tMTh 7:30-9 am\n');
    await viewModel.savePicture(Uint8List(0));
    expect(gallery.names, ['First semester 2026-2027 2026-08-10 09.05.03']);
  });

  test('offers exact times when class reminders could come late', () async {
    reminders.exact = false;
    await viewModel.readText('IT 101\tIntro to Computing\tMTh 7:30-9 am\n');
    expect(viewModel.remindersLate, isFalse);
    await viewModel.addToPlanner(
      firstDay: DateTime(2026, 8, 10),
      lastDay: DateTime(2026, 12, 4),
      remindBefore: const Duration(hours: 1),
    );
    expect(viewModel.remindersLate, isTrue);
    await viewModel.allowExactReminders();
    expect(viewModel.remindersLate, isFalse);
  });

  test('an alarm before each class is one switch, and stays through '
      'changes', () async {
    await viewModel.readText('IT 101\tIntro to Computing\tMTh 7:30-9 am\n');
    await viewModel.addToPlanner(
      firstDay: DateTime(2026, 8, 10),
      lastDay: DateTime(2026, 12, 4),
    );
    expect(alarms.ringing, isEmpty);
    expect(reminders.scheduled, isEmpty);

    // There was no reminder, so half an hour before.
    await viewModel.setAlarm(true);
    expect(viewModel.schedule!.alarm, isTrue);
    expect(alarms.ringing.first.at.toLocal(), DateTime(2026, 8, 13, 7));
    expect(alarms.ringing.first.title, 'Class: Intro to Computing');
    expect(reminders.scheduled, isEmpty);

    await viewModel.updatePlanner();
    expect(viewModel.schedule!.alarm, isTrue);
    expect(alarms.ringing, isNotEmpty);

    await viewModel.setAlarm(false);
    expect(alarms.ringing, isEmpty);
    expect(reminders.scheduled, isNotEmpty);
    await viewModel.removeFromPlanner();
    expect(reminders.scheduled, isEmpty);
  });
}
