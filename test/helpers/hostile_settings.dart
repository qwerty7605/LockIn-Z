import 'dart:convert';

import 'package:drift/native.dart';
import 'package:image/image.dart' as img;
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/cover_repository.dart';
import 'package:lockin_z/data/repositories/page_design_repository.dart';
import 'package:lockin_z/data/repositories/planner_repository.dart';
import 'package:lockin_z/data/repositories/schedule_photo_repository.dart';
import 'package:lockin_z/data/repositories/schedule_repository.dart';
import 'package:lockin_z/data/repositories/settings_repository.dart';
import 'package:lockin_z/data/repositories/subject_repository.dart';
import 'package:lockin_z/domain/models/class_schedule.dart';
import 'package:lockin_z/domain/models/day_reminder.dart';
import 'package:lockin_z/domain/models/flashcard_reminder.dart';
import 'package:lockin_z/domain/models/holiday_settings.dart';
import 'package:lockin_z/domain/models/library.dart';
import 'package:lockin_z/domain/models/page_paper.dart';
import 'package:lockin_z/domain/models/page_look.dart';
import 'package:lockin_z/domain/models/picture_place.dart';
import 'package:lockin_z/domain/models/plan_item.dart';
import 'package:lockin_z/domain/models/reading_preferences.dart';
import 'package:lockin_z/domain/models/reminder_preferences.dart';
import 'package:lockin_z/domain/models/repeat.dart';
import 'package:lockin_z/domain/models/schedule_designs.dart';
import 'package:lockin_z/domain/models/stroke.dart';
import 'package:lockin_z/domain/models/study_timer.dart';
import 'package:lockin_z/domain/models/subject.dart';
import 'package:lockin_z/domain/models/tool_preferences.dart';

import 'hostile_notebook.dart';
import 'images.dart';

/// Settings as a backup holds them, with one of everything a user can make
/// their own, for tests to spoil. [notebookId] has a folder, a label, a pin
/// and a cover, and the planner has entries from [now] on.
Future<Map<String, Object?>> goodSettings({
  required String notebookId,
  required DateTime now,
}) async {
  final db = AppDatabase(NativeDatabase.memory());
  final settings = SettingsRepository(db);
  final picture = img.encodeJpg(img.Image(width: 20, height: 30));
  final covers = CoverRepository(MemoryImageStore());
  await covers.restore(hostileId(50), picture);
  final schedulePhotos = SchedulePhotoRepository(MemoryImageStore());
  await schedulePhotos.restore(hostileId(51), picture);
  await settings.noteFirstDay(now);
  final subject = await SubjectRepository(db).save(
    const Subject(id: '', name: 'Biology', color: 0xFF2E7D32, code: 'BIO 101'),
  );
  await settings.setLibrary(
    const Library()
        .withFolder(Folder(id: 'first', name: 'First year', createdAt: now))
        .withLabel(
          const NotebookLabel(id: 'exam', name: 'Exam soon', color: 0xFFD9597F),
        )
        .withNotebookLabel(notebookId, 'exam', true)
        .withPinned(notebookId, true)
        .withCover(
          notebookId,
          CoverLook(
            color: 0xFF3F9A6B,
            pictureId: hostileId(50),
            place: const PicturePlace(x: 0.5, y: -0.5, zoom: 2, whole: true),
          ),
        ),
  );
  await settings.setToolPreferences(
    (await settings.toolPreferences()).withFavorite(
      const FavoritePen(
        id: 'pen',
        tool: EditorTool.pen,
        kind: StrokeTool.fountain,
        color: 0xFF1E5BD8,
        size: 2.5,
      ),
    ),
  );
  await settings.setColorPreferences(await settings.colorPreferences());
  await settings.setPageLooks(const PageLooks(photo: PageLook.whitePaper));
  await settings.setReadingPreferences(
    const ReadingPreferences(speed: 1.5, language: 'en-US', readsCards: true),
  );
  await settings.setReminderPreferences(
    const ReminderPreferences(ringInClass: true),
  );
  await settings.setFlashcardReminder(
    const FlashcardReminder(on: true, minute: 390, weekdays: {1, 5}),
  );
  PlanItem item(String title, PlanKind kind, Repeat repeat) => PlanItem(
    id: '',
    title: title,
    kind: kind,
    startsAt: now,
    endsAt: now.add(const Duration(hours: 1)),
    allDay: false,
    repeat: repeat,
    done: false,
    note: 'Bring paper',
    remindBefore: const Duration(hours: 1),
    alarm: true,
    subjectId: subject.id,
    createdAt: now,
    updatedAt: now,
  );
  final planner = PlannerRepository(db);
  await planner.add(item('Mathematics', PlanKind.lesson, Repeat.weekly));
  await planner.add(
    item(
      'Exam',
      PlanKind.exam,
      Repeat(every: RepeatEvery.day, until: now.add(const Duration(days: 6))),
    ),
  );
  await planner.add(
    item(
      'Project',
      PlanKind.due,
      Repeat.weekly,
    ).copyWith(allDay: true, remindBefore: const DayReminder(1).before),
  );
  await planner.saveHolidays(
    const HolidaySettings(
      on: true,
      asked: true,
      hidden: {'edsa'},
      dayOff: {'rizal': false, 'eidAlFitr 2027-03-10': true},
    ),
  );
  final schedules = ScheduleRepository(db);
  final design = scheduleDesignOf('catNap')!;
  await schedules.save(
    ClassSchedule(
      id: '',
      title: 'First semester',
      classes: [
        ScheduleClass(
          id: '1',
          name: 'Biology',
          code: 'BIO',
          teacher: 'A. Santos',
          color: 0xFF2E7D32,
          meetings: const [
            ClassMeeting(weekdays: {1, 4}, start: 480, end: 570, room: '201'),
          ],
        ),
      ],
      look: ScheduleLook(
        design: design.copyWith(backdrop: ScheduleBackdrop.photo, tilt: 2),
        photo: SchedulePhoto(
          hostileId(51),
          place: const PicturePlace(x: 0.5, y: -0.5, zoom: 2),
        ),
        heading: 'My week',
        subtitle: 'BSBio 2A',
        note: 'You can do this!',
        freeDay: 'Rest',
      ),
      remindBefore: const Duration(hours: 1),
      alarm: true,
    ),
  );
  await schedules.addDesign('Cats', design);
  await PageDesignRepository(db).save(
    name: 'Two columns',
    paper: const PagePaper(style: PaperStyle.lined),
    width: 595,
    height: 842,
    strokes: [
      Stroke(
        id: 's',
        pageId: 'p',
        tool: StrokeTool.pen,
        color: 0xFF000000,
        width: 2,
        points: const [
          StrokePoint(x: 1, y: 2, pressure: 0.5),
          StrokePoint(x: 5, y: 9, pressure: 0.5, time: 8),
        ],
        startedAt: now,
      ),
    ],
  );
  final day = now.toIso8601String().substring(0, 10);
  await settings.changeStudyTimer(
    (_) => StudyTimer(
      subjectId: subject.id,
      focusLog: {day: 2400},
      subjectLog: {
        day: {subject.id: 1200},
      },
    ),
  );
  // Read back, so any value can go anywhere in it.
  final json = jsonDecode(
    jsonEncode(
      await settings.userSettings(
        covers: covers,
        schedulePhotos: schedulePhotos,
      ),
    ),
  );
  await db.close();
  return json as Map<String, Object?>;
}
