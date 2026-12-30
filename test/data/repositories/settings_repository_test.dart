import '../../helpers/hostile_notebook.dart';
import '../../helpers/images.dart';

import 'package:lockin_z/domain/models/flashcard_reminder.dart';
import 'package:lockin_z/domain/models/guide_part.dart';
import 'package:lockin_z/domain/models/holiday_settings.dart';
import 'package:lockin_z/domain/models/app_look.dart';
import 'package:lockin_z/domain/models/page_image.dart';
import 'package:lockin_z/domain/models/page_look.dart';
import 'package:lockin_z/domain/models/plan_item.dart';
import 'package:lockin_z/domain/models/reminder_preferences.dart';
import 'package:lockin_z/domain/models/library.dart';
import 'package:lockin_z/domain/models/notebook_start.dart';
import 'package:lockin_z/data/repositories/planner_repository.dart';
import 'package:lockin_z/data/repositories/notebook_repository.dart';
import 'package:lockin_z/data/repositories/cover_repository.dart';

import 'dart:convert';
import 'dart:typed_data';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:lockin_z/data/repositories/schedule_photo_repository.dart';
import 'package:lockin_z/domain/models/schedule_designs.dart';
import 'package:lockin_z/domain/models/subject.dart';
import 'package:lockin_z/data/repositories/subject_repository.dart';
import 'package:lockin_z/data/repositories/schedule_repository.dart';
import 'package:lockin_z/domain/models/class_schedule.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/page_design_repository.dart';
import 'package:lockin_z/data/repositories/settings_repository.dart';
import 'package:lockin_z/domain/models/color_preferences.dart';
import 'package:lockin_z/domain/models/picture_place.dart';
import 'package:lockin_z/domain/models/search_engine.dart';
import 'package:lockin_z/domain/models/tool_bar_preferences.dart';
import 'package:lockin_z/domain/models/tool_bars.dart';
import 'package:lockin_z/domain/models/side_by_side.dart';
import 'package:lockin_z/domain/models/study_timer.dart';
import 'package:lockin_z/domain/models/tool_preferences.dart';
import 'package:lockin_z/domain/models/window_place.dart';
import 'package:lockin_z/domain/models/zoom_box.dart';

void main() {
  late AppDatabase db;
  late SettingsRepository settings;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    settings = SettingsRepository(db);
  });

  tearDown(() => db.close());

  test('each part of the guide shows once, for new people and those who ask '
      'for it', () async {
    final due = <Set<GuidePart>>[];
    final watching = settings.watchGuide().listen(due.add);
    // Not for those who had the app before.
    expect(await settings.takeGuidePart(GuidePart.home), isFalse);

    for (var i = 0; i < 2; i++) {
      await settings.startGuide();
      expect(await settings.takeGuidePart(GuidePart.home), isTrue);
      expect(await settings.takeGuidePart(GuidePart.home), isFalse);
      // The other is for when a notebook opens.
      expect(await settings.takeGuidePart(GuidePart.notebook), isTrue);
      expect(await settings.takeGuidePart(GuidePart.notebook), isFalse);
    }
    await pumpEventQueue();
    expect(due.first, isEmpty);
    expect(due.last, isEmpty);
    expect(due, contains(equals(GuidePart.values.toSet())));

    await settings.startGuide();
    await settings.endGuide();
    expect(await settings.takeGuidePart(GuidePart.notebook), isFalse);
    await watching.cancel();

    // Only for the first who asks, as when two notebooks open at once.
    await settings.startGuide();
    final taken = await Future.wait([
      for (var i = 0; i < 3; i++) settings.takeGuidePart(GuidePart.notebook),
    ]);
    expect(taken, [true, false, false]);
  });

  test('a guide that was saved badly does not show', () async {
    for (final saved in ['{}', '"home"', '[1, null, "nowhere"]']) {
      await db
          .into(db.settings)
          .insertOnConflictUpdate(SettingRow(key: 'guide', value: saved));
      expect(await settings.watchGuide().first, isEmpty, reason: saved);
      for (final part in GuidePart.values) {
        expect(await settings.takeGuidePart(part), isFalse, reason: saved);
      }
    }
  });

  test('reads the timer again after something else changed it', () async {
    final seen = <bool>[];
    final watching = settings.watchStudyTimer().listen(
      (timer) => seen.add(timer.isRunning),
    );
    await pumpEventQueue();
    // Written as the timer widget's button does, past what's watched.
    final running = const StudyTimer().started(DateTime.now().toUtc());
    await db.customStatement(
      'INSERT OR REPLACE INTO settings (key, value) VALUES (?, ?)',
      ['study_timer', jsonEncode(running.toJson())],
    );
    await pumpEventQueue();
    expect(seen, [false]);

    settings.reread();
    await pumpEventQueue();
    expect(seen, [false, true]);
    await watching.cancel();
  });

  test('fingers draw and no pen is known at first', () async {
    expect(await settings.drawWithFinger(), isTrue);
    expect(await settings.penDetected(), isFalse);
    expect(await settings.askedForPermissions(), isFalse);
    expect(await settings.askedAboutDrive(), isFalse);
  });

  test('remembers changes', () async {
    await settings.setDrawWithFinger(false);
    await settings.setPenDetected();
    await settings.setAskedForPermissions();
    await settings.setAskedAboutDrive();

    final reopened = SettingsRepository(db);
    expect(await reopened.drawWithFinger(), isFalse);
    expect(await reopened.penDetected(), isTrue);
    expect(await reopened.askedForPermissions(), isTrue);
    expect(await reopened.askedAboutDrive(), isTrue);
  });

  test('remembers tool preferences', () async {
    expect((await settings.toolPreferences()).tool, EditorTool.pen);

    await settings.setToolPreferences(
      const ToolPreferences()
          .withTool(EditorTool.highlighter)
          .withSize(EditorTool.highlighter, 20),
    );

    final restored = await SettingsRepository(db).toolPreferences();
    expect(restored.tool, EditorTool.highlighter);
    expect(restored.sizeOf(EditorTool.highlighter), 20);
  });

  test('remembers recent and favorite colors', () async {
    expect((await settings.colorPreferences()).recents, isEmpty);

    await settings.setColorPreferences(
      const ColorPreferences().withRecent(0xFF112233).withFavorite(0xFF445566),
    );

    final colors = await settings.colorPreferences();
    expect(colors.recents, [0xFF112233]);
    expect(colors.favorites, [0xFF445566]);
  });

  test('searches with Google until another website is picked', () async {
    expect(await settings.searchEngine(), SearchEngine.google);

    await settings.setSearchEngine(SearchEngine.duckDuckGo);

    expect(
      await SettingsRepository(db).searchEngine(),
      SearchEngine.duckDuckGo,
    );
  });

  test('backs up the tools and colors, but not finger drawing', () async {
    await settings.setToolPreferences(
      const ToolPreferences(tool: EditorTool.pencil),
    );
    await settings.setSearchEngine(SearchEngine.wikipedia);
    await settings.setColorPreferences(
      const ColorPreferences().withFavorite(0xFF445566),
    );
    await settings.setDrawWithFinger(false);
    const start = NotebookStart(
      paper: PagePaper(style: PaperStyle.calligraphy, color: 0xFFFFF5B8),
      size: PageSize.b5,
    );
    await settings.setNotebookStart(start);
    const look = AppLook(color: 0xFF0E8577, dark: DarkLook.always);
    await settings.setAppLook(look);
    const pageLooks = PageLooks(
      photo: PageLook.whitePaper,
      scan: PageLook.blackAndWhite,
    );
    await settings.setPageLooks(pageLooks);
    const holidays = HolidaySettings(
      on: true,
      asked: true,
      color: 0xFF00796B,
      hidden: {'edsa'},
      dayOff: {'chineseNewYear': false},
    );
    await PlannerRepository(db).saveHolidays(holidays);
    final design = (await PageDesignRepository(db).save(
      name: 'Lab report',
      paper: const PagePaper(style: PaperStyle.grid),
      width: 612,
      height: 792,
    ))!;
    final backup = jsonDecode(
      jsonEncode(await settings.userSettings()),
    ) as Map<String, Object?>;
    final otherDb = AppDatabase(NativeDatabase.memory());
    addTearDown(otherDb.close);
    final other = SettingsRepository(otherDb);

    await other.restoreUserSettings(backup);

    expect((await other.toolPreferences()).tool, EditorTool.pencil);
    expect((await other.colorPreferences()).favorites, [0xFF445566]);
    expect(await other.searchEngine(), SearchEngine.wikipedia);
    expect(await other.notebookStart(), start);
    expect(await other.appLook(), look);
    expect(await other.pageLooks(), pageLooks);
    expect(await PlannerRepository(otherDb).holidays(), holidays);
    expect(await PageDesignRepository(otherDb).designs(), [design]);
    expect(await other.drawWithFinger(), isTrue);
  });

  group('the first day', () {
    test('stays the earliest the app was opened', () async {
      expect(await settings.firstDay(), isNull);
      await settings.noteFirstDay(DateTime(2027, 1, 15, 23, 50));
      expect(await settings.firstDay(), DateTime(2027, 1, 15));
      await settings.noteFirstDay(DateTime(2027, 3, 1, 8));
      expect(await settings.firstDay(), DateTime(2027, 1, 15));
      // As when the phone's clock was wrong at first.
      await settings.noteFirstDay(DateTime(2027, 1, 14, 8));
      expect(await settings.firstDay(), DateTime(2027, 1, 14));
    });

    test('comes along in backups, the earliest of both', () async {
      await settings.noteFirstDay(DateTime(2027, 1, 15));
      final backup = jsonDecode(
        jsonEncode(await settings.userSettings()),
      ) as Map<String, Object?>;
      for (final (here, after) in [
        (DateTime(2027, 6, 1), DateTime(2027, 1, 15)),
        (DateTime(2026, 12, 30), DateTime(2026, 12, 30)),
      ]) {
        final otherDb = AppDatabase(NativeDatabase.memory());
        addTearDown(otherDb.close);
        final other = SettingsRepository(otherDb);
        await other.noteFirstDay(here);
        await other.restoreUserSettings(backup);
        expect(await other.firstDay(), after);
      }
    });

    test('is left alone by backups without one, or with an odd one', () async {
      for (final backup in <Map<String, Object?>>[
        {},
        for (final odd in <Object?>[
          null,
          7,
          '',
          'soon',
          const ['2020-01-01'],
        ])
          {'first_day': odd},
      ]) {
        await settings.restoreUserSettings(backup);
        expect(await settings.firstDay(), isNull, reason: '$backup');
      }
    });
  });

  test('restores what it can of damaged settings', () async {
    await settings.setColorPreferences(
      const ColorPreferences().withFavorite(0xFF445566),
    );
    await settings.setToolPreferences(
      const ToolPreferences(tool: EditorTool.pencil),
    );

    await settings.restoreUserSettings({'tools': 'pencil', 'unknown': 1});

    expect((await settings.toolPreferences()).tool, EditorTool.pen);
    expect((await settings.colorPreferences()).favorites, [0xFF445566]);
  });

  test('remembers where the tool bars are, on this device only', () async {
    expect((await settings.toolBars()).first.place, isNull);
    expect((await settings.toolBars()).hasSecond, isFalse);

    const ruler = ToolBarButton.shortcut(ToolBarShortcut.ruler);
    await settings.setToolBars(
      ToolBars(
        first: const ToolBarPreferences(
          place: ToolBarPlace.floating,
          x: 0.25,
          y: 0.75,
          vertical: false,
        ),
        second: ToolBars.empty.copyWith(buttons: [ruler]),
        hasSecond: true,
      ),
    );

    final saved = await SettingsRepository(db).toolBars();
    expect(saved.first.place, ToolBarPlace.floating);
    expect((saved.first.x, saved.first.y), (0.25, 0.75));
    expect(saved.first.vertical, isFalse);
    expect(saved.hasSecond, isTrue);
    expect(saved.second.buttons, [ruler]);
    expect((await settings.userSettings()).keys, isNot(contains('tool_bar')));
  });

  test('remembers where the floating windows are, on this device only, '
      'whatever is saved', () async {
    const start = WindowPlace(width: 280, height: 420);
    expect(await settings.calculatorWindow(start), start);
    expect(await settings.webSearchWindow(start), start);
    expect(await settings.webSearchFloats(), isFalse);

    const calculator = WindowPlace(x: 0.2, y: 0.3, width: 300, height: 500);
    const webSearch = WindowPlace(x: 0.4, y: 0.1, width: 350, height: 600);
    await settings.setCalculatorWindow(calculator);
    await settings.setWebSearchWindow(webSearch);
    await settings.setWebSearchFloats(true);
    final reopened = SettingsRepository(db);
    expect(await reopened.calculatorWindow(start), calculator);
    expect(await reopened.webSearchWindow(start), webSearch);
    expect(await reopened.webSearchFloats(), isTrue);

    const names = [
      'calculator_window',
      'web_search_window',
      'web_search_floats',
    ];
    final kept = (await settings.userSettings()).keys;
    for (final name in names) {
      expect(kept, isNot(contains(name)));
      await (db.update(db.settings)..where((row) => row.key.equals(name)))
          .write(const SettingsCompanion(value: Value('{"x": "left"}')));
    }
    expect(await reopened.calculatorWindow(start), start);
    expect(await reopened.webSearchWindow(start), start);
    expect(await reopened.webSearchFloats(), isFalse);
  });

  test('remembers how the zoom box is set up, on this device only', () async {
    final first = await settings.zoomBox();
    expect(first.zoom, ZoomBoxSettings.defaultZoom);
    expect((first.height, first.movesOn, first.isKnown), (null, true, false));

    await settings.setZoomBox(
      const ZoomBoxSettings(
        zoom: 5,
        height: 0.5,
        movesOn: false,
        pause: Duration(seconds: 1),
        lineMm: 12,
        isKnown: true,
      ),
    );

    final saved = await SettingsRepository(db).zoomBox();
    expect((saved.zoom, saved.height, saved.lineMm), (5, 0.5, 12));
    expect((saved.movesOn, saved.isKnown), (false, true));
    expect(saved.pause, const Duration(seconds: 1));
    expect((await settings.userSettings()).keys, isNot(contains('zoom_box')));
  });

  test('remembers how two notebooks share the screen, on this device '
      'only', () async {
    final first = await settings.sideBySide();
    expect(first.share, 0.5);
    expect((first.stackedUpright, first.stackedSideways), (true, false));

    await settings.setSideBySide(
      const SideBySideSettings(
        share: 0.3,
        stackedUpright: false,
        stackedSideways: true,
      ),
    );

    final saved = await SettingsRepository(db).sideBySide();
    expect(saved.share, 0.3);
    expect((saved.stackedUpright, saved.stackedSideways), (false, true));
    expect(
      (await settings.userSettings()).keys,
      isNot(contains('side_by_side')),
    );
  });

  test('tells open notebooks what one of them changes', () async {
    final heard = <WritingChange>[];
    final listening = settings.writingChanges.listen(heard.add);
    addTearDown(listening.cancel);
    const tools = ToolPreferences();
    settings.tellWritingChange((by: 'biology', value: tools));
    await pumpEventQueue();
    expect(heard, [(by: 'biology', value: tools)]);
  });

  test('a damaged tool bar place falls back to the default', () {
    final read = ToolBarPreferences.fromJson(const {
      'place': 'ceiling',
      'x': 7,
      'y': 'high',
      'vertical': 'yes',
    });

    expect(read.place, isNull);
    expect((read.x, read.y, read.vertical), (1, 0.5, true));
  });

  test('remembers straight lines and how long to hold for shapes', () async {
    const defaults = ToolPreferences();
    expect(defaults.holdForShapes, isTrue);
    expect(defaults.straight, {EditorTool.tape});

    await settings.setToolPreferences(
      defaults
          .withStraight(EditorTool.highlighter, true)
          .withHoldForShapes(false)
          .withHoldTime(const Duration(milliseconds: 900)),
    );

    final saved = await settings.toolPreferences();
    expect(saved.straight, {EditorTool.tape, EditorTool.highlighter});
    expect(saved.holdForShapes, isFalse);
    expect(saved.holdTime, const Duration(milliseconds: 900));
    expect(
      saved.withHoldTime(Duration.zero).holdTime,
      ToolPreferences.minHoldTime,
    );
  });

  test('backups carry the planner, focus time and cover pictures', () async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    await PlannerRepository(db).add(
      PlanItem(
        id: '',
        title: 'Exam',
        kind: PlanKind.exam,
        startsAt: DateTime.utc(2026, 12, 22, 9),
        notebookId: notebook.id,
        createdAt: DateTime.utc(2026),
        updatedAt: DateTime.utc(2026),
      ),
    );
    await settings.changeStudyTimer(
      (timer) => timer.withFocusLog({'2026-12-19': 600, '2026-12-20': 60}),
    );
    final coverStore = MemoryImageStore();
    final covers = CoverRepository(coverStore);
    const pic = '00000000-0000-4000-8000-0000000000c1';
    final picture = fakeImage(720, 360, format: 'jpeg');
    await covers.restore(pic, picture);
    await settings.setLibrary(
      const Library().withCover(notebook.id, const CoverLook(pictureId: pic)),
    );

    final backup = jsonDecode(
      jsonEncode(await settings.userSettings(covers: covers)),
    ) as Map<String, Object?>;

    // Another phone, with more focus logged on the 20th and no notebook.
    final otherDb = AppDatabase(NativeDatabase.memory());
    addTearDown(otherDb.close);
    final other = SettingsRepository(otherDb);
    await other.changeStudyTimer(
      (timer) => timer.withFocusLog({'2026-12-20': 900}),
    );
    final otherCovers = CoverRepository(MemoryImageStore());
    await other.restoreUserSettings(backup, covers: otherCovers);

    final items = await PlannerRepository(otherDb).items();
    expect(items.single.title, 'Exam');
    expect(items.single.notebookId, isNull);
    final timer = await other.watchStudyTimer().first;
    expect(timer.focusLog, {'2026-12-19': 600, '2026-12-20': 900});
    expect(await otherCovers.read(pic), picture);
    expect((await other.library()).coverOf(notebook.id).pictureId, pic);
  });

  test('backups carry the kinds of entry the user made', () async {
    final planner = PlannerRepository(db);
    final org = await planner.saveKind(
      const PlanKind(id: '', label: 'Org meeting', color: 0xFF00796B),
    );
    await planner.saveKind(PlanKind.exam.copyWith(label: 'Long test'));
    await planner.add(
      PlanItem(
        id: '',
        title: 'Officers',
        kind: org,
        startsAt: DateTime.utc(2026, 12, 22, 9),
        createdAt: DateTime.utc(2026),
        updatedAt: DateTime.utc(2026),
      ),
    );
    final backup = jsonDecode(
      jsonEncode(await settings.userSettings()),
    ) as Map<String, Object?>;

    // Another phone, where Exam was renamed differently.
    final otherDb = AppDatabase(NativeDatabase.memory());
    addTearDown(otherDb.close);
    final otherPlanner = PlannerRepository(otherDb);
    await otherPlanner.saveKind(PlanKind.exam.copyWith(label: 'Quiz'));
    await SettingsRepository(otherDb).restoreUserSettings(backup);

    final kinds = await otherPlanner.kinds();
    expect(kinds.firstWhere((kind) => kind == PlanKind.exam).label, 'Quiz');
    expect(kinds.last.label, 'Org meeting');
    final item = (await otherPlanner.items()).single;
    expect(item.kind.label, 'Org meeting');
    expect(item.kind.color, 0xFF00796B);
  });

  test('backups carry how reminders come', () async {
    expect(await settings.reminderPreferences(), const ReminderPreferences());
    expect(await settings.hasReminderPreferences(), isFalse);
    const wanted = ReminderPreferences(ring: false, ringInClass: true);
    await settings.setReminderPreferences(wanted);
    expect(await settings.hasReminderPreferences(), isTrue);
    expect(await settings.watchReminderPreferences().first, wanted);
    final backup = jsonDecode(
      jsonEncode(await settings.userSettings()),
    ) as Map<String, Object?>;

    final otherDb = AppDatabase(NativeDatabase.memory());
    addTearDown(otherDb.close);
    final other = SettingsRepository(otherDb);
    await other.restoreUserSettings(backup);
    expect(await other.reminderPreferences(), wanted);
    // A damaged one brings the usual.
    await other.restoreUserSettings({'reminders': 'loud'});
    expect(await other.reminderPreferences(), const ReminderPreferences());
  });

  test('backups carry the reminder of due flashcards', () async {
    expect(await settings.flashcardReminder(), isNull);
    expect(
      (await settings.userSettings()).keys,
      isNot(contains('flashcard_reminder')),
    );
    const wanted = FlashcardReminder(on: true, minute: 390, weekdays: {1, 3});
    await settings.setFlashcardReminder(wanted);
    final backup = jsonDecode(
      jsonEncode(await settings.userSettings()),
    ) as Map<String, Object?>;

    final otherDb = AppDatabase(NativeDatabase.memory());
    addTearDown(otherDb.close);
    final other = SettingsRepository(otherDb);
    await other.restoreUserSettings(backup);
    expect(await other.flashcardReminder(), wanted);
    // A damaged one is off.
    await other.restoreUserSettings({'flashcard_reminder': 'now'});
    expect(await other.flashcardReminder(), const FlashcardReminder());
    // One without it leaves what's here.
    await other.restoreUserSettings(backup);
    await other.restoreUserSettings({'reminders': const <String, Object?>{}});
    expect(await other.flashcardReminder(), wanted);
  });

  test('says when the reminder of due flashcards changes, or whether any '
      'is ever due', () async {
    final seen = <FlashcardReminder?>[];
    final listening = settings.watchFlashcardReminder().listen(seen.add);
    addTearDown(listening.cancel);
    final spaced = <bool>[];
    final alsoListening = settings.watchSpacedReview().listen(spaced.add);
    addTearDown(alsoListening.cancel);
    await pumpEventQueue();
    expect(seen, [null]);
    expect(spaced, [true]);

    const on = FlashcardReminder(on: true);
    await settings.setFlashcardReminder(on);
    await pumpEventQueue();
    expect(seen, [null, on]);

    await settings.setSpacedReview(false);
    await pumpEventQueue();
    expect(seen, [null, on, on]);
    expect(spaced, [true, false]);

    // Something else entirely.
    await settings.setReminderPreferences(
      const ReminderPreferences(ring: false),
    );
    await pumpEventQueue();
    expect(seen, hasLength(3));
    expect(spaced, hasLength(2));
  });

  test('backups carry subjects and the time studied on each', () async {
    await SubjectRepository(db)
        .save(const Subject(id: '', name: 'Math', color: 0xFF1E5BD8));
    final math = (await SubjectRepository(db).subjects()).single;
    await settings.changeStudyTimer(
      (timer) => timer.withSubjectLog({
        '2026-12-21': {math.id: 600},
        '2026-12-22': {math.id: 300},
      }),
    );
    final backup = jsonDecode(
      jsonEncode(await settings.userSettings()),
    ) as Map<String, Object?>;

    final otherDb = AppDatabase(NativeDatabase.memory());
    addTearDown(otherDb.close);
    final other = SettingsRepository(otherDb);
    await other.changeStudyTimer(
      (timer) => timer.withSubjectLog({
        '2026-12-22': {math.id: 900, 'bio': 60},
      }),
    );
    await other.restoreUserSettings(backup);

    expect((await SubjectRepository(otherDb).subjects()).single.name, 'Math');
    final timer = await other.watchStudyTimer().first;
    expect(timer.subjectLog, {
      '2026-12-21': {math.id: 600},
      '2026-12-22': {math.id: 900, 'bio': 60},
    });
  });

  test('backups carry class schedules and their planner entries', () async {
    final schedules = ScheduleRepository(db);
    final saved = await schedules.save(
      const ClassSchedule(
        id: '',
        title: 'First semester',
        classes: [
          ScheduleClass(
            id: '',
            name: 'Math',
            meetings: [
              ClassMeeting(weekdays: {1, 4}, start: 450, end: 540),
            ],
          ),
        ],
        look: ScheduleLook(size: ScheduleSize.square, note: 'You can do this!'),
      ),
    );
    await schedules.addToPlanner(
      saved,
      firstDay: DateTime(2027, 1, 4),
      lastDay: DateTime(2027, 5, 28),
    );
    final backup = jsonDecode(
      jsonEncode(await settings.userSettings()),
    ) as Map<String, Object?>;

    final otherDb = AppDatabase(NativeDatabase.memory());
    addTearDown(otherDb.close);
    await SettingsRepository(otherDb).restoreUserSettings(backup);

    final restored = (await ScheduleRepository(otherDb).schedules()).single;
    expect(restored.title, 'First semester');
    expect(restored.classes.single.name, 'Math');
    expect(restored.look, saved.look);
    // Taking them out of the planner there still finds its entries.
    expect(restored.isInPlanner, isTrue);
    final otherPlanner = PlannerRepository(otherDb);
    expect(
      (await otherPlanner.items()).map((item) => item.id),
      unorderedEquals(restored.plannerItemIds),
    );
    await ScheduleRepository(otherDb).removeFromPlanner(restored);
    expect(await otherPlanner.items(), isEmpty);
  });

  test('a backup holds as many cover photos as can be read back', () async {
    final store = MemoryImageStore();
    final covers = CoverRepository(store);
    var library = const Library();
    // Each as big as a photo gets, which only noise does.
    for (var i = 0; i < 12; i++) {
      final id = hostileId(i);
      await store.write(id, ImageFormat.jpeg, Uint8List(3 << 20));
      library = library.withCover('notebook $i', CoverLook(pictureId: id));
    }
    await settings.setLibrary(library);
    final backup = await settings.userSettings(covers: covers);
    final pictures = backup['cover_pictures']! as Map<String, Object?>;
    expect(pictures, hasLength(7));
    expect(
      jsonEncode(pictures).length,
      lessThan(SettingsRepository.mostPictures + 1000),
    );
    // Which covers there are is kept all the same.
    expect(Library.fromJson(backup['library']).covers, hasLength(12));
  });

  test("backups carry the user's designs and the photos behind "
      'schedules', () async {
    final photo = img.encodeJpg(img.Image(width: 20, height: 40));
    const photoId = '01936f1e-0000-7000-8000-000000000001';
    final store = MemoryImageStore();
    final photos = SchedulePhotoRepository(store);
    await photos.restore(photoId, photo);
    final schedules = ScheduleRepository(db);
    await schedules.save(
      const ClassSchedule(
        id: '',
        look: ScheduleLook(
          photo: SchedulePhoto(photoId, place: PicturePlace(y: 0.5)),
        ),
      ),
    );
    final design = scheduleDesignOf('candy')!.copyWith(tilt: 2);
    final own = await schedules.addDesign('My candy', design);
    final backup = jsonDecode(
      jsonEncode(await settings.userSettings(schedulePhotos: photos)),
    ) as Map<String, Object?>;

    final otherDb = AppDatabase(NativeDatabase.memory());
    addTearDown(otherDb.close);
    final otherStore = MemoryImageStore();
    await SettingsRepository(otherDb).restoreUserSettings(
      backup,
      schedulePhotos: SchedulePhotoRepository(otherStore),
    );
    final other = ScheduleRepository(otherDb);
    expect(
      (await other.schedules()).single.look.photo,
      const SchedulePhoto(photoId, place: PicturePlace(y: 0.5)),
    );
    expect(otherStore.files.values.single, photo);
    expect(await other.designs(), [own]);

    // One that's gone doesn't keep the rest from being backed up.
    store.files.clear();
    final without = await settings.userSettings(schedulePhotos: photos);
    expect(without['schedule_photos'], isEmpty);
    expect(without['schedule_designs'], hasLength(1));
  });

  test('friends see the subject unless the user says not to', () async {
    expect(await settings.shareSubject(), isTrue);
    await settings.setShareSubject(false);
    expect(await settings.shareSubject(), isFalse);
  });
}
