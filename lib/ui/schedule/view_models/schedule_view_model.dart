import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show listEquals;
import 'package:material_ui/material_ui.dart';

import '../../../data/repositories/font_repository.dart';
import '../../../data/repositories/planner_repository.dart';
import '../../../data/repositories/reminder_repository.dart';
import '../../../data/repositories/schedule_photo_repository.dart';
import '../../../data/repositories/schedule_repository.dart';
import '../../../data/services/photo_picker.dart';
import '../../../data/services/picture_decoder.dart';
import '../../../data/services/picture_gallery.dart';
import '../../../data/services/wallpapers.dart';
import '../../../domain/models/class_schedule.dart';
import '../../../domain/models/month_names.dart';
import '../../../domain/models/own_schedule_design.dart';
import '../../../domain/models/plan_item.dart';
import '../../../domain/models/schedule_designs.dart';
import '../../../domain/models/schedule_reading.dart';
import '../../../domain/models/text_font.dart';
import '../drawing/schedule_pen.dart';
import 'look_history.dart';

/// Colors given to classes in turn, each easy to tell from the last.
const scheduleColors = [
  0xFF1E5BD8, 0xFFD32F2F, 0xFF2E7D32, 0xFFF57C00, 0xFF7B1FA2, 0xFF0097A7, //
  0xFFC2185B, 0xFFFBC02D, 0xFF5D4037, 0xFF303F9F, 0xFF689F38, 0xFF0288D1,
  0xFFE64A19, 0xFF00796B, 0xFF512DA8, 0xFF546E7A,
];

/// How many classes were read, and how many of them were new.
typedef Found = ({int found, int added});

/// Where a study load's photo comes from.
enum PhotoSource { camera, gallery }

/// Draws a schedule's picture, with the user's photo if it has one, as a
/// PNG. It's as wide and high as `pixels` says, or its look's size. A phone
/// that shows it `zoom` times as large as its screen still shows all of it.
typedef PictureDrawer = Future<Uint8List> Function(
  ClassSchedule schedule, {
  OpenedPhoto? photo,
  (int, int)? pixels,
  double zoom,
});

/// The class schedule maker: reading a study load, checking its classes,
/// the picture's look, and putting the classes in the planner.
class ScheduleViewModel extends ChangeNotifier {
  /// Without a [photoRepository] pictures can't have a photo behind them,
  /// and without a [fontRepository] only the app's own letters.
  ScheduleViewModel({
    required this._scheduleRepository,
    required this._plannerRepository,
    required this._reminderRepository,
    this._photoRepository,
    this._fontRepository,
    this._photoPicker,
    this._pictureDecoder = const PictureDecoder(),
    this._gallery = const PictureGallery(),
    this._wallpapers = const Wallpapers(),
    DateTime Function()? clock,
    math.Random? random,
  }) : _clock = clock ?? DateTime.now,
       _random = random ?? math.Random() {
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
      _ownDesigns = await _scheduleRepository.designs();
      // Photos no schedule shows any more. While the screen is open they
      // stay, as undoing a change may bring one back.
      await _photoRepository?.deleteUnused({
        for (final each in _schedules) ?each.look.photo?.id,
      });
    } catch (error, stackTrace) {
      _report(error, stackTrace);
    }
    _isLoading = false;
    _getReady();
    notifyListeners();
    await _checkExact();
    try {
      _canSetWallpaper = await _wallpapers.screen() != null;
    } catch (error, stackTrace) {
      _report(error, stackTrace);
    }
    notifyListeners();
  }

  final ScheduleRepository _scheduleRepository;
  final PlannerRepository _plannerRepository;
  final ReminderRepository _reminderRepository;
  final SchedulePhotoRepository? _photoRepository;
  final FontRepository? _fontRepository;
  PhotoPicker? _photoPicker;
  final PictureDecoder _pictureDecoder;
  final PictureGallery _gallery;
  final Wallpapers _wallpapers;
  final DateTime Function() _clock;
  final math.Random _random;

  List<ClassSchedule> _schedules = const [];
  String? _shownId;
  bool _isLoading = true;
  bool _isBusy = false;
  bool _isDisposed = false;
  bool _canBeExact = true;
  bool _canSetWallpaper = false;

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
    _showNow(id);
    notifyListeners();
  }

  void _showNow(String? id) {
    if (id == _shownId) return;
    _shownId = id;
    _history.clear();
    _getReady();
  }

  /// Starts a new schedule, named after this month: when terms begin, and
  /// what they're called, differs by country. Its picture looks like the one
  /// made last.
  Future<ClassSchedule> create() async {
    _flush();
    final now = _clock();
    final created = await _scheduleRepository.save(
      ClassSchedule(
        id: '',
        title: '${monthNames[now.month - 1]} ${now.year}',
        look:
            // The line under the title may be about the term before.
            schedules.firstOrNull?.look.copyWith(subtitle: null) ??
            const ScheduleLook(),
      ),
    );
    if (!_schedules.any((each) => each.id == created.id)) {
      _schedules = [created, ..._schedules];
    }
    _showNow(created.id);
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
    // What waited to be saved is in it.
    _saveTimer?.cancel();
    final saved = await _scheduleRepository.save(
      schedule.copyWith(
        classes: [
          ...schedule.classes,
          ...added,
        ].take(ClassSchedule.maxClasses).toList(),
      ),
    );
    await _saved(saved);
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
    // What waited to be saved is in it.
    _saveTimer?.cancel();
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
    await _saved(saved);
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

  // The picture --------------------------------------------------------------

  final _history = LookHistory();
  List<OwnScheduleDesign> _ownDesigns = const [];

  /// The user's photos opened, the one used last at the end.
  final _photos = <String, OpenedPhoto>{};

  /// Photos and fonts being opened, and those that couldn't be.
  final _opening = <String>{};

  /// How many photos stay open, so that undoing shows one again at once.
  static const _mostPhotos = 3;

  /// Changes how the picture looks. Changes to the same [part] in a row, as
  /// while a slider moves or words are typed, are undone together.
  void setLook(ScheduleLook look, {String? part}) {
    final schedule = this.schedule;
    if (schedule == null || schedule.look == look) return;
    _history.changed(schedule.look, part: part);
    _setLook(look);
  }

  void _setLook(ScheduleLook look) {
    _change(schedule!.copyWith(look: look));
    _getReady();
  }

  /// Changes the picture's design, like [setLook].
  void setDesign(ScheduleDesign design, {String? part}) {
    final look = schedule?.look;
    if (look != null) setLook(look.copyWith(design: design), part: part);
  }

  /// A slider was let go: moving it again is a change of its own.
  void endPart() => _history.endPart();

  bool get canUndo => _history.canUndo;
  bool get canRedo => _history.canRedo;

  /// Takes the last change of the look back.
  void undo() {
    final now = schedule?.look;
    if (now == null) return;
    if (_history.undo(now) case final look?) _setLook(look);
  }

  /// Makes the change taken back last again.
  void redo() {
    final now = schedule?.look;
    if (now == null) return;
    if (_history.redo(now) case final look?) _setLook(look);
  }

  /// Gives the picture another design, by surprise.
  void surprise() {
    final look = schedule?.look;
    if (look == null) return;
    setDesign(
      surpriseDesign(_random, not: look.design, withPhoto: look.photo != null),
    );
  }

  /// The designs the user made, newest first.
  List<OwnScheduleDesign> get ownDesigns => _ownDesigns;

  /// Keeps the picture's design as one of the user's own, called [name],
  /// with their words in it. Returns null if there's no room for more.
  Future<OwnScheduleDesign?> saveDesign(String name) async {
    final look = schedule?.look;
    if (look == null) return null;
    final saved = await _scheduleRepository.addDesign(
      name,
      look.designWithWords,
    );
    if (saved != null) await _reloadDesigns();
    return saved;
  }

  Future<void> renameDesign(String id, String name) async {
    await _scheduleRepository.renameDesign(id, name);
    await _reloadDesigns();
  }

  Future<void> deleteDesign(String id) async {
    await _scheduleRepository.deleteDesign(id);
    await _reloadDesigns();
  }

  Future<void> _reloadDesigns() async {
    _ownDesigns = await _scheduleRepository.designs();
    notifyListeners();
  }

  /// Whether pictures can have the user's photo behind them.
  bool get canHavePhoto => _photoRepository != null;

  /// The photo of the schedule shown, once it's open.
  OpenedPhoto? get photo => _photos[schedule?.look.photo?.id];

  /// Has the user pick a photo to put behind the picture, and keeps a small
  /// copy of it. Returns whether they did. Throws [NotAPictureException] if
  /// it can't be opened.
  Future<bool> choosePhoto() async {
    final photos = _photoRepository;
    if (photos == null || schedule == null) return false;
    final picker = _photoPicker ??= PhotoPicker();
    final path = await picker.choosePhoto();
    if (path == null) return false;
    try {
      final id = await _busy(() async {
        final id = await photos.keepPicture(path);
        // Open before it shows, so nothing else shows in between.
        await _openPhoto(id);
        return id;
      });
      final look = schedule?.look;
      if (look == null) return false;
      if (_photos[id] == null) throw const NotAPictureException();
      setLook(
        look.copyWith(
          photo: SchedulePhoto(id),
          design: look.design.copyWith(backdrop: ScheduleBackdrop.photo),
        ),
      );
      return true;
    } finally {
      // The app has its own copy now.
      await picker.forget(path).catchError(_report);
    }
  }

  /// Opens the photo and the user's own fonts the picture needs, if they
  /// aren't yet. It's drawn without them until then.
  void _getReady() {
    final look = schedule?.look;
    if (look == null) return;
    if (look.photo?.id case final id? when !_photos.containsKey(id)) {
      unawaited(_openPhoto(id).then((_) => notifyListeners()));
    }
    for (final key in {look.design.titleFont, look.design.textFont}) {
      getFontReady(key);
    }
  }

  /// Makes one of the user's own fonts, with [key], ready to draw with. The
  /// picture is drawn again once it is.
  void getFontReady(String key) {
    if (TextFont.fromKey(key) == null || !_opening.add(key)) return;
    unawaited(
      _fontRepository
          ?.ensureReady(key)
          .then<void>((_) => notifyListeners())
          .catchError(_report),
    );
  }

  Future<void> _openPhoto(String id) async {
    final photos = _photoRepository;
    if (photos == null || !_opening.add(id)) return;
    try {
      final image = await _pictureDecoder.decode(
        await photos.pathOf(id),
        maxPixels: photos.maxSide * photos.maxSide,
      );
      if (_isDisposed) return image.dispose();
      _photos[id] = await OpenedPhoto.of(image);
      _opening.remove(id);
      _closePhotos(keep: _mostPhotos);
    } catch (_) {
      // Gone, such as with a backup from before photos came along: the
      // picture shows without it, and the user can pick another.
    }
  }

  /// Closes the photos opened longest ago, but [keep] of them and the one
  /// shown.
  void _closePhotos({required int keep}) {
    final shown = schedule?.look.photo?.id;
    final ids = [
      for (final id in _photos.keys)
        if (id != shown) id,
    ];
    for (final id in ids.take(math.max(0, _photos.length - keep))) {
      final closed = _photos.remove(id)!;
      // After the frame that no longer shows it.
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => closed.image.dispose(),
      );
    }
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
    _showNow(_schedules.firstOrNull?.id);
    if (schedule.isInPlanner) await _syncReminders();
    notifyListeners();
  }

  /// The picture of the schedule shown as a PNG, drawn by [draw].
  Future<Uint8List?> drawPicture(PictureDrawer draw) async {
    final schedule = this.schedule;
    if (schedule == null) return null;
    return _busy(() => draw(schedule, photo: photo));
  }

  /// Saves the picture of the schedule shown, drawn by [draw], to the
  /// phone's gallery.
  Future<void> savePicture(PictureDrawer draw) async {
    final picture = await drawPicture(draw);
    if (picture == null) return;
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

  /// Whether the picture can become the phone's wallpaper from here.
  bool get canSetWallpaper => _canSetWallpaper;

  /// Puts the picture of the schedule shown at [place], drawn by [draw] in
  /// the shape of the screen, whatever size was picked for it. That's as
  /// it's held now, but a [phone]'s wallpapers are upright. Returns what
  /// the phone made of it.
  Future<WallpaperAnswer> setWallpaper(
    PictureDrawer draw,
    WallpaperPlace place, {
    required bool phone,
  }) async {
    final schedule = this.schedule;
    if (schedule == null) return WallpaperAnswer.refused;
    return _busy(() async {
      final screen = await _wallpapers.screen();
      if (screen == null) return WallpaperAnswer.refused;
      var (:width, :height, :zoom) = screen;
      if (phone && width > height) (width, height) = (height, width);
      final picture = await draw(
        schedule.copyWith(
          look: schedule.look.copyWith(
            size: width > height ? ScheduleSize.tablet : ScheduleSize.phone,
          ),
        ),
        photo: photo,
        pixels: (width, height),
        zoom: zoom,
      );
      return _wallpapers.set(picture, place);
    });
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

  /// Whether new reminders ring, as the user wants and this device can.
  Future<bool> newOnesRing() async =>
      _reminderRepository.hasAlarms &&
      (await _reminderRepository.preferences()).ring;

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
        _scheduleRepository
            .save(changed)
            // Unless it changed again meanwhile.
            .then(
              (saved) => _saved(
                saved,
                isLatest: identical(_pending[saved.id], changed),
              ),
              onError: _report,
            ),
      );
    }
  }

  /// Shows [saved], unless it changed since then and it isn't the latest any
  /// more. When its classes are in the planner and changed, they did there
  /// too, and their reminders follow.
  Future<void> _saved(ClassSchedule saved, {bool isLatest = true}) async {
    final before = _schedules.where((each) => each.id == saved.id).firstOrNull;
    if (isLatest) _pending.remove(saved.id);
    _replace(saved);
    if (before != null &&
        before.isInPlanner &&
        !listEquals(before.classes, saved.classes)) {
      await _syncReminders();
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
    for (final photo in _photos.values) {
      photo.image.dispose();
    }
    super.dispose();
  }
}
