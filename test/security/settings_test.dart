// Trying this much takes a while, and longer beside other tests.
@Timeout(Duration(minutes: 5))
library;

import 'dart:convert';
import 'dart:ui';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/cover_repository.dart';
import 'package:lockin_z/data/repositories/page_design_repository.dart';
import 'package:lockin_z/data/repositories/planner_repository.dart';
import 'package:lockin_z/data/repositories/reminder_repository.dart';
import 'package:lockin_z/data/repositories/schedule_photo_repository.dart';
import 'package:lockin_z/data/repositories/schedule_repository.dart';
import 'package:lockin_z/data/repositories/settings_repository.dart';
import 'package:lockin_z/data/repositories/subject_repository.dart';
import 'package:lockin_z/domain/models/class_schedule.dart';
import 'package:lockin_z/domain/models/plan_days.dart';
import 'package:lockin_z/ui/schedule/drawing/schedule_drawing.dart';

import '../helpers/alarms.dart';
import '../helpers/hostile_notebook.dart';
import '../helpers/hostile_settings.dart';
import '../helpers/images.dart';
import '../helpers/reminders.dart';

/// Settings come back from a backup, which may be damaged or changed. If one
/// bad value kept them from being read, the app would never start again.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final now = DateTime.utc(2026, 12, 20, 8);

  /// Draws [schedule]'s picture, as its screen does when it opens.
  void draw(ClassSchedule schedule) {
    final recorder = PictureRecorder();
    final ScheduleSize(:width, :height) = schedule.look.size;
    paintSchedule(
      Canvas(recorder),
      Size(width.toDouble(), height.toDouble()),
      schedule,
    );
    recorder.endRecording().dispose();
  }

  /// Restores [json] on a new phone, and reads all of it as the app does.
  Future<void> use(Map<String, Object?> json) async {
    final db = AppDatabase(NativeDatabase.memory());
    try {
      final settings = SettingsRepository(db);
      final photos = MemoryImageStore();
      await settings.restoreUserSettings(
        json,
        covers: CoverRepository(MemoryImageStore()),
        schedulePhotos: SchedulePhotoRepository(photos),
      );
      // Their IDs are the names of files.
      expect(photos.files.keys.every((name) => name.length == 40), isTrue);
      await settings.toolPreferences();
      await settings.colorPreferences();
      await settings.textPreferences();
      await settings.toolBarPreferences();
      await settings.zoomBox();
      await settings.sideBySide();
      await settings.notebookStart();
      await settings.appLook();
      await settings.pageLooks();
      await settings.reminderPreferences();
      final cards = await settings.flashcardReminder();
      cards?.coming([
        (due: now.toUtc(), notebookId: 'a', notebook: 'Biology'),
      ], now);
      await settings.library();
      await settings.searchEngine();
      await settings.watchStudyTimer().first;
      await settings.watchLibrary().first;
      await settings.watchAppLook().first;
      await SubjectRepository(db).toJson();
      final repository = ScheduleRepository(db);
      final schedules = await repository.schedules();
      schedules.forEach(draw);
      for (final own in await repository.designs()) {
        draw(
          ClassSchedule(
            id: '',
            classes: [for (final each in schedules) ...each.classes],
            look: ScheduleLook(design: own.design),
          ),
        );
      }
      await PageDesignRepository(db).toJson();
      final planner = PlannerRepository(db);
      await planner.toJson();
      await planner.kindsToJson();
      final items = await planner.items();
      for (final item in items) {
        item
          ..lastDate
          ..nextReminder(now);
      }
      final days = PlanDays(items);
      for (var day = 1; day <= 42; day++) {
        final date = DateTime(2026, 12, day);
        for (final item in days.inOrder(date)) {
          item.endOn(date);
        }
      }
      await ReminderRepository(
        FakeReminders(),
        alarms: FakeAlarms(),
        settings: settings,
        clock: () => now,
      ).syncPlanner(await planner.items());
      // And backs it up again.
      jsonEncode(await settings.userSettings());
    } finally {
      await db.close();
    }
  }

  Map<String, Object?> copyOf(Map<String, Object?> json) =>
      jsonDecode(jsonEncode(json)) as Map<String, Object?>;

  // Four of the values in each place, others at the next place. Each is a
  // test of its own, as they take a while.
  for (var i = 0; i < 4; i++) {
    test('restoring them takes any value anywhere, ${i + 1} of 4', () async {
      final good = await goodSettings(notebookId: hostileId(1), now: now);
      await use(good);
      final places = placesIn(good).toList();
      // Or it wouldn't be all the settings.
      expect(places.length, greaterThan(250));

      final values = hostileValues.entries.toList();
      for (final (at, place) in places.indexed) {
        final MapEntry(key: name, :value) =
            values[(at + i * 5) % values.length];
        final json = copyOf(good);
        spoil(json, place, value);
        try {
          await use(json);
        } on Object catch (error) {
          fail('${place.join('.')} with $name: $error');
        }
      }
    });
  }

  for (final MapEntry(key: name, :value) in hostileValues.entries) {
    test('restoring them takes $name everywhere', () async {
      final json = await goodSettings(notebookId: hostileId(1), now: now);
      leavesIn(json).toList().forEach((place) => spoil(json, place, value));

      await use(json);
    });
  }
}
