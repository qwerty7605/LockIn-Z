import 'dart:async';
import 'dart:convert';

import 'package:drift/drift.dart' show OrderingTerm;
import 'package:flutter/foundation.dart';

import '../../domain/models/app_lock.dart';
import '../../domain/models/app_look.dart';
import '../../domain/models/ai_usage.dart';
import '../../domain/models/color_preferences.dart';
import '../../domain/models/flashcard_reminder.dart';
import '../../domain/models/guide_part.dart';
import '../../domain/models/holiday_settings.dart';
import '../../domain/models/library.dart';
import '../../domain/models/notebook_start.dart';
import '../../domain/models/outside_values.dart';
import '../../domain/models/page_look.dart';
import '../../domain/models/practice_state.dart';
import '../../domain/models/reading_preferences.dart';
import '../../domain/models/reminder_preferences.dart';
import '../../domain/models/search_engine.dart';
import '../../domain/models/side_by_side.dart';
import '../../domain/models/study_stats.dart';
import '../../domain/models/study_timer.dart';
import '../../domain/models/text_preferences.dart';
import '../../domain/models/tool_bars.dart';
import '../../domain/models/tool_preferences.dart';
import '../../domain/models/window_place.dart';
import '../../domain/models/zoom_box.dart';
import '../database/app_database.dart';
import 'cover_repository.dart';
import 'planner_repository.dart';
import '../services/phone_region.dart';
import 'page_design_repository.dart';
import 'schedule_photo_repository.dart';
import 'schedule_repository.dart';
import 'small_picture_repository.dart';
import 'subject_repository.dart';

/// A change of what every open notebook writes with, made in one of them:
/// the tools, colors, text or tool bar as [value] has them now, or [penFound].
/// [by] is what made it, so it can leave its own changes alone.
typedef WritingChange = ({Object by, Object value});

/// A [WritingChange]'s value when a pen was used for the first time.
const penFound = #penFound;

/// Reads and writes app settings, stored as JSON values by key.
class SettingsRepository {
  SettingsRepository(this._db);

  final AppDatabase _db;

  static const _drawWithFinger = 'draw_with_finger';
  static const _penDetected = 'pen_detected';
  static const _askedForPermissions = 'asked_for_permissions';
  static const _askedAboutDrive = 'asked_about_drive';
  static const _practice = 'practice_notebook';
  static const _guide = 'guide';
  static const _spacedReview = 'spaced_review';
  static const _reading = 'reading_aloud';
  static const _flashcardReminder = 'flashcard_reminder';
  static const _tools = 'tools';
  static const _colors = 'colors';
  static const _toolBar = 'tool_bar';
  static const _zoomBox = 'zoom_box';
  static const _sideBySide = 'side_by_side';
  static const _calculatorWindow = 'calculator_window';
  static const _webSearchWindow = 'web_search_window';
  static const _webSearchFloats = 'web_search_floats';
  static const _text = 'text';
  static const _searchEngine = 'search_engine';
  static const _aiUsage = 'ai_usage';
  static const _library = 'library';
  static const _studyTimer = 'study_timer';
  static const _friendsAccount = 'friends_account';
  static const _studyPlan = 'study_plan';
  static const _plansPreview = 'plans_preview';
  static const _twoPages = 'two_pages';
  static const _shareSubject = 'share_subject';
  static const _look = 'app_look';
  static const _photoNotebook = 'photo_notebook';
  static const _pageLooks = 'page_looks';
  static const _reminders = 'reminders';
  static const _firstDay = 'first_day';

  // Only in backups, from other places.
  static const _studyTime = 'study_time';
  static const _planner = 'planner';
  static const _planKinds = PlannerRepository.kindsKey;
  static const _holidays = PlannerRepository.holidaysKey;
  static const _subjects = SubjectRepository.key;
  static const _schedules = ScheduleRepository.key;
  static const _scheduleDesigns = ScheduleRepository.designsKey;
  static const _coverPictures = 'cover_pictures';
  static const _schedulePhotos = 'schedule_photos';
  static const _notebookStart = 'new_notebooks';
  static const _appLock = 'app_lock';

  /// The day the user first opened the app, on this device or on one whose
  /// backup was brought back here. It tells who was there before something in
  /// the app changes for newcomers. Only the user has it, here and in their own
  /// backups: it's never sent anywhere else.
  Future<DateTime?> firstDay() async => _dayOf(await _read(_firstDay));

  /// Keeps the day of [time] as the [firstDay], unless an earlier one is known.
  Future<void> noteFirstDay(DateTime time) => _db.transaction(() async {
    final day = DateTime(time.year, time.month, time.day);
    final known = await firstDay();
    if (known != null && !day.isBefore(known)) return;
    await _write(_firstDay, StudyStats.dayKey(day));
  });

  /// The day written as [json], such as "2027-01-15"; null if it's none.
  static DateTime? _dayOf(Object? json) {
    final written = json is String ? DateTime.tryParse(json) : null;
    if (written == null) return null;
    final day = safeTime(written);
    return DateTime(day.year, day.month, day.day);
  }

  /// Whether fingers draw. Turns off by itself the first time a pen is used.
  Future<bool> drawWithFinger() async =>
      (await _read(_drawWithFinger)) as bool? ?? true;

  Future<void> setDrawWithFinger(bool value) => _write(_drawWithFinger, value);

  /// The notebook a photo is being taken for, while the camera is open.
  Future<String?> photoNotebook() async =>
      (await _read(_photoNotebook)) as String?;

  Future<void> setPhotoNotebook(String? notebookId) =>
      _write(_photoNotebook, notebookId);

  /// The looks picked last for photographed pages.
  Future<PageLooks> pageLooks() async =>
      PageLooks.fromJson(await _read(_pageLooks));

  Future<void> setPageLooks(PageLooks value) =>
      _write(_pageLooks, value.toJson());

  /// Whether the user has the app locked. It isn't in backups: this phone
  /// may have a fingerprint, and the next one no lock at all.
  Future<AppLock> appLock() async => AppLock.fromJson(await _read(_appLock));

  Future<void> setAppLock(AppLock value) => _write(_appLock, value.toJson());

  /// How the user wants to be reminded of what's in the planner. Emits
  /// again when it changes.
  Stream<ReminderPreferences> watchReminderPreferences() =>
      (_db.select(_db.settings)..where((s) => s.key.equals(_reminders)))
          .watchSingleOrNull()
          .map(
            (row) => ReminderPreferences.fromJson(
              row == null ? null : jsonDecode(row.value),
            ),
          )
          .distinct();

  Future<ReminderPreferences> reminderPreferences() async =>
      ReminderPreferences.fromJson(await _read(_reminders));

  Future<void> setReminderPreferences(ReminderPreferences value) =>
      _write(_reminders, value.toJson());

  /// Whether those were ever kept, which the first start of an app that has
  /// them does.
  Future<bool> hasReminderPreferences() async =>
      await _read(_reminders) != null;

  /// Whether friends see which subject the user is studying.
  Future<bool> shareSubject() async =>
      (await _read(_shareSubject)) as bool? ?? true;

  Future<void> setShareSubject(bool value) => _write(_shareSubject, value);

  /// Whether flashcard reviews are rated, so each card comes back just
  /// before it'd be forgotten. Off, the cards are simply flipped through.
  Future<bool> spacedReview() async =>
      (await _read(_spacedReview)) as bool? ?? true;

  Future<void> setSpacedReview(bool value) => _write(_spacedReview, value);

  /// How the phone reads aloud.
  Future<ReadingPreferences> readingPreferences() async =>
      ReadingPreferences.fromJson(await _read(_reading));

  Future<void> setReadingPreferences(ReadingPreferences value) =>
      _write(_reading, value.toJson());

  /// The same as [spacedReview], and again when it changes.
  Stream<bool> watchSpacedReview() =>
      (_db.select(_db.settings)..where((s) => s.key.equals(_spacedReview)))
          .watchSingleOrNull()
          .map((row) => row == null || jsonDecode(row.value) == true)
          .distinct();

  /// Whether to be reminded of due flashcards, and when; null if the user
  /// never said.
  Future<FlashcardReminder?> flashcardReminder() async =>
      switch (await _read(_flashcardReminder)) {
        null => null,
        final json => FlashcardReminder.fromJson(json),
      };

  /// The same, and again when it changes, or when [spacedReview] does:
  /// without it, no flashcard is ever due.
  Stream<FlashcardReminder?> watchFlashcardReminder() =>
      (_db.select(_db.settings)
            ..where(
              (s) => s.key.isIn(const [_flashcardReminder, _spacedReview]),
            )
            ..orderBy([(s) => OrderingTerm.asc(s.key)]))
          .watch()
          .distinct(listEquals)
          .map(
            (rows) => switch (rows
                .where((row) => row.key == _flashcardReminder)
                .firstOrNull) {
              null => null,
              final row => FlashcardReminder.fromJson(jsonDecode(row.value)),
            },
          );

  Future<void> setFlashcardReminder(FlashcardReminder value) =>
      _write(_flashcardReminder, value.toJson());

  /// Whether the notebook [notebookId] shows two pages side by side on a
  /// wide screen; null if the user hasn't said.
  Future<bool?> twoPages(String notebookId) async =>
      switch (await _read(_twoPages)) {
        final Map<String, Object?> chosen => chosen[notebookId] as bool?,
        _ => null,
      };

  Future<void> setTwoPages(String notebookId, bool value) async {
    final chosen = switch (await _read(_twoPages)) {
      final Map<String, Object?> chosen => {...chosen},
      _ => <String, Object?>{},
    };
    chosen[notebookId] = value;
    await _write(_twoPages, chosen);
  }

  /// Whether a pen has ever been used on this device.
  Future<bool> penDetected() async =>
      (await _read(_penDetected)) as bool? ?? false;

  Future<void> setPenDetected() => _write(_penDetected, true);

  /// Whether the user has been asked for what the app uses on their device.
  Future<bool> askedForPermissions() async =>
      (await _read(_askedForPermissions)) as bool? ?? false;

  Future<void> setAskedForPermissions() => _write(_askedForPermissions, true);

  /// Whether the user has been asked about backing up to Google Drive.
  Future<bool> askedAboutDrive() async =>
      (await _read(_askedAboutDrive)) as bool? ?? false;

  Future<void> setAskedAboutDrive() => _write(_askedAboutDrive, true);

  /// The notebook to try things in. It's for this device only, so backups
  /// don't have it.
  Future<PracticeState> practice() async =>
      PracticeState.fromJson(await _read(_practice));

  Future<void> setPractice(PracticeState value) =>
      _write(_practice, value.toJson());

  /// The parts of the guide that are still to be shown, and again after each
  /// change. They're for this device only, so backups don't have them.
  Stream<Set<GuidePart>> watchGuide() =>
      (_db.select(
        _db.settings,
      )..where((s) => s.key.equals(_guide))).watchSingleOrNull().map(
        (row) => _guideParts(row == null ? null : jsonDecode(row.value)),
      );

  /// Has the guide show, each part when its screen is there.
  Future<void> startGuide() => _setGuide(GuidePart.values);

  /// Has what's left of the guide not show.
  Future<void> endGuide() => _setGuide(const []);

  /// Whether to show [part] of the guide now. It doesn't show again after
  /// that, whatever happens.
  Future<bool> takeGuidePart(GuidePart part) => _db.transaction(() async {
    final parts = _guideParts(await _read(_guide));
    if (!parts.remove(part)) return false;
    await _setGuide(parts);
    return true;
  });

  Future<void> _setGuide(Iterable<GuidePart> parts) =>
      _write(_guide, [for (final part in parts) part.name]);

  static Set<GuidePart> _guideParts(Object? json) => {
    if (json is List<Object?>)
      for (final part in GuidePart.values)
        if (json.contains(part.name)) part,
  };

  /// The picked tool and the size and color of each tool.
  Future<ToolPreferences> toolPreferences() async =>
      ToolPreferences.fromJson(await _read(_tools));

  Future<void> setToolPreferences(ToolPreferences value) =>
      _write(_tools, value.toJson());

  /// Recent and favorite colors.
  Future<ColorPreferences> colorPreferences() async =>
      ColorPreferences.fromJson(await _read(_colors));

  Future<void> setColorPreferences(ColorPreferences value) =>
      _write(_colors, value.toJson());

  /// The language handwriting is read in, the phone's until the user picks
  /// another, and the font new text gets.
  Future<TextPreferences> textPreferences() async => TextPreferences.fromJson(
    await _read(_text) ?? {'language': const PhoneRegion().handwritingLanguage},
  );

  Future<void> setTextPreferences(TextPreferences value) =>
      _write(_text, value.toJson());

  /// Where the tool bars are, and what's on them.
  Future<ToolBars> toolBars() async => ToolBars.fromJson(await _read(_toolBar));

  Future<void> setToolBars(ToolBars value) => _write(_toolBar, value.toJson());

  /// How the zoom box is set up. It suits this screen, so like the tool bar
  /// it isn't in backups.
  Future<ZoomBoxSettings> zoomBox() async =>
      ZoomBoxSettings.fromJson(await _read(_zoomBox));

  Future<void> setZoomBox(ZoomBoxSettings value) =>
      _write(_zoomBox, value.toJson());

  /// How two notebooks open at once share the screen. It isn't in backups
  /// either.
  Future<SideBySideSettings> sideBySide() async =>
      SideBySideSettings.fromJson(await _read(_sideBySide));

  Future<void> setSideBySide(SideBySideSettings value) =>
      _write(_sideBySide, value.toJson());

  /// Where the calculator floats; [or] until the user moves it. It suits this
  /// screen, so it isn't in backups.
  Future<WindowPlace> calculatorWindow(WindowPlace or) async =>
      WindowPlace.fromJson(await _read(_calculatorWindow), or: or);

  Future<void> setCalculatorWindow(WindowPlace value) =>
      _write(_calculatorWindow, value.toJson());

  /// Where web search floats, when it does; [or] until the user moves it. Not
  /// in backups either.
  Future<WindowPlace> webSearchWindow(WindowPlace or) async =>
      WindowPlace.fromJson(await _read(_webSearchWindow), or: or);

  Future<void> setWebSearchWindow(WindowPlace value) =>
      _write(_webSearchWindow, value.toJson());

  /// Whether web search floats over the pages, rather than open beside them
  /// or over the whole screen.
  Future<bool> webSearchFloats() async =>
      (await _read(_webSearchFloats)) == true;

  Future<void> setWebSearchFloats(bool value) =>
      _write(_webSearchFloats, value);

  /// What an open notebook changed of what all of them write with, for one
  /// open beside it: at once, not when it's saved.
  Stream<WritingChange> get writingChanges => _writingChanges.stream;
  final _writingChanges = StreamController<WritingChange>.broadcast();

  /// Tells an open notebook's [change] to the others.
  void tellWritingChange(WritingChange change) => _writingChanges.add(change);

  /// How new notebooks' pages start: the paper, size and way up picked
  /// for the last one.
  Future<NotebookStart> notebookStart() async =>
      NotebookStart.fromJson(await _read(_notebookStart));

  Future<void> setNotebookStart(NotebookStart value) =>
      _write(_notebookStart, value.toJson());

  /// The app's main color, light or dark, and word size, emitted again
  /// after each change.
  Stream<AppLook> watchAppLook() =>
      (_db.select(
        _db.settings,
      )..where((s) => s.key.equals(_look))).watchSingleOrNull().map(
        (row) => AppLook.fromJson(row == null ? null : jsonDecode(row.value)),
      );

  Future<AppLook> appLook() async => AppLook.fromJson(await _read(_look));

  Future<void> setAppLook(AppLook value) => _write(_look, value.toJson());

  /// The website web search searches with.
  Future<SearchEngine> searchEngine() async =>
      SearchEngine.named(await _read(_searchEngine));

  Future<void> setSearchEngine(SearchEngine value) =>
      _write(_searchEngine, value.name);

  /// How much the study tools have used the AI on this phone.
  Future<AiUsage> aiUsage() async => AiUsage.fromJson(await _read(_aiUsage));

  Future<void> setAiUsage(AiUsage usage) => _write(_aiUsage, usage.toJson());

  /// The folders and how notebooks are kept in them.
  Future<Library> library() async => Library.fromJson(await _read(_library));

  /// The same, emitted again after each change.
  Stream<Library> watchLibrary() =>
      (_db.select(
        _db.settings,
      )..where((s) => s.key.equals(_library))).watchSingleOrNull().map(
        (row) => Library.fromJson(row == null ? null : jsonDecode(row.value)),
      );

  Future<void> setLibrary(Library value) => _write(_library, value.toJson());

  /// The study timer, emitted again after each change.
  Stream<StudyTimer> watchStudyTimer() =>
      (_db.select(
        _db.settings,
      )..where((s) => s.key.equals(_studyTimer))).watchSingleOrNull().map(
        (row) =>
            StudyTimer.fromJson(row == null ? null : jsonDecode(row.value)),
      );

  /// Changes the study timer as [change] says, one change at a time, and
  /// returns the timer before and after.
  Future<({StudyTimer before, StudyTimer after})> changeStudyTimer(
    StudyTimer Function(StudyTimer timer) change,
  ) => _db.transaction(() async {
    final before = StudyTimer.fromJson(await _read(_studyTimer));
    final after = change(before);
    await _write(_studyTimer, after.toJson());
    return (before: before, after: after);
  });

  /// This device's name on study with friends, with its token: never in
  /// backups, as the token is the key to it.
  Future<Map<String, Object?>?> friendsAccount() async =>
      switch (await _read(_friendsAccount)) {
        final Map<String, Object?> account => account,
        _ => null,
      };

  Future<void> setFriendsAccount(Map<String, Object?>? account) =>
      _write(_friendsAccount, account);

  /// The user's plan for the study tools, as PlanRepository keeps it, with
  /// its pass: never in backups, as the pass is the key to it.
  Future<Map<String, Object?>?> studyPlan() async =>
      switch (await _read(_studyPlan)) {
        final Map<String, Object?> plan => plan,
        _ => null,
      };

  Future<void> setStudyPlan(Map<String, Object?> plan) =>
      _write(_studyPlan, plan);

  /// The pretend plans of a preview (see PlansPreview).
  Future<Map<String, Object?>?> plansPreview() async =>
      switch (await _read(_plansPreview)) {
        final Map<String, Object?> preview => preview,
        _ => null,
      };

  Future<void> setPlansPreview(Map<String, Object?> preview) =>
      _write(_plansPreview, preview);

  /// Reads the settings again wherever they're watched, as the timer
  /// widget's button may have changed the study timer while the app was
  /// away.
  void reread() => _db.markTablesUpdated([_db.settings]);

  /// The settings that belong to the user rather than to this device, for
  /// backups: the tools, colors, language and font, the app's look, the
  /// website web search uses, how new notebooks start, page designs, the
  /// folders, labels and covers, class schedules, the planner, the focus time
  /// logged, and the [firstDay]. The pictures on covers and behind schedules
  /// come along when [covers] and [schedulePhotos] are given. Finger drawing
  /// and where the tool bar is depend on the device.
  Future<Map<String, Object?>> userSettings({
    CoverRepository? covers,
    SchedulePhotoRepository? schedulePhotos,
  }) async {
    final library = await this.library();
    final schedules = ScheduleRepository(_db);
    final timer = StudyTimer.fromJson(await _read(_studyTimer));
    return {
      if (await firstDay() case final day?) _firstDay: StudyStats.dayKey(day),
      _tools: (await toolPreferences()).toJson(),
      _colors: (await colorPreferences()).toJson(),
      _text: (await textPreferences()).toJson(),
      _searchEngine: (await searchEngine()).name,
      _look: (await appLook()).toJson(),
      _pageLooks: (await pageLooks()).toJson(),
      _reading: (await readingPreferences()).toJson(),
      _reminders: (await reminderPreferences()).toJson(),
      if (await flashcardReminder() case final reminder?)
        _flashcardReminder: reminder.toJson(),
      _notebookStart: (await notebookStart()).toJson(),
      _library: library.toJson(),
      _studyTime: {'focusLog': timer.focusLog, 'subjectLog': timer.subjectLog},
      _subjects: await SubjectRepository(_db).toJson(),
      _schedules: await schedules.toJson(),
      _scheduleDesigns: await schedules.designsToJson(),
      PageDesignRepository.listKey: await PageDesignRepository(_db).toJson(),
      _planner: await PlannerRepository(_db).toJson(),
      _planKinds: await PlannerRepository(_db).kindsToJson(),
      _holidays: (await PlannerRepository(_db).holidays()).toJson(),
      if (covers != null)
        _coverPictures: await _picturesIn(covers, {
          for (final look in library.covers.values) ?look.pictureId,
        }),
      if (schedulePhotos != null)
        _schedulePhotos: await _picturesIn(schedulePhotos, {
          for (final schedule in await schedules.schedules())
            ?schedule.look.photo?.id,
        }),
    };
  }

  /// The most the pictures on covers take in [userSettings], and those behind
  /// schedules too: over a hundred of them. With more, a backup's settings
  /// would be too big to read back, and the planner and folders in them would
  /// be lost with the pictures.
  static const mostPictures = 28 << 20;

  /// The pictures [ids] that [pictures] keeps, in base64, by ID; without
  /// those that would take more than [mostPictures] together.
  static Future<Map<String, String>> _picturesIn(
    SmallPictureRepository pictures,
    Set<String> ids,
  ) async {
    final texts = <String, String>{};
    var room = mostPictures;
    for (final id in ids) {
      final bytes = await pictures.read(id);
      if (bytes == null) continue;
      final text = base64Encode(bytes);
      if (text.length > room) continue;
      room -= text.length;
      texts[id] = text;
    }
    return texts;
  }

  /// Keeps the pictures in a backup's [json], made by [_picturesIn].
  static Future<void> _restorePictures(
    SmallPictureRepository? pictures,
    Object? json,
  ) async {
    if (pictures == null || json is! Map<String, Object?>) return;
    for (final MapEntry(:key, :value) in json.entries) {
      if (value is! String) continue;
      try {
        await pictures.restore(key, base64Decode(value));
      } on FormatException {
        continue;
      }
    }
  }

  /// Restores [backedUp] from [userSettings] in a backup. Leaves out
  /// anything else, and keeps what's usable of damaged values.
  Future<void> restoreUserSettings(
    Map<String, Object?> backedUp, {
    CoverRepository? covers,
    SchedulePhotoRepository? schedulePhotos,
  }) async {
    final settings = safeJson(backedUp)! as Map<String, Object?>;
    if (_dayOf(settings[_firstDay]) case final day?) await noteFirstDay(day);
    if (settings.containsKey(_tools)) {
      await setToolPreferences(ToolPreferences.fromJson(settings[_tools]));
    }
    if (settings.containsKey(_colors)) {
      await setColorPreferences(ColorPreferences.fromJson(settings[_colors]));
    }
    if (settings.containsKey(_text)) {
      await setTextPreferences(TextPreferences.fromJson(settings[_text]));
    }
    if (settings.containsKey(_searchEngine)) {
      await setSearchEngine(SearchEngine.named(settings[_searchEngine]));
    }
    if (settings.containsKey(PageDesignRepository.listKey)) {
      await PageDesignRepository(_db)
          .restore(settings[PageDesignRepository.listKey]);
    }
    if (settings.containsKey(_notebookStart)) {
      await setNotebookStart(NotebookStart.fromJson(settings[_notebookStart]));
    }
    if (settings.containsKey(_look)) {
      await setAppLook(AppLook.fromJson(settings[_look]));
    }
    if (settings.containsKey(_pageLooks)) {
      await setPageLooks(PageLooks.fromJson(settings[_pageLooks]));
    }
    if (settings.containsKey(_reading)) {
      await setReadingPreferences(
        ReadingPreferences.fromJson(settings[_reading]),
      );
    }
    if (settings.containsKey(_reminders)) {
      await setReminderPreferences(
        ReminderPreferences.fromJson(settings[_reminders]),
      );
    }
    if (settings.containsKey(_flashcardReminder)) {
      await setFlashcardReminder(
        FlashcardReminder.fromJson(settings[_flashcardReminder]),
      );
    }
    // Folders made here since stay, beside those from the backup.
    if (settings.containsKey(_library)) {
      await setLibrary(
        (await library()).mergedWith(Library.fromJson(settings[_library])),
      );
    }
    // Each day keeps the most focus logged here or in the backup.
    if (settings[_studyTime] case {
      'focusLog': final Map<String, Object?> log,
    }) {
      await changeStudyTimer(
        (timer) => timer.withFocusLog({
          ...timer.focusLog,
          for (final MapEntry(:key, :value) in log.entries)
            if (value is int && value > (timer.focusLog[key] ?? 0)) key: value,
        }),
      );
    }
    // Each subject on each day keeps the most logged here or in the backup.
    if (settings[_studyTime] case {'subjectLog': final Object log}) {
      final restored = StudyTimer.subjectLogFromJson(log);
      await changeStudyTimer(
        (timer) => timer.withSubjectLog({
          ...timer.subjectLog,
          for (final MapEntry(key: day, value: subjects) in restored.entries)
            day: {
              ...?timer.subjectLog[day],
              for (final MapEntry(key: id, value: seconds) in subjects.entries)
                if (seconds > (timer.subjectLog[day]?[id] ?? 0)) id: seconds,
            },
        }),
      );
    }
    if (settings.containsKey(_subjects)) {
      await SubjectRepository(_db).restore(settings[_subjects]);
    }
    if (settings.containsKey(_schedules)) {
      await ScheduleRepository(_db).restore(settings[_schedules]);
    }
    if (settings.containsKey(_scheduleDesigns)) {
      await ScheduleRepository(_db).restoreDesigns(settings[_scheduleDesigns]);
    }
    if (settings.containsKey(_planKinds)) {
      await PlannerRepository(_db).restoreKinds(settings[_planKinds]);
    }
    if (settings.containsKey(_holidays)) {
      await PlannerRepository(_db)
          .saveHolidays(HolidaySettings.fromJson(settings[_holidays]));
    }
    if (settings.containsKey(_planner)) {
      await PlannerRepository(_db).restore(settings[_planner]);
    }
    await _restorePictures(covers, settings[_coverPictures]);
    await _restorePictures(schedulePhotos, settings[_schedulePhotos]);
  }

  Future<Object?> _read(String key) async {
    final row = await (_db.select(
      _db.settings,
    )..where((s) => s.key.equals(key))).getSingleOrNull();
    return row == null ? null : jsonDecode(row.value);
  }

  Future<void> _write(String key, Object? value) => _db
      .into(_db.settings)
      .insertOnConflictUpdate(SettingRow(key: key, value: jsonEncode(value)));
}
