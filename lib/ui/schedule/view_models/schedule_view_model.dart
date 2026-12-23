import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show listEquals;
import 'package:material_ui/material_ui.dart';

import '../../../data/repositories/planner_repository.dart';
import '../../../data/repositories/reminder_repository.dart';
import '../../../data/repositories/schedule_repository.dart';
import '../../../data/services/photo_picker.dart';
import '../../../data/services/picture_gallery.dart';
import '../../../domain/models/class_schedule.dart';
import '../../../domain/models/plan_item.dart';
import '../../../domain/models/schedule_reading.dart';

/// Colors given to classes in turn, each easy to tell from the last.
const scheduleColors = [
  0xFF1E5BD8, 0xFFD32F2F, 0xFF2E7D32, 0xFFF57C00, 0xFF7B1FA2, 0xFF0097A7, //
  0xFFC2185B, 0xFFFBC02D, 0xFF5D4037, 0xFF303F9F, 0xFF689F38, 0xFF0288D1,
  0xFFE64A19, 0xFF00796B, 0xFF512DA8, 0xFF546E7A,
];

/// Where a study load's photo comes from.
/// How many classes were read, and how many of them were new.
typedef Found = ({int found, int added});

enum PhotoSource { camera, gallery }

/// The class schedule maker: reading a study load, checking its classes,
/// the picture's look, and putting the classes in the planner.
class ScheduleViewModel extends ChangeNotifier {
  ScheduleViewModel({
    required this._scheduleRepository,
    required this._plannerRepository,
    required this._reminderRepository,
    this._photoPicker,
    this._gallery = const PictureGallery(),
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now {
    unawaited(_load());
  }

  /// Loads the schedules once: from then on this keeps its own copy up to
  /// date, as nothing else changes them while it's open. (Watching the
  /// database could bring an older copy back for a moment after two quick
  /// saves.)
  Future<void> _load() async {
    try {
      final saved = await _scheduleRepository.schedules();
      _schedules = [
        // Any made while loading are newer.
        ..._schedules,
        for (final each in saved)
          if (!_schedules.any((made) => made.id == each.id)) each,
      ];
      _shownId ??= _schedules.firstOrNull?.id;
    } catch (error, stackTrace) {
      _report(error, stackTrace);
    }
    _isLoading = false;
    notifyListeners();
    await _checkExact();
  }

  final ScheduleRepository _scheduleRepository;
  final PlannerRepository _plannerRepository;
  final ReminderRepository _reminderRepository;
  PhotoPicker? _photoPicker;
  final PictureGallery _gallery;
  final DateTime Function() _clock;

  List<ClassSchedule> _schedules = const [];
  String? _shownId;
  bool _isLoading = true;
  bool _isBusy = false;
  bool _isDisposed = false;
  bool _canBeExact = true;

  /// Changes not yet saved, by schedule, so typing never waits.
  final _pending = <String, ClassSchedule>{};
  Timer? _saveTimer;

  bool get isLoading => _isLoading;

  /// Whether a photo is being read or the planner changed.
  bool get isBusy => _isBusy;

  List<ClassSchedule> get schedules => [
    for (final schedule in _schedules) _pending[schedule.id] ?? schedule,
  ];

  /// The schedule shown, if there's one.
  ClassSchedule? get schedule {
    final id = _shownId;
    if (id == null) return null;
    return _pending[id] ??
        _schedules.where((each) => each.id == id).firstOrNull;
  }

  /// Whether the schedule shown has reminders in the planner that may come
  /// late, as the phone doesn't allow exact times.
  bool get remindersLate {
    final schedule = this.schedule;
    return !_canBeExact &&
        schedule != null &&
        schedule.isInPlanner &&
        schedule.remindBefore != null;
  }

  /// Opens the phone's setting for reminders at the exact minute.
  Future<void> allowExactReminders() async {
    try {
      await _reminderRepository.askForExact();
    } catch (error, stackTrace) {
      _report(error, stackTrace);
    }
    // Sets the reminders again, now on the minute.
    await _syncReminders();
  }

  /// Classes missing a day or a time, to check.
  int get unfinished => [
    for (final each in schedule?.classes ?? const <ScheduleClass>[])
      if (each.meetings.isEmpty ||
          each.meetings.any((meeting) => !meeting.isComplete))
        each,
  ].length;

  void show(String id) {
    _flush();
    _shownId = id;
    notifyListeners();
  }

  /// Starts a new schedule, named after the term it's likely for.
  Future<ClassSchedule> create() async {
    _flush();
    final now = _clock();
    final term = now.month >= 6 && now.month <= 10
        ? 'First semester'
        : now.month >= 11 || now.month <= 3
        ? 'Second semester'
        : 'Summer';
    final year = now.month >= 6 ? now.year : now.year - 1;
    final created = await _scheduleRepository.save(
      ClassSchedule(id: '', title: '$term $year–${year + 1}'),
    );
    _shownId = created.id;
    if (!_schedules.any((each) => each.id == created.id)) {
      _schedules = [created, ..._schedules];
    }
    notifyListeners();
    return created;
  }

  /// Reads the classes in a study load's photo from [source] into the
  /// schedule shown, or a new one. Returns how many it found and how many
  /// of those weren't in the schedule yet, or null if no photo was taken.
  Future<Found?> readPhoto(PhotoSource source) async {
    final picker = _photoPicker ??= PhotoPicker();
    final path = switch (source) {
      PhotoSource.camera => await picker.takePhoto(),
      PhotoSource.gallery => await picker.choosePhoto(),
    };
    if (path == null) return null;
    try {
      return await _busy(
        () async => _addFound(await _scheduleRepository.readPhoto(path)),
      );
    } finally {
      // The app's copy of the photo isn't needed once it's read.
      await picker.forget(path).catchError(_report);
    }
  }

  /// Reads the classes in pasted [text] into the schedule shown, or a new
  /// one, like [readPhoto].
  Future<Found> readText(String text) => _addFound(readScheduleText(text));

  /// Adds the classes [found] that the schedule doesn't have yet, as when
  /// the same photo is read twice.
  Future<Found> _addFound(List<ScheduleClass> found) async {
    if (found.isEmpty) return (found: 0, added: 0);
    final schedule = this.schedule ?? await create();
    final fresh = [
      for (final each in found)
        if (!schedule.classes.any((had) => _same(had, each))) each,
    ];
    if (fresh.isEmpty) return (found: found.length, added: 0);
    final used = {for (final each in schedule.classes) each.color};
    final colors = [
      ...scheduleColors.where((color) => !used.contains(color)),
      ...scheduleColors,
    ];
    final added = [
      for (var i = 0; i < fresh.length; i++)
        fresh[i].copyWith(color: colors[i % colors.length]),
    ];
    final saved = await _scheduleRepository.save(
      schedule.copyWith(
        classes: [
          ...schedule.classes,
          ...added,
        ].take(ClassSchedule.maxClasses).toList(),
      ),
    );
    _pending.remove(saved.id);
    _replace(saved);
    return (found: found.length, added: fresh.length);
  }

  static bool _same(ScheduleClass a, ScheduleClass b) =>
      a.name.toLowerCase() == b.name.toLowerCase() &&
      a.code.toLowerCase() == b.code.toLowerCase() &&
      listEquals(a.meetings, b.meetings);

  /// A new, empty class for the schedule shown, not saved yet.
  ScheduleClass newClass() {
    final used = {for (final each in schedule?.classes ?? const []) each.color};
    return ScheduleClass(
      id: '',
      name: '',
      color: scheduleColors.firstWhere(
        (color) => !used.contains(color),
        orElse: () => scheduleColors.first,
      ),
      meetings: const [
        ClassMeeting(weekdays: {}, start: 8 * 60, end: 9 * 60 + 30),
      ],
    );
  }

  /// Saves [changed] in the schedule shown: a new class if its ID is
  /// empty.
  Future<void> saveClass(ScheduleClass changed) async {
    final schedule = this.schedule ?? await create();
    final classes = [...schedule.classes];
    final index = classes.indexWhere(
      (each) => each.id == changed.id && changed.id.isNotEmpty,
    );
    if (index < 0) {
      if (classes.length >= ClassSchedule.maxClasses) return;
      classes.add(changed);
    } else {
      classes[index] = changed;
    }
    final saved = await _scheduleRepository.save(
      schedule.copyWith(classes: classes),
    );
    _pending.remove(saved.id);
    _replace(saved);
  }

  Future<void> deleteClass(String id) async {
    final schedule = this.schedule;
    if (schedule == null) return;
    _change(
      schedule.copyWith(
        classes: [
          for (final each in schedule.classes)
            if (each.id != id) each,
        ],
      ),
    );
    _flush();
  }

  /// Moves the class at [from] to [to] in the list.
  void moveClass(int from, int to) {
    final schedule = this.schedule;
    if (schedule == null) return;
    final classes = [...schedule.classes];
    final moved = classes.removeAt(from);
    classes.insert(to.clamp(0, classes.length), moved);
    _change(schedule.copyWith(classes: classes));
  }

  void setTitle(String title) {
    final schedule = this.schedule;
    if (schedule == null) return;
    _change(schedule.copyWith(title: title));
  }

  void setLook(ScheduleLook look) {
    final schedule = this.schedule;
    if (schedule == null) return;
    _change(schedule.copyWith(look: look));
  }

  /// Deletes the schedule shown, and its classes in the planner.
  Future<void> deleteSchedule() async {
    final schedule = this.schedule;
    if (schedule == null) return;
    _saveTimer?.cancel();
    _pending.remove(schedule.id);
    await _busy(() => _scheduleRepository.delete(schedule.id));
    _schedules = [
      for (final each in _schedules)
        if (each.id != schedule.id) each,
    ];
    _shownId = _schedules.firstOrNull?.id;
    if (schedule.isInPlanner) await _syncReminders();
    notifyListeners();
  }

  /// Saves the PNG [picture] of the schedule to the phone's gallery.
  Future<void> savePicture(Uint8List picture) async {
    final title = (schedule?.title ?? '')
        .replaceAll(RegExp('[–—]'), '-')
        .replaceAll(RegExp(r'[^\p{L}\p{N}\s_-]', unicode: true), '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    String two(int number) => number.toString().padLeft(2, '0');
    final now = _clock();
    await _gallery.savePng(
      picture,
      // Without ".png", which the gallery adds.
      name:
          '${title.isEmpty ? 'Class schedule' : title} '
          '${now.year}-${two(now.month)}-${two(now.day)} '
          '${two(now.hour)}.${two(now.minute)}.${two(now.second)}',
    );
  }

  /// The first and last days of classes to suggest: from today to 17
  /// weeks on, about a semester; or those picked before.
  (DateTime, DateTime) get suggestedDays {
    final now = _clock();
    final today = DateTime(now.year, now.month, now.day);
    return (
      schedule?.firstDay ?? today,
      schedule?.lastDay ??
          DateTime(today.year, today.month, today.day + 17 * 7),
    );
  }

  /// Puts the schedule shown's classes in the planner, as classes every
  /// week from [firstDay] to [lastDay], reminding [remindBefore] each, like
  /// an alarm if [alarm] says so. Returns how many planner entries it made.
  Future<int> addToPlanner({
    required DateTime firstDay,
    required DateTime lastDay,
    Duration? remindBefore,
    bool alarm = false,
    bool makeSubjects = true,
  }) async {
    _flush();
    final schedule = this.schedule;
    if (schedule == null) return 0;
    if (remindBefore != null) {
      try {
        await _reminderRepository.askToNotify();
      } catch (error, stackTrace) {
        _report(error, stackTrace);
      }
    }
    final saved = await _busy(
      () => _scheduleRepository.addToPlanner(
        schedule,
        firstDay: firstDay,
        lastDay: lastDay,
        remindBefore: remindBefore,
        alarm: alarm,
        makeSubjects: makeSubjects,
      ),
    );
    _replace(saved);
    await _syncReminders();
    return saved.plannerItemIds.length;
  }

  /// Has an alarm ring before each class the schedule shown put in the
  /// planner, or takes the alarms back to reminders.
  Future<void> setAlarm(bool on) async {
    _flush();
    final schedule = this.schedule;
    if (schedule == null) return;
    try {
      final saved = await _scheduleRepository.setReminder(
        schedule,
        remindBefore:
            schedule.remindBefore ?? (on ? PlanItem.firstAlarmBefore : null),
        alarm: on,
      );
      _replace(saved);
    } catch (error, stackTrace) {
      _report(error, stackTrace);
      return;
    }
    await _syncReminders();
  }

  /// Puts the schedule shown in the planner again, after changes, with
  /// the days and reminder picked before.
  Future<int> updatePlanner() async {
    final schedule = this.schedule;
    final (first, last) = suggestedDays;
    if (schedule == null) return 0;
    return addToPlanner(
      firstDay: first,
      lastDay: last,
      remindBefore: schedule.remindBefore,
      alarm: schedule.alarm,
    );
  }

  /// Takes the schedule shown's classes out of the planner.
  Future<void> removeFromPlanner() async {
    _flush();
    final schedule = this.schedule;
    if (schedule == null) return;
    final saved = await _busy(
      () => _scheduleRepository.removeFromPlanner(schedule),
    );
    _replace(saved);
    await _syncReminders();
  }

  Future<void> _syncReminders() async {
    try {
      await _reminderRepository.syncPlanner(await _plannerRepository.items());
    } catch (error, stackTrace) {
      // The entries are in; their reminders are set the next time.
      _report(error, stackTrace);
    }
    await _checkExact();
  }

  Future<void> _checkExact() async {
    try {
      final exact = await _reminderRepository.canBeExact();
      if (exact == _canBeExact) return;
      _canBeExact = exact;
      notifyListeners();
    } catch (error, stackTrace) {
      _report(error, stackTrace);
    }
  }

  /// Shows [changed] at once and saves it shortly, so typing stays quick.
  void _change(ClassSchedule changed) {
    _pending[changed.id] = changed;
    notifyListeners();
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 400), _flush);
  }

  /// Saves the changes waiting.
  void _flush() {
    _saveTimer?.cancel();
    if (_pending.isEmpty) return;
    final changes = [..._pending.values];
    for (final changed in changes) {
      unawaited(
        _scheduleRepository.save(changed).then((saved) {
          // Unless it changed again meanwhile.
          if (identical(_pending[saved.id], changed)) {
            _pending.remove(saved.id);
          }
          _replace(saved);
        }, onError: _report),
      );
    }
  }

  void _replace(ClassSchedule saved) {
    final index = _schedules.indexWhere((each) => each.id == saved.id);
    _schedules = index < 0
        ? [saved, ..._schedules]
        : ([..._schedules]..[index] = saved);
    if (!_isDisposed) notifyListeners();
  }

  Future<T> _busy<T>(Future<T> Function() work) async {
    _isBusy = true;
    notifyListeners();
    try {
      return await work();
    } finally {
      _isBusy = false;
      if (!_isDisposed) notifyListeners();
    }
  }

  static void _report(Object error, StackTrace stackTrace) =>
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stackTrace,
          library: 'class schedule',
        ),
      );

  @override
  void notifyListeners() {
    if (!_isDisposed) super.notifyListeners();
  }

  @override
  void dispose() {
    _flush();
    _isDisposed = true;
    super.dispose();
  }
}
