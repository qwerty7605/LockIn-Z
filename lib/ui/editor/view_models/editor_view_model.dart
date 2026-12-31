import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui show Image;
import 'dart:ui' show Color, Rect, Size;

import 'package:flutter/widgets.dart' show StringCharacters;
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:uuid/uuid.dart';

import '../../../data/repositories/font_repository.dart';
import '../../../data/repositories/handwriting_repository.dart';
import '../../../data/repositories/image_repository.dart';
import '../../../data/repositories/notebook_file_repository.dart';
import '../../../data/repositories/notebook_repository.dart';
import '../../../data/repositories/opened_file_repository.dart';
import '../../../data/repositories/page_clip_repository.dart';
import '../../../data/repositories/page_design_repository.dart';
import '../../../data/repositories/page_repository.dart';
import '../../../data/repositories/pdf_repository.dart';
import '../../../data/repositories/photo_repository.dart';
import '../../../data/repositories/scan_repository.dart';
import '../../../data/repositories/recording_repository.dart';
import '../../../data/repositories/phone_calendar_repository.dart';
import '../../../data/repositories/reminder_repository.dart';
import '../../../data/repositories/planner_repository.dart';
import '../../../domain/models/outside_text.dart';
import '../../../domain/models/plan_item.dart';
import '../../../domain/models/study_timer.dart';
import '../widgets/planner_print.dart';
import '../../../data/repositories/settings_repository.dart';
import '../../../data/repositories/writing_sound_repository.dart';
import '../../../data/repositories/undo_repository.dart';
import '../../../data/repositories/version_repository.dart';
import '../../../data/repositories/sticker_repository.dart';
import '../../../domain/models/subject.dart';
import '../../../data/repositories/subject_repository.dart';
import '../../../data/services/handwriting_lines.dart';
import '../../../data/services/pdf_reader.dart';
import '../../../data/services/phone_region.dart';
import '../../../data/services/voice_player.dart';
import '../../../domain/models/color_preferences.dart';
import '../../../domain/models/image_drop.dart';
import '../../../domain/models/guide_part.dart';
import '../../../domain/models/library.dart';
import '../../../domain/models/notebook.dart';
import '../../../domain/models/notebook_page.dart';
import '../../../domain/models/page_clip.dart';
import '../../../domain/models/page_export.dart';
import '../../../domain/models/page_image.dart';
import '../../../domain/models/page_link.dart';
import '../../../domain/models/contents_page.dart';
import '../../../domain/models/page_table.dart';
import '../../../domain/models/text_replacing.dart';
import '../../../domain/models/text_look.dart';
import '../../../domain/models/page_text.dart';
import '../../../domain/models/recording.dart';
import '../../../domain/models/ruler_unit.dart';
import '../../../domain/models/scan.dart';
import '../../../domain/models/sticker.dart';
import '../../../domain/models/stroke.dart';
import '../../../domain/models/page_change.dart';
import '../../../domain/models/page_design.dart';
import '../../../domain/models/text_preferences.dart';
import '../../../domain/models/tool_bar_preferences.dart';
import '../../../domain/models/tool_bars.dart';
import '../../../domain/models/tool_preferences.dart';
import '../ink/eraser_cursor.dart';
import '../ink/erasing.dart';
import '../ink/guide.dart';
import '../ink/ink_pointer.dart';
import '../ink/laser_marks.dart';
import '../ink/lasso.dart';
import '../ink/page_image_frame.dart';
import '../ink/pdf_shapes.dart';
import '../ink/rendered_stroke.dart';
import '../ink/selection_painter.dart' show InkSelection;
import '../ink/selection_transform.dart';
import '../ink/shape_recognition.dart';
import '../ink/shapes.dart';
import '../ink/steady_ink.dart';
import '../ink/stroke_outline.dart';
import '../ink/text_export.dart';
import '../ink/text_highlight.dart';
import '../ink/table_layout.dart';
import '../../core/readable_color.dart';
import '../ink/text_layout.dart';
import '../widgets/paper_ruling.dart';
import 'drawn_along.dart';
import 'page_ink.dart';
import 'page_pictures.dart';
import 'undo_history.dart';

/// State and actions for the editor: the open notebook, its pages and ink,
/// and turning pointer input into strokes or erasing.
///
/// Palm rejection: pens and mice always draw. Fingers draw only while
/// [drawWithFinger] is on, never during a pen stroke, and a second finger
/// cancels a finger stroke, because two fingers mean a gesture; no finger
/// draws again until they all lift. A pen landing during a finger stroke
/// cancels that stroke too: the "finger" was most likely the side of the
/// hand. The first time a pen is used, finger drawing turns off by itself.
/// Erasing follows the same rules.
class EditorViewModel extends ChangeNotifier {
  EditorViewModel({
    required NotebookRepository notebookRepository,
    required this._pageRepository,
    required this._pdfRepository,
    required this._recordingRepository,
    required this._imageRepository,
    required this._stickerRepository,
    required this._fontRepository,
    required this._handwritingRepository,
    required SettingsRepository settingsRepository,
    required this.notebookId,
    this._openAt,
    this._versionRepository,
    this._undoRepository,
    this._plannerRepository,
    this._subjectRepository,
    this._phoneCalendarRepository,
    this._reminderRepository,
    this._writingSound,
    this._designRepository,
    this._photoRepository,
    this._scanRepository,
    this._clipRepository,
    this._openedFileRepository,
    this._notebookFileRepository,
    this._phoneRegion,
    this._uuid = const Uuid(),
    DateTime Function()? clock,
  }) : _notebookRepository = notebookRepository,
       _settings = settingsRepository,
       _clock = clock ?? (() => DateTime.now().toUtc()) {
    pictures = PagePictures(_imageRepository.load, onError: _report);
    _imagesOverSubscription = _imageRepository.imagesDraggedOver.listen((over) {
      _imagesOver = over;
      notifyListeners();
    }, onError: _report);
    _notebookSubscription = notebookRepository
        .watchNotebook(notebookId)
        .listen(_onNotebook, onError: _onNotebookError);
    ready = _loadPages();
    // A version from before this session's changes, if something else
    // changed it, then one now and then while it's edited.
    unawaited(ready.then((_) => _saveVersion()));
    _versionTimer = Timer.periodic(versionCheck, (_) => _saveVersion());
    _recordingsSubscription = _recordingRepository
        .watchRecordings(notebookId)
        .listen((recordings) {
          _recordings = recordings;
          notifyListeners();
        }, onError: _report);
    _designsSubscription = _designRepository?.watchDesigns().listen((designs) {
      _designs = designs;
      notifyListeners();
    }, onError: _report);
    _clipRepository?.addListener(notifyListeners);
    _writingChangesSubscription = _settings.writingChanges.listen(
      _onWritingChange,
    );
    // Recordings cut off when the app was killed, finished while the
    // notebook opens.
    unawaited(
      _recordingRepository.finishCutOff(notebookId).catchError(_report),
    );
  }

  final String notebookId;

  /// The index of the page the notebook opens at; null for its first.
  final int? _openAt;
  final PageRepository _pageRepository;
  final PdfRepository _pdfRepository;
  final RecordingRepository _recordingRepository;
  final ImageRepository _imageRepository;
  final StickerRepository _stickerRepository;

  /// Takes photos for the notebook's pages; none in some tests.
  final PhotoRepository? _photoRepository;
  final ScanRepository? _scanRepository;

  /// Keeps what's copied from pages, to paste; none in some tests.
  final PageClipRepository? _clipRepository;

  /// Brings pictures other apps share; none in some tests.
  final OpenedFileRepository? _openedFileRepository;

  /// Makes files of the notebook that this app opens; none in some tests.
  final NotebookFileRepository? _notebookFileRepository;
  final PhoneRegion? _phoneRegion;
  final FontRepository _fontRepository;
  final HandwritingRepository _handwritingRepository;
  final SettingsRepository _settings;

  /// Saves the notebook's version history; none in some tests.
  final VersionRepository? _versionRepository;

  /// Plays the sound of writing, when it's on; none in some tests.
  final WritingSoundRepository? _writingSound;
  Timer? _versionTimer;

  /// Saves the undo steps, so they work after the app is closed; none in
  /// some tests.
  final UndoRepository? _undoRepository;
  Timer? _undoSaveTimer;

  /// How long the undo steps wait to be saved after the last change, so
  /// they aren't saved after every stroke.
  static const undoSaveDelay = Duration(seconds: 2);

  /// How often the notebook is checked for changes to save as a version.
  static const versionCheck = Duration(minutes: 5);
  final Uuid _uuid;
  final DateTime Function() _clock;
  late final StreamSubscription<Notebook?> _notebookSubscription;
  late final StreamSubscription<bool> _imagesOverSubscription;
  late final StreamSubscription<WritingChange> _writingChangesSubscription;
  bool _imagesOver = false;
  bool _acceptingDrops = false;
  final _penFirstUsed = StreamController<void>.broadcast();
  final _soundLost = StreamController<NoSoundReason>.broadcast();
  final _history = UndoHistory();

  /// Completes once the pages, their ink and the settings are loaded.
  late final Future<void> ready;

  /// The images' pictures, decoded as pages show them.
  late final PagePictures pictures;

  Notebook? _notebook;
  bool _notebookLoaded = false;
  bool _pagesLoaded = false;
  bool _hasError = false;
  bool _disposed = false;

  bool _isExporting = false;

  /// Whether a PDF of the notebook is being made.
  bool get isExporting => _isExporting;

  ActiveRecording? _recording;
  bool _startingRecording = false;
  bool _changingPause = false;

  /// How long the recording in progress recorded before its last pause,
  /// and since when it has been recording again: null while paused.
  Duration _recordedBefore = Duration.zero;
  DateTime? _recordingSince;

  /// Checks that the recording in progress gets sound, and how many checks
  /// in a row it didn't.
  Timer? _soundChecks;
  int _silentChecks = 0;
  NoSoundReason? _noSound;
  List<Recording> _recordings = const [];
  late final StreamSubscription<List<Recording>> _recordingsSubscription;
  AudioPlayback? _playback;
  Recording? _listeningTo;
  bool _isPlaying = false;
  double _playbackSpeed = 1;
  final _playbackPosition = ValueNotifier(Duration.zero);
  StreamSubscription<Duration>? _positionSubscription;
  StreamSubscription<bool>? _playingSubscription;

  /// Counts the player's openings and closings, so a recording that
  /// finishes opening after another was chosen, or after the player
  /// closed, is closed again.
  int _playerChanges = 0;

  /// Where each recording played before was left, to go on from there.
  final _resumeAt = <String, Duration>{};

  /// The notebook's recordings, oldest first.
  List<Recording> get recordings => _recordings;

  /// The recording open in the player, if any. Writing goes on as usual
  /// while it plays.
  Recording? get listeningTo => _listeningTo;
  bool get isListening => _listeningTo != null;
  bool get isPlaying => _isPlaying;

  /// How fast recordings play: 1 is normal speed.
  double get playbackSpeed => _playbackSpeed;

  /// How long the recording in the player is.
  Duration get playbackDuration => _playback?.duration ?? Duration.zero;

  /// Where the recording in the player is. Changes many times a second
  /// while it plays, without notifying this view model's listeners.
  ValueListenable<Duration> get playbackPosition => _playbackPosition;

  /// Whether audio is being recorded into the notebook, paused or not.
  bool get isRecording => _recording != null;

  /// Whether the recording in progress is paused.
  bool get isRecordingPaused => _recording?.isPaused ?? false;

  /// How often a recording is checked for sound, and how many checks in a
  /// row may find none before the user is told: a microphone can take a
  /// moment to start.
  static const soundCheckInterval = Duration(seconds: 1);
  static const silentChecksAllowed = 2;

  /// Why the recording in progress gets no sound; null while it does.
  /// Recording goes on, and picks up again by itself.
  NoSoundReason? get noSound => _noSound;

  /// Fires when the recording in progress stops getting sound, with the
  /// reason.
  Stream<NoSoundReason> get onSoundLost => _soundLost.stream;

  /// How much the recording in progress holds so far: the time since it
  /// started, less its pauses.
  Duration get recordedTime {
    final since = _recordingSince;
    return since == null
        ? _recordedBefore
        : _recordedBefore + _clock().difference(since);
  }

  /// The PDFs the pages show, open while the editor is.
  final _pdfs = <OpenPdf>[];

  /// The notebook's PDFs that are left out, as the app closed while it read
  /// them.
  final _leftOutPdfs = <String>{};
  List<PageInk> _pages = const [];
  bool _drawWithFinger = true;
  bool _penDetected = false;
  Future<void> _saving = Future.value();
  _Gesture? _gesture;

  /// The touch that may be a tap on tape, or on a planner page's link.
  _TapeTap? _tapeTap;

  /// For a planner notebook: its entries and study time, printed on its
  /// pages.
  final PlannerRepository? _plannerRepository;
  final SubjectRepository? _subjectRepository;
  StreamSubscription<List<Subject>>? _subjectsSubscription;
  final plannerFill = ValueNotifier(const PlannerFill());
  StreamSubscription<List<PlanItem>>? _planSubscription;

  final NotebookRepository _notebookRepository;

  /// Sets reminders again when a planner page adds or ticks off an entry.
  final ReminderRepository? _reminderRepository;
  final _entriesToAdd = StreamController<PlanAdd>.broadcast();

  /// Planner entries a planner page asked to add, for the screen to open
  /// the entry form for.
  Stream<PlanAdd> get entriesToAdd => _entriesToAdd.stream;

  /// The kinds offered for a new planner entry.
  Future<List<PlanKind>> planKindChoices() async => [
    for (final kind in await _plannerRepository?.kinds() ?? PlanKind.builtIn)
      if (!kind.hidden) kind,
  ];

  /// The subjects a planner entry can be for.
  List<Subject> get planSubjects => plannerFill.value.subjects;

  /// The notebooks a planner entry can be linked to.
  Future<List<Notebook>> notebooksToLink() =>
      _notebookRepository.watchNotebooks().first;

  /// Whether to show the user around a notebook's screen now, as when it's
  /// the first one they open. True once.
  Future<bool> takeGuide() async {
    try {
      return await _settings.takeGuidePart(GuidePart.notebook);
    } catch (error, stackTrace) {
      _report(error, stackTrace);
      return false;
    }
  }

  /// Whether new reminders ring, as the user wants and this device can.
  Future<bool> newRemindersRing() async => switch (_reminderRepository) {
    final reminders? when reminders.hasAlarms =>
      (await reminders.preferences()).ring,
    _ => false,
  };

  /// Adds [item] to the planner, from a planner page, with its reminder.
  Future<void> addPlanEntry(PlanItem item) async {
    final planner = _plannerRepository;
    if (planner == null) return;
    if (item.remindBefore != null) {
      try {
        await _reminderRepository?.askToNotify();
      } catch (error, stackTrace) {
        _report(error, stackTrace);
      }
    }
    await planner.add(item);
    await _syncPlanReminders();
  }

  /// Ticks off [item], tapped in its box on a planner page, or unticks it.
  Future<void> _tickPlanEntry(PlanItem item) async {
    final planner = _plannerRepository;
    if (planner == null) return;
    try {
      await planner.setDone(item.id, !item.done);
      await _syncPlanReminders();
    } catch (error, stackTrace) {
      _report(error, stackTrace);
    }
  }

  Future<void> _syncPlanReminders() async {
    final planner = _plannerRepository;
    final reminders = _reminderRepository;
    if (planner == null || reminders == null) return;
    try {
      await reminders.syncPlanner(await planner.items());
    } catch (error, stackTrace) {
      // The entry is saved; its reminder is set the next time.
      _report(error, stackTrace);
    }
  }

  /// The phone's calendar events, for a dated planner when the user shows
  /// them in the planner.
  final PhoneCalendarRepository? _phoneCalendarRepository;
  StreamSubscription<Object?>? _phoneSettingsSubscription;
  List<PlanItem> _ownPlanItems = const [];
  List<PlanItem> _phonePlanItems = const [];
  int _phoneReads = 0;
  StreamSubscription<StudyTimer>? _studySubscription;
  final _pagesToShow = StreamController<PageJump>.broadcast();

  /// Pages the screen should go to, such as one a planner link goes to.
  Stream<PageJump> get pagesToShow => _pagesToShow.stream;

  /// Whether this is a planner notebook.
  bool get isPlanner => _pages.any((page) => page.paper.template != null);

  /// The planner page of [kind] that covers the local date [day], or the
  /// closest bigger one: a week for a day, a month for a week.
  int? plannerPageFor(PlannerPageKind kind, DateTime day, {String? section}) {
    if (!kind.isDated) {
      // A section's first page.
      final index = _pages.indexWhere(
        (page) =>
            page.paper.template?.kind == kind &&
            page.paper.template!.section == section,
      );
      return index < 0 ? null : index;
    }
    for (var k = kind.index; k >= 0; k--) {
      final want = PlannerPageKind.values[k];
      for (final (i, page) in _pages.indexed) {
        final template = page.paper.template;
        if (template != null && template.kind == want && template.covers(day)) {
          return i;
        }
      }
    }
    return null;
  }

  /// Goes to the page of [kind] for [day], if the planner has one. A day
  /// gets its page the first time it's opened, so every day has one
  /// without a planner starting with hundreds of empty pages. The page
  /// takes the place of the page at [from] (the page being viewed unless
  /// given) on screen, so the view stays as it is and only the page
  /// changes, as when turning a paper planner's pages.
  /// A tab of the user's own, of [section], gets its first page the first
  /// time it's opened.
  void showPlannerPage(
    PlannerPageKind kind,
    DateTime day, {
    int? from,
    String? section,
  }) {
    final shown = from == null || from < 0 ? _currentPage : from;
    final index = kind == PlannerPageKind.day && !_hasDayPage(day)
        ? _addDayPage(day) ?? plannerPageFor(kind, day)
        : plannerPageFor(kind, day, section: section) ??
              (section == null ? null : _addSectionPage(section));
    if (index == null) return;
    _pagesToShow.add((index: index, inPlaceOf: shown));
  }

  /// Adds the first page of the section of the user's tab [section] at the
  /// end, and returns its index; null if the planner has no such tab.
  int? _addSectionPage(String section) {
    final last = _pages.lastIndexWhere((page) => page.paper.template != null);
    if (last < 0) return null;
    final before = _pages[last];
    final template = before.paper.template!;
    if (!template.tabs.any((tab) => tab.id == section)) return null;
    return _insertPage(
      _pages.length,
      PagePaper(
        template: template.other(
          PlannerPageKind.notes,
          template.start,
          side: _sideAt(_pages.length),
          section: section,
        ),
      ),
      width: before.width,
      height: before.height,
    );
  }

  /// The planner's tabs of the user's own.
  List<PlannerTab> get plannerOwnTabs {
    for (final page in _pages) {
      if (page.paper.template case final template?) return template.tabs;
    }
    return const [];
  }

  /// How many pages the section of the user's tab [section] has.
  int sectionPageCount(String section) =>
      _pages.where((page) => page.paper.template?.section == section).length;

  /// Adds a tab of the user's own named [name] in [color], after the
  /// others, if there's room for it.
  void addPlannerTab(String name, int color) {
    final tabs = plannerOwnTabs;
    final kept = name.trim();
    if (tabs.length >= PlannerTab.most || kept.isEmpty) return;
    setPlannerTabs([
      ...tabs,
      PlannerTab(id: _uuid.v4(), name: _tabName(kept), color: color),
    ]);
  }

  /// Renames or recolors the user's tab with [tab]'s ID.
  void changePlannerTab(PlannerTab tab) {
    final name = _tabName(tab.name.trim());
    if (name.isEmpty) return;
    setPlannerTabs([
      for (final other in plannerOwnTabs)
        other.id == tab.id ? tab.copyWith(name: name) : other,
    ]);
  }

  /// Deletes the user's tab [id] and its pages, which can't be undone.
  void deletePlannerTab(String id) => setPlannerTabs([
    for (final tab in plannerOwnTabs)
      if (tab.id != id) tab,
  ]);

  static String _tabName(String name) => name.length > PlannerTab.longestName
      ? firstPart(name, PlannerTab.longestName).trimRight()
      : name;

  /// Gives the planner [tabs] of the user's own, on every page. The pages
  /// of tabs taken away are deleted, which can't be undone.
  void setPlannerTabs(List<PlannerTab> tabs) {
    final kept = {for (final tab in tabs) tab.id};
    for (final page in [..._pages]) {
      final section = page.paper.template?.section;
      if (section != null && !kept.contains(section)) deletePage(page);
    }
    final changed = <String, PlannerTemplate>{};
    for (final page in _pages) {
      final template = page.paper.template;
      if (template == null) continue;
      final next = template.withTabs(tabs);
      if (next == template) continue;
      page.paper = page.paper.withTemplate(next);
      changed[page.pageId] = next;
    }
    if (changed.isEmpty) return;
    notifyListeners();
    _enqueue(() => _pageRepository.setTemplates(changed));
  }

  bool _hasDayPage(DateTime day) => _pages.any(
    (page) =>
        page.paper.template?.kind == PlannerPageKind.day &&
        page.paper.template!.covers(day),
  );

  /// Adds [day]'s page in date order: after the week that covers it, or
  /// its month in a planner without weeks, and the days before it with
  /// their notes. Returns its index; null if the planner doesn't cover the
  /// day or its dates aren't known.
  int? _addDayPage(DateTime when) {
    // The day, without the time of day.
    final day = DateTime(when.year, when.month, when.day);
    int? week;
    int? month;
    for (final (i, page) in _pages.indexed) {
      final template = page.paper.template;
      if (template == null || template.undated || !template.covers(day)) {
        continue;
      }
      if (template.kind == PlannerPageKind.week) week = i;
      if (template.kind == PlannerPageKind.month) month = i;
    }
    final after = week ?? month;
    if (after == null) return null;
    var index = after + 1;
    while (index < _pages.length) {
      final template = _pages[index].paper.template;
      final isDay =
          template?.kind == PlannerPageKind.day ||
          template?.kind == PlannerPageKind.dayNotes;
      if (!isDay || !template!.date.isBefore(day)) break;
      index++;
    }
    final before = _pages[after];
    return _insertPage(
      index,
      PagePaper(
        style: before.paper.style,
        template: before.paper.template!.other(
          PlannerPageKind.day,
          day,
          side: _sideAt(index),
        ),
      ),
      width: before.width,
      height: before.height,
    );
  }

  /// Adds a page of notes on [style] for [day] after its page and the
  /// notes it has. Returns its index; null if the day has no page.
  int? _addDayNotesPage(DateTime day, PaperStyle style) {
    final at = _pages.indexWhere(
      (page) =>
          page.paper.template?.kind == PlannerPageKind.day &&
          page.paper.template!.covers(day),
    );
    if (at < 0) return null;
    var index = at + 1;
    while (index < _pages.length &&
        _pages[index].paper.template?.kind == PlannerPageKind.dayNotes &&
        _pages[index].paper.template!.date == _pages[at].paper.template!.date) {
      index++;
    }
    final dayPage = _pages[at];
    final template = dayPage.paper.template!;
    return _insertPage(
      index,
      PagePaper(
        style: style,
        template: template.other(
          PlannerPageKind.dayNotes,
          template.date,
          side: _sideAt(index),
        ),
      ),
      width: dayPage.width,
      height: dayPage.height,
    );
  }

  /// The side of a spread a page added at [index] goes on: facing a left
  /// page just before it, as a day's notes face the day, or else on the
  /// left. Pages of a planner without spreads are alone.
  PlannerSide _sideAt(int index) {
    final spreads = _pages.any(
      (page) =>
          (page.paper.template?.side ?? PlannerSide.single) !=
          PlannerSide.single,
    );
    if (!spreads) return PlannerSide.single;
    return index > 0 &&
            _pages[index - 1].paper.template?.side == PlannerSide.left
        ? PlannerSide.right
        : PlannerSide.left;
  }

  /// The planner's year and month pages, for tabs to go to them.
  List<({String label, int index, PlannerTemplate template})> get plannerTabs =>
      [
        for (final (i, page) in _pages.indexed)
          if (page.paper.template case final template?
              when template.kind == PlannerPageKind.year ||
                  template.kind == PlannerPageKind.month)
            (
              label: template.kind == PlannerPageKind.year
                  ? 'Year'
                  : _monthShort[template.date.month - 1],
              index: i,
              template: template,
            ),
      ];

  static const _monthShort = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  /// The day the page being viewed is about, for a planner: its first.
  DateTime? get plannerDay {
    if (_pages.isEmpty) return null;
    final template = _pages[_currentPage].paper.template;
    if (template == null || template.undated) return null;
    // A day's notes are about the day too.
    if (!template.kind.isDated && template.kind != PlannerPageKind.dayNotes) {
      return null;
    }
    return template.date;
  }

  /// Whether the planner prints its own tabs, as a binder planner does.
  bool get plannerHasTabs =>
      _pages.any((page) => page.paper.template?.binder ?? false);

  /// Whether the planner's pages have dates, so it can go to today.
  bool get plannerIsDated =>
      _pages.any((page) => !(page.paper.template?.undated ?? true));

  /// One of the planner's day pages as they are now, for the day being
  /// viewed or the planner's first, and the size of its pages; null if the
  /// notebook isn't a planner.
  ({PlannerTemplate template, Size size})? get plannerDayPage {
    for (final page in _pages) {
      if (page.paper.template case final template?) {
        return (
          template: template.other(
            PlannerPageKind.day,
            plannerDay ?? template.start,
          ),
          size: Size(page.width, page.height),
        );
      }
    }
    return null;
  }

  /// Gives the planner's day pages [day], and its times a 24-hour clock if
  /// [clock24]. Every page keeps them, so day pages made later have them.
  void setPlannerDayPages(DayPageLayout day, {required bool clock24}) {
    final changed = <String, PlannerTemplate>{};
    for (final page in _pages) {
      final template = page.paper.template;
      if (template == null) continue;
      final next = template.withDayPages(day, clock24: clock24);
      if (next == template) continue;
      page.paper = page.paper.withTemplate(next);
      changed[page.pageId] = next;
    }
    if (changed.isEmpty) return;
    notifyListeners();
    _enqueue(() => _pageRepository.setTemplates(changed));
  }

  /// Prints the planner's entries and study time on its pages, and keeps
  /// them up to date.
  void _fillPlanner() {
    final planner = _plannerRepository;
    if (planner == null || !isPlanner || _planSubscription != null) return;
    _planSubscription = planner.watchItems().listen((items) {
      _ownPlanItems = items;
      _showPlanItems();
    }, onError: _report);
    if (plannerIsDated) {
      _phoneSettingsSubscription = _phoneCalendarRepository
          ?.watchSettings()
          .listen((_) => unawaited(refreshPhoneCalendar()), onError: _report);
    }
    _studySubscription = _settings.watchStudyTimer().listen(
      (timer) => plannerFill.value = plannerFill.value.copyWith(
        focusLog: timer.focusLog,
        subjectLog: timer.subjectLog,
      ),
      onError: _report,
    );
    _subjectsSubscription = _subjectRepository?.watchSubjects().listen(
      (subjects) =>
          plannerFill.value = plannerFill.value.copyWith(subjects: subjects),
      onError: _report,
    );
  }

  void _showPlanItems() => plannerFill.value = plannerFill.value.copyWith(
    items: [..._ownPlanItems, ..._phonePlanItems],
  );

  /// Reads the phone's calendar again for a dated planner's year, with the
  /// weeks around it, as it may have changed, such as when the app comes
  /// back.
  Future<void> refreshPhoneCalendar() async {
    final repository = _phoneCalendarRepository;
    if (repository == null || _phoneSettingsSubscription == null) return;
    final start = _pages
        .map((page) => page.paper.template)
        .nonNulls
        .where((template) => !template.undated)
        .map((template) => template.start)
        .firstOrNull;
    if (start == null) return;
    final read = ++_phoneReads;
    try {
      final items = await repository.items(
        DateTime(start.year, start.month, start.day - 7),
        DateTime(start.year, start.month + 12, 8),
      );
      if (_disposed || read != _phoneReads) return;
      _phonePlanItems = items;
      _showPlanItems();
    } catch (error, stackTrace) {
      _report(error, stackTrace);
    }
  }

  /// Runs while the pointer drawing a stroke holds still.
  Timer? _holdTimer;

  /// Whether what's selected is only the shape that holding still just
  /// made. Its handles resize it, but touching inside it draws, so the
  /// shape doesn't get in the way of writing in it.
  bool _justDrawnShape = false;

  /// The page with selected ink, if any.
  PageInk? _selectionPage;

  /// Index of the page being viewed.
  int _currentPage = 0;

  ToolPreferences _tools = const ToolPreferences();
  bool _toolsSaveQueued = false;
  ToolBars _toolBars = const ToolBars();
  ColorPreferences _colors = const ColorPreferences();
  TextPreferences _text = const TextPreferences();
  bool _colorsSaveQueued = false;
  bool _pickingColor = false;

  /// The tool buttons whose options are open. A touch on the page then
  /// only closes them, so it doesn't leave a mark.
  final _openToolOptions = <Object>{};

  /// Notes that the options of the tool button [owner] opened or closed.
  void setToolOptionsOpen(Object owner, bool open) {
    if (open) {
      _openToolOptions.add(owner);
    } else {
      _openToolOptions.remove(owner);
    }
  }

  /// Null while loading, or when the notebook doesn't exist.
  Notebook? get notebook => _notebook;
  bool get isLoading => !_notebookLoaded || !_pagesLoaded;

  /// Whether images from another app are being dragged over the editor.
  bool get imagesDraggedOver => _imagesOver;

  /// Images dropped on the editor from other apps, once its pages are
  /// shown. Add them with [addImages].
  Stream<ImageDrop> get onImagesDropped => _imageRepository.imagesDropped;

  /// Has [put] put pictures other apps share on the page in view, once the
  /// pages are there and until the notebook closes.
  Future<void> takeSharedPictures(PictureTaker put) async {
    await ready;
    if (_disposed || _hasError || _pages.isEmpty) return;
    _openedFileRepository?.openNotebook(notebookId, this, put);
  }

  /// A copy of the picture on the clipboard, to add with [addImages]; null
  /// if the clipboard holds none.
  Future<({String path, String name})?> clipboardImage() =>
      _imageRepository.clipboardImage();

  /// The text on the clipboard, to add with [addTextBlock]: empty if the
  /// clipboard holds none. [cut] says it was too long to take whole.
  Future<({String text, bool cut})> clipboardText() async =>
      await _clipRepository?.phoneText() ?? (text: '', cut: false);

  bool get hasError => _hasError;
  List<PageInk> get pages => _pages;
  bool get drawWithFinger => _drawWithFinger;

  /// Whether the hand is picked instead of a tool: one finger scrolls, and
  /// no pen has been used here that could draw meanwhile.
  bool get handPicked => !_drawWithFinger && !_penDetected;
  bool get canUndo => _history.canUndo;
  bool get canRedo => _history.canRedo;

  /// Index of the page being viewed. Page actions, like changing the paper,
  /// act on it.
  int get currentPage => _currentPage;

  /// The paper of the page being viewed.
  PagePaper get paper =>
      _pages.isEmpty ? const PagePaper() : _pages[_currentPage].paper;

  /// Whether some ink, images or text are selected.
  bool get hasSelection => _selectionPage != null;

  /// Whether the selection has ink or text, which can change color, and
  /// not just images.
  bool get selectionHasColor => switch (_selectionPage?.selection.value) {
    final selected? => selected.strokes.isNotEmpty || selected.texts.isNotEmpty,
    null => false,
  };

  /// How round the selected tape's ends are; null when no tape is
  /// selected.
  double? get selectionRoundEnds {
    final selected = _selectionPage?.selection.value;
    if (selected == null) return null;
    for (final rendered in selected.strokes) {
      if (rendered.stroke.tool.isTape) return rendered.stroke.roundEnds;
    }
    return null;
  }

  /// Rounds the ends of the selected tape by [round], from 0 cut square to
  /// 1 a half circle, in one undo step.
  void setSelectionRoundEnds(double round) {
    _cancelGesture();
    final page = _selectionPage;
    final selected = page?.selection.value;
    if (page == null || selected == null) return;
    final before = [
      for (final rendered in selected.strokes)
        if (rendered.stroke.tool.isTape) rendered.stroke,
    ];
    if (before.isEmpty) return;
    final changed = {
      for (final stroke in before)
        stroke.id: stroke.copyWith(roundEnds: round.clamp(0, 1)),
    };
    page.replaceSelection(
      [
        for (final rendered in selected.strokes)
          changed[rendered.stroke.id] ?? rendered.stroke,
      ],
      updatedImages: selected.images,
      updatedTexts: selected.texts,
    );
    _commit(
      PageChange(addedStrokes: [...changed.values], removedStrokes: before),
    );
    notifyListeners();
  }

  /// Whether something is selected that can be saved as a sticker.
  bool get canSaveSticker => _selectionPage?.selection.value != null;

  /// Whether to offer to paste what was copied from a page: right after
  /// it's copied, until it's pasted once, and always with the lasso.
  bool get offersPaste {
    final clips = _clipRepository;
    return clips?.clip != null &&
        !hasSelection &&
        (clips!.isNew || tool == EditorTool.lasso);
  }

  /// The selected text, when it's selected alone, so it can be edited.
  PageText? get selectedText {
    final selected = _selectionPage?.selection.value;
    if (selected == null ||
        selected.strokes.isNotEmpty ||
        selected.images.isNotEmpty ||
        selected.texts.length != 1) {
      return null;
    }
    return selected.texts.single;
  }

  /// The selected image, when it's selected alone, without ink, so it can
  /// be cropped.
  PageImage? get selectedImage {
    final selected = _selectionPage?.selection.value;
    if (selected == null ||
        selected.strokes.isNotEmpty ||
        selected.texts.isNotEmpty ||
        selected.images.length != 1) {
      return null;
    }
    return selected.images.single;
  }

  /// Whether a finger is dragging the selection, so it mustn't scroll the
  /// page as well.
  bool get dragsWithFinger => switch (_gesture) {
    final _SelectionDrag drag => !drag.isPen,
    _ => false,
  };

  /// The color of the selected ink or text, or of the first if there are
  /// several. Null if neither is selected.
  int? get selectionColor {
    final selected = _selectionPage?.selection.value;
    return selected?.strokes.firstOrNull?.stroke.color ??
        selected?.texts.firstOrNull?.color;
  }

  /// Where the tool bars are, and what's on them.
  ToolBars get toolBars => _toolBars;

  /// The picked tool, or while a pen's side button is held, the one picked
  /// for it.
  EditorTool get tool => _buttonTool ?? _tools.tool;

  /// The tool in use while a pen's side button is held down.
  EditorTool? _buttonTool;

  /// The tool a pen uses while the button on its side is held; null to
  /// keep the picked tool.
  EditorTool? get penButton => _tools.penButton;

  void setPenButton(EditorTool? tool) {
    _tools = _tools.withPenButton(tool);
    notifyListeners();
    _saveTools();
  }

  /// Starts or stops using the pen button's tool, as [pointer] touches.
  void _useButtonTool(InkPointer pointer) {
    final held = pointer.isPen && pointer.sideButton ? _tools.penButton : null;
    if (held == _buttonTool) return;
    _buttonTool = held;
    notifyListeners();
  }

  void _dropButtonTool() {
    if (_buttonTool == null) return;
    _buttonTool = null;
    notifyListeners();
  }

  /// The picked tool's size, in page points.
  double get toolSize => _tools.sizeOf(tool);

  /// The picked tool's color as 32-bit ARGB, or null if it has none.
  int? get toolColor => _tools.colorOf(tool);

  /// [tool]'s size, in page points, whether it's picked or not.
  double sizeOf(EditorTool tool) => _tools.sizeOf(tool);

  /// [tool]'s color as 32-bit ARGB, or null if it has none.
  int? colorOf(EditorTool tool) => _tools.colorOf(tool);

  /// Whether the next touch on a page picks the color of the ink there.
  bool get pickingColor => _pickingColor;

  /// Colors used lately, most recent first, as 32-bit ARGB.
  List<int> get recentColors => _colors.recents;

  /// Colors the user keeps, in the order they were added.
  List<int> get favoriteColors => _colors.favorites;

  /// The shape the shapes tool draws.
  ShapeKind get shape => _tools.shape;

  /// Whether [tool] draws only straight lines.
  bool drawsStraight(EditorTool tool) => _tools.straight.contains(tool);

  /// Whether holding still at the end of a stroke makes it a neat shape,
  /// and for how long to hold.
  bool get holdForShapes => _tools.holdForShapes;
  Duration get holdTime => _tools.holdTime;

  /// Whether the eraser removes whole strokes rather than parts of them.
  bool get eraseWholeStrokes => _tools.eraseWholeStrokes;

  /// Fires when a pen is used for the first time and finger drawing turns
  /// off, so the screen can explain why fingers stopped drawing.
  Stream<void> get onPenFirstUsed => _penFirstUsed.stream;

  /// Fires when the text tool taps [page] at [at], in page points, to type
  /// text there, or to change [text], which is then selected.
  Stream<({PageInk page, Offset at, PageText? text})> get onTextWanted =>
      _textWanted.stream;
  final _textWanted =
      StreamController<({PageInk page, Offset at, PageText? text})>.broadcast();

  /// Puts text saying [content] on [page] where the text tool tapped, [at],
  /// in its size and color, and selects it, in one undo step.
  void addTypedText(PageInk page, Offset at, String content, {TextLook? look}) {
    final said = content.trimRight();
    if (said.trim().isEmpty || _disposed || !_pages.contains(page)) return;
    _cancelGesture();
    _deselect();
    final size = toolSize;
    final height = size * textLineHeight;
    var text = PageText(
      id: _uuid.v7(),
      pageId: page.pageId,
      content: said,
      font: _text.font,
      fontSize: size,
      color: toolColor!,
      look: look,
      // The tap is in the middle of the first line.
      x: at.dx.clamp(0, page.width),
      y: (at.dy - height / 2).clamp(0, page.height),
      width: 1,
      height: height,
      addedAt: _clock(),
    );
    // Moved left if the page is too narrow there for its longest line.
    final wanted = unwrappedWidth(text) + 1;
    if (text.x + wanted > page.width) {
      text = text.copyWith(x: math.max(0, page.width - wanted));
    }
    text = _widened(text, page, text.x + 1);
    final change = PageChange(addedTexts: [text]);
    _show(change);
    _commit(change);
    page.select(const {}, textIds: {text.id});
    _selectionPage = page;
    _justDrawnShape = false;
    notifyListeners();
  }

  /// Puts text saying [content] from elsewhere, such as a web page or
  /// another app, on [page], centered on [center], in page points, as far as
  /// the page allows, or under the text that's there already. It has the text
  /// tool's size, color and font, its lines wrap at [_textBlockWidth] of the
  /// page's width, and it's selected, in one undo step. Returns what the page
  /// has no room for, for [addPagesOfText]: empty if it all fits. With [link],
  /// a tap on it goes there.
  String addTextBlock(
    PageInk page,
    Offset center,
    String content, {
    PageLink? link,
  }) {
    final said = content.trimRight();
    if (said.isEmpty || _disposed || !_pages.contains(page)) return '';
    _cancelGesture();
    _deselect();
    final size = _tools.sizeOf(EditorTool.text);
    final whole = PageText(
      id: _uuid.v7(),
      pageId: page.pageId,
      content: said,
      font: _text.font,
      fontSize: size,
      color: _tools.colorOf(EditorTool.text)!,
      x: 0,
      y: 0,
      width: page.width * _textBlockWidth,
      height: size * textLineHeight,
      link: link,
      addedAt: _clock(),
    );
    // As narrow as its longest line, when that's narrower.
    final (text: start, :rest) = firstLines(
      whole.copyWith(width: math.min(whole.width, unwrappedWidth(whole) + 1)),
      page.height * _textBlockHeight,
    );
    final text = _underTexts(
      page,
      start.copyWith(
        x: (center.dx - start.width / 2).clamp(
          0,
          math.max(0, page.width - start.width),
        ),
        y: (center.dy - start.height / 2).clamp(
          0,
          math.max(0, page.height - start.height),
        ),
      ),
    );
    final change = PageChange(addedTexts: [text]);
    _show(change);
    _commit(change);
    page.select(const {}, textIds: {text.id});
    _selectionPage = page;
    _justDrawnShape = false;
    notifyListeners();
    return rest;
  }

  /// [text] moved down until it's over none of the texts on [page], so one sum
  /// after another from the calculator can be read. Where it was if there's no
  /// room under them.
  static PageText _underTexts(PageInk page, PageText text) {
    var place = text.frame;
    final others = [for (final other in page.texts.value) other.bounds]
      ..sort((a, b) => a.top.compareTo(b.top));
    for (final other in others) {
      if (other.overlaps(place)) {
        place = place.translate(0, other.bottom - place.top);
      }
    }
    return place.bottom > page.height ? text : text.copyWith(y: place.top);
  }

  /// Puts a [table] with [cells] on [page], centered on [center], in page
  /// points, as wide as text from elsewhere, and selects it, in one undo
  /// step.
  void addTable(
    PageInk page,
    Offset center,
    List<List<String>> cells,
    PageTable table,
  ) {
    if (cells.isEmpty || _disposed || !_pages.contains(page)) return;
    _cancelGesture();
    _deselect();
    final width = page.width * _textBlockWidth;
    final sized = fitted(
      PageText(
        id: _uuid.v7(),
        pageId: page.pageId,
        content: PageTable.contentOf(cells),
        font: _text.font,
        fontSize: _tools.sizeOf(EditorTool.text),
        color: _tools.colorOf(EditorTool.text)!,
        x: 0,
        y: 0,
        width: width,
        height: table.rowHeight,
        table: table,
        addedAt: _clock(),
      ),
    );
    final text = sized.copyWith(
      x: (center.dx - width / 2).clamp(0, page.width - width),
      y: (center.dy - sized.height / 2).clamp(
        0,
        math.max(0, page.height - sized.height),
      ),
    );
    final change = PageChange(addedTexts: [text]);
    _show(change);
    _commit(change);
    page.select(const {}, textIds: {text.id});
    _selectionPage = page;
    _justDrawnShape = false;
    notifyListeners();
  }

  /// Makes the selected table say [cells] and look like [table].
  void editTable(List<List<String>> cells, PageTable table) {
    if (cells.isEmpty) return;
    _changeText(
      (text) =>
          text.copyWith(content: PageTable.contentOf(cells), table: table),
    );
  }

  /// The text of every page as it is now, by page ID.
  Future<Map<String, List<PageText>>> _everyText() async {
    await _saving;
    final texts = await _pageRepository.getTextsByPage(notebookId);
    return {
      for (final page in _pages)
        page.pageId: page.isLoaded
            ? page.texts.value
            : texts[page.pageId] ?? const [],
    };
  }

  /// Puts [to] in place of [find] in everything typed in the notebook, in
  /// one undo step. Returns how many places that were, on how many pages.
  /// Handwriting, pictures and the PDF's own words stay as they are.
  Future<({int places, int pages})> replaceTyped(
    String find,
    String to, {
    bool matchCase = false,
    bool wholeWords = false,
  }) async {
    final texts = await _everyText();
    if (_disposed) return (places: 0, pages: 0);
    final before = <PageText>[];
    final after = <PageText>[];
    var places = 0;
    for (final page in _pages) {
      for (final text in texts[page.pageId] ?? const <PageText>[]) {
        final (:content, :look, :count) = replaceWords(
          text.content,
          text.look,
          find: find,
          to: to,
          matchCase: matchCase,
          wholeWords: wholeWords,
        );
        if (count == 0) continue;
        places += count;
        before.add(text);
        if (content.trim().isEmpty && text.table == null) continue;
        final changed = text.copyWith(content: content, look: () => look);
        // Lines that weren't wrapped still aren't, if the page has room.
        final wasWhole =
            text.table == null &&
            !text.isNote &&
            unwrappedWidth(text) <= text.width;
        after.add(
          wasWhole
              ? _widened(changed, page, text.x + text.width)
              : fitted(changed),
        );
      }
    }
    if (before.isNotEmpty) {
      _cancelGesture();
      _deselect();
      final change = PageChange(addedTexts: after, removedTexts: before);
      _show(change);
      _commit(change);
      notifyListeners();
    }
    return (
      places: places,
      pages: {for (final text in before) text.pageId}.length,
    );
  }

  /// Lists the notebook's bookmarks, titles and headings on a page at its
  /// start, each leading to its page, or lists them anew where it was made
  /// before, also when some are gone. Returns the page's index, or null if
  /// there's nothing to list.
  Future<int?> makeContents() async {
    final texts = await _everyText();
    if (_disposed || _pages.isEmpty) return null;
    List<PageText> on(PageInk page) => texts[page.pageId] ?? const [];
    final isContents = {
      for (final page in _pages)
        if (isContentsPage(on(page), notebookId)) page,
    };
    List<ContentsEntry> list() => contentsOf([
      for (final (index, page) in _pages.indexed)
        if (!isContents.contains(page))
          (index: index, bookmark: page.bookmark.value, texts: on(page)),
    ], bookmarkName: bookmarkName);
    final count = list().length;
    if (count == 0) return null;

    final like = isContents.firstOrNull ?? _pages.first;
    final rows = math.max(
      1,
      ((like.height * 0.9 - _contentsTop) / _contentsRow).floor(),
    );
    // As many as were there, and more after them if those are too few.
    final sheets = [...isContents];
    while (sheets.length * rows < count) {
      final at = sheets.isEmpty ? 0 : _pages.indexOf(sheets.last) + 1;
      _insertPage(
        at,
        like.paper.template == null ? like.paper : paper.withoutTemplate,
        width: like.width,
        height: like.height,
      );
      sheets.add(_pages[at]);
      isContents.add(_pages[at]);
    }

    // With the pages' numbers as they are now.
    final entries = list();
    _cancelGesture();
    _deselect();
    final added = <PageText>[];
    for (final (i, sheet) in sheets.indexed) {
      if (i * rows >= entries.length) break;
      added.addAll(
        _contentsOn(sheet, entries.skip(i * rows).take(rows).toList()),
      );
    }
    final change = PageChange(
      addedTexts: added,
      removedTexts: [
        for (final sheet in sheets) ...madeForContents(on(sheet), notebookId),
      ],
    );
    _show(change);
    _commit(change);
    final index = _pages.indexOf(sheets.first);
    _currentPage = index;
    notifyListeners();
    return index;
  }

  static const _contentsLetters = 14.0;
  static const _contentsRow = _contentsLetters * textLineHeight * 1.35;
  static const _contentsTop = 96.0;

  /// The title and [entries] of a contents page on [sheet]: what each is
  /// called, and its page's number at the right.
  List<PageText> _contentsOn(PageInk sheet, List<ContentsEntry> entries) {
    final color = textOn(Color(sheet.paper.color)).toARGB32();
    final edge = sheet.width * 0.1;
    // Each a little after the one before, which keeps them in order.
    var added = _clock();
    PageText text(
      String content, {
      required double x,
      required double y,
      double size = _contentsLetters,
      TextLook? look,
      PageLink? link,
    }) {
      final text = PageText(
        id: _uuid.v7(),
        pageId: sheet.pageId,
        content: content,
        font: _text.font,
        fontSize: size,
        color: color,
        x: x,
        y: y,
        width: 1,
        height: size * textLineHeight,
        look: look,
        link: link,
        addedAt: added = added.add(const Duration(microseconds: 1)),
      );
      return fitted(text.copyWith(width: unwrappedWidth(text) + 1));
    }

    final right = sheet.width - edge;
    return [
      text(
        contentsTitle,
        x: edge,
        y: 48,
        look: const TextLook(lines: [LineLook(size: LineSize.title)]),
      ),
      for (final (i, (:index, :name, :level)) in entries.indexed)
        ...() {
          final y = _contentsTop + i * _contentsRow;
          final x = edge + level * _contentsLetters * 1.5;
          final link = PageLink(
            notebookId: notebookId,
            pageId: _pages[index].pageId,
          );
          PageText number() => text('${index + 1}', x: 0, y: y, link: link);
          final room = right - number().width - _contentsLetters - x;
          var entry = text(name, x: x, y: y, link: link);
          // One line for each, however long it is.
          for (
            var letters = name.characters;
            entry.width > room && letters.length > 1;
          ) {
            final fits = (letters.length * room / entry.width).floor();
            letters = letters.take(fits.clamp(1, letters.length - 1));
            entry = text('$letters…', x: x, y: y, link: link);
          }
          final last = number();
          return [entry, last.copyWith(x: right - last.width)];
        }(),
    ];
  }

  /// Puts a sticky note saying [content] on [page], centered on [center], in
  /// page points, as far as the page allows, and selects it.
  void addNote(PageInk page, Offset center, String content) {
    final said = content.trim();
    if (said.isEmpty || _disposed || !_pages.contains(page)) return;
    _cancelGesture();
    _deselect();
    final note = fitted(
      PageText(
        id: _uuid.v7(),
        pageId: page.pageId,
        content: said,
        fontSize: _noteLetters,
        color: _noteColor,
        x: 0,
        y: 0,
        width: 1,
        height: 1,
        look: TextLook.note,
        addedAt: _clock(),
      ),
    );
    final half = note.width / 2;
    final text = note.copyWith(
      x: (center.dx - half).clamp(0, page.width - note.width),
      y: (center.dy - half).clamp(0, math.max(0, page.height - note.height)),
    );
    final change = PageChange(addedTexts: [text]);
    _show(change);
    _commit(change);
    page.select(const {}, textIds: {text.id});
    _selectionPage = page;
    _justDrawnShape = false;
    notifyListeners();
  }

  /// The yellow of sticky notes, and the size of letters that makes their
  /// sign easy to tap.
  static const _noteColor = 0xFFFFD54F;
  static const _noteLetters = 18.0;

  /// How far beside a sticky note's sign a tap still counts, in page points.
  static const _noteReach = 6.0;

  /// Sticky notes the user taps, for the screen to open.
  Stream<({PageInk page, PageText text})> get notesToOpen =>
      _notesToOpen.stream;
  final _notesToOpen =
      StreamController<({PageInk page, PageText text})>.broadcast();

  /// Changes what sticky note [id] on [page] says; it's deleted if that's
  /// nothing.
  void editNote(PageInk page, String id, String content) {
    final before = page.texts.value.where((text) => text.id == id).firstOrNull;
    final said = content.trim();
    if (before == null || before.content == said) return;
    _cancelGesture();
    _deselect();
    final change = PageChange(
      addedTexts: [if (said.isNotEmpty) before.copyWith(content: said)],
      removedTexts: [before],
    );
    _show(change);
    _commit(change);
    notifyListeners();
  }

  /// Adds pages like [after] after it, as many as [content] needs, and puts
  /// it on them as [addTextBlock] does, but selects nothing. Returns the
  /// index of the first and how many there are.
  ({int first, int count}) addPagesOfText(PageInk after, String content) {
    final index = _pages.indexOf(after);
    if (index >= 0) _currentPage = index;
    final first = _currentPage + 1;
    var count = 0;
    for (var rest = content; rest.isNotEmpty; count++) {
      final added = addPage();
      final page = _pages[added];
      rest = addTextBlock(page, Offset(page.width / 2, page.height / 2), rest);
    }
    _deselect();
    notifyListeners();
    return (first: first, count: count);
  }

  /// How much of a page's width and height text from elsewhere takes at
  /// most.
  static const _textBlockWidth = 0.8;
  static const _textBlockHeight = 0.9;

  /// Completes when every change made so far is saved.
  Future<void> get saved => _saving;

  Future<void> setDrawWithFinger(bool value) {
    _drawWithFinger = value;
    notifyListeners();
    return _enqueue(() => _settings.setDrawWithFinger(value));
  }

  bool? _twoPages;

  /// Whether the pages show two side by side, like an open book, where the
  /// screen is wide enough. Unless the user says, only planners made in
  /// spreads do.
  bool get twoPages =>
      _twoPages ??
      _pages.any(
        (page) =>
            (page.paper.template?.side ?? PlannerSide.single) !=
            PlannerSide.single,
      );

  Future<void> setTwoPages(bool value) {
    _twoPages = value;
    notifyListeners();
    return _enqueue(() => _settings.setTwoPages(notebookId, value));
  }

  /// Where each page goes when two show side by side: 0 on the left, 1 on
  /// the right. A planner's spreads keep their sides; other pages pair up
  /// in turn.
  List<int> get pageColumns {
    final columns = <int>[];
    for (final page in _pages) {
      final side = page.paper.template?.side ?? PlannerSide.single;
      final previous = columns.isEmpty ? 1 : columns.last;
      columns.add(switch (side) {
        PlannerSide.left => 0,
        PlannerSide.right => 1,
        PlannerSide.single => previous == 0 ? 1 : 0,
      });
    }
    return columns;
  }

  /// Picks the tool for the next stroke. A stroke being drawn keeps the
  /// tool, color and size it started with, so a palm brushing the tool bar
  /// can't spoil it. Takes over from the hand, if that's picked.
  void setTool(EditorTool tool) {
    if (handPicked) setDrawWithFinger(true);
    if (tool == _tools.tool) return;
    _toolBefore = _tools.tool;
    _deselect();
    _pickingColor = false;
    _tools = _tools.withTool(tool);
    notifyListeners();
    _saveTools();
  }

  /// Sets the picked tool's size, kept within the tool's range.
  /// Gives the picked tool [color], as 32-bit ARGB, if it has a color.
  void setToolColor(int color) => setColorOf(tool, color);

  /// Gives [tool] [color], as 32-bit ARGB, if it has a color.
  void setColorOf(EditorTool tool, int color) {
    if (_tools.colorOf(tool) == null) return;
    _tools = _tools.withColor(tool, color);
    _saveTools();
    _useColor(color);
    notifyListeners();
  }

  /// Makes the next touch on a page pick the color of the ink there: for
  /// the selected ink if there is some, or else for the picked tool.
  void startPickingColor() {
    _cancelGesture();
    _pickingColor = true;
    notifyListeners();
  }

  void cancelPickingColor() {
    if (!_pickingColor) return;
    _pickingColor = false;
    notifyListeners();
  }

  void addFavoriteColor(int color) {
    _colors = _colors.withFavorite(color);
    _saveColors();
    notifyListeners();
  }

  void removeFavoriteColor(int color) {
    _colors = _colors.withoutFavorite(color);
    _saveColors();
    notifyListeners();
  }

  void setToolSize(double size) => setSizeOf(tool, size);

  /// Sets [tool]'s size, kept within its range.
  void setSizeOf(EditorTool tool, double size) {
    _tools = _tools.withSize(tool, size);
    notifyListeners();
    _saveTools();
  }

  /// Whether the icons have their names under them.
  bool get iconNames => _tools.iconNames;

  void setIconNames(bool shown) {
    _tools = _tools.withIconNames(shown);
    notifyListeners();
    _saveTools();
  }

  /// Whether writing makes the sound of its tool on paper.
  bool get writingSound => _tools.writingSound;

  /// How loud writing sounds, from 0 to 1.
  double get writingSoundVolume => _tools.writingSoundVolume;

  void setWritingSound(bool on) {
    _tools = _tools.withWritingSound(on);
    notifyListeners();
    _saveTools();
    _openWritingSound(on);
  }

  /// Whether this editor has the writing sound open.
  bool _writingSoundOpen = false;

  void _openWritingSound(bool open) {
    if (open == _writingSoundOpen || (open && _disposed)) return;
    _writingSoundOpen = open;
    final sound = _writingSound;
    if (sound == null) return;
    unawaited(open ? sound.open() : sound.close());
  }

  void setWritingSoundVolume(double volume) {
    _tools = _tools.withWritingSoundVolume(volume);
    notifyListeners();
    _saveTools();
  }

  /// The sound [tool] makes on paper, if it writes.
  static WritingSoundKind? writingSoundOf(StrokeTool tool) => switch (tool) {
    StrokeTool.pencil => WritingSoundKind.pencil,
    StrokeTool.pen ||
    StrokeTool.fineliner ||
    StrokeTool.fountain ||
    StrokeTool.calligraphy => WritingSoundKind.pen,
    StrokeTool.brush ||
    StrokeTool.marker ||
    StrokeTool.highlighter => WritingSoundKind.marker,
    StrokeTool.line ||
    StrokeTool.pencilLine ||
    StrokeTool.highlighterLine ||
    StrokeTool.tape ||
    StrokeTool.washi => null,
  };

  /// How much [tool] steadies its lines: 0, not at all, to 1.
  double steadinessOf(EditorTool tool) => _tools.steadinessOf(tool);

  void setSteadinessOf(EditorTool tool, double amount) {
    _tools = _tools.withSteadiness(tool, amount);
    notifyListeners();
    _saveTools();
  }

  /// The kind of ink [tool] draws with.
  StrokeTool? kindOf(EditorTool tool) => _tools.strokeToolOf(tool);

  void setKind(EditorTool tool, StrokeTool kind) {
    _tools = _tools.withKind(tool, kind);
    notifyListeners();
    _saveTools();
  }

  /// The pattern printed on new tape; null for plain.
  TapePattern? get tapePattern => _tools.tapePattern;

  /// Whether highlighting on a PDF page snaps to its text.
  bool get snapHighlights => _tools.snapHighlights;

  void setSnapHighlights(bool snap) {
    _tools = _tools.withSnapHighlights(snap);
    notifyListeners();
    _saveTools();
  }

  /// How round new tape's ends are: 0 cut square, 1 a half circle.
  double get tapeRoundEnds => _tools.tapeRoundEnds;

  void setTapeRoundEnds(double round) {
    _tools = _tools.withTapeRoundEnds(round);
    notifyListeners();
    _saveTools();
  }

  /// Prints [pattern] on new tape. A pattern makes it decorate, rather
  /// than hide what's under it, until that's switched back.
  void setTapePattern(TapePattern? pattern) {
    _tools = _tools.withTapePattern(pattern);
    notifyListeners();
    _saveTools();
  }

  /// [tool]'s saved sizes, smallest first.
  List<double> pinnedSizesOf(EditorTool tool) => _tools.pinnedSizesOf(tool);

  /// Saves [tool]'s size now, to pick again with one tap.
  void pinSize(EditorTool tool) {
    _tools = _tools.withPinnedSize(tool, sizeOf(tool));
    notifyListeners();
    _saveTools();
  }

  void unpinSize(EditorTool tool, double size) {
    _tools = _tools.withoutPinnedSize(tool, size);
    notifyListeners();
    _saveTools();
  }

  /// Moves the tool bar [which], or changes what it shows besides its
  /// buttons.
  void setToolBar(WhichToolBar which, ToolBarPreferences value) =>
      _setToolBars(_toolBars.withBar(which, value));

  /// Switches the second tool bar on or off.
  void setSecondToolBar(bool on) => _setToolBars(_toolBars.withSecond(on));

  void _setToolBars(ToolBars value) {
    _toolBars = value;
    notifyListeners();
    _tellWritingChange(value);
    _enqueue(() => _settings.setToolBars(value));
  }

  /// The tool picked before the one picked now, for switching back.
  EditorTool? _toolBefore;

  /// Picks [tool], or the tool picked before it if it's picked already, as
  /// for a quick touch that switches to the eraser and back.
  void switchTool(EditorTool tool) => setTool(
    _tools.tool == tool && !handPicked ? _toolBefore ?? EditorTool.pen : tool,
  );

  /// Picks the tool picked before the one picked now.
  void switchToToolBefore() {
    if (_toolBefore case final tool?) setTool(tool);
  }

  /// What touches with several fingers, or a held finger, do.
  QuickTouches get quickTouches => _tools.quickTouches;

  void setQuickTouch(QuickTouch touch, QuickTouchAction action) {
    _tools = _tools.withQuickTouch(touch, action);
    notifyListeners();
    _saveTools();
  }

  /// The pens the user saved as favorites.
  List<FavoritePen> get favoritePens => _tools.favorites;

  /// Saves the picked tool as it is now as a favorite pen, and puts it on
  /// the tool bar. Returns it; null if it can't be a favorite, is saved
  /// already, or there's no room.
  FavoritePen? saveFavoritePen() {
    final tool = _tools.tool;
    if (!FavoritePen.canBeFavorite(tool)) return null;
    final pen = _tools.favoriteOf(tool, _uuid.v4());
    final next = _tools.withFavorite(pen);
    if (identical(next, _tools)) return null;
    _tools = next;
    _saveTools();
    setToolBarButtons(WhichToolBar.first, [
      ..._toolBars.first.buttons,
      ToolBarButton.favorite(pen.id),
    ]);
    return pen;
  }

  /// Picks [pen]'s tool, set just as [pen] is.
  void useFavoritePen(FavoritePen pen) {
    if (handPicked) setDrawWithFinger(true);
    if (pen.tool != _tools.tool) _toolBefore = _tools.tool;
    _deselect();
    _pickingColor = false;
    _tools = _tools.withFavoriteUsed(pen);
    notifyListeners();
    _saveTools();
  }

  /// Whether [pen] is what draws now.
  bool isUsingFavorite(FavoritePen pen) =>
      !handPicked && _buttonTool == null && _tools.isUsing(pen);

  /// Deletes the favorite pen [id], and takes it off the tool bars.
  void deleteFavoritePen(String id) {
    _tools = _tools.withoutFavorite(id);
    _saveTools();
    _setToolBars(_toolBars.withoutFavorite(id));
  }

  /// Puts [buttons] on the tool bar [which], in their order, unless that
  /// leaves the first one without a tool. Those on the other bar move here.
  /// A tool taken off the bars while picked gives way to the first one on
  /// them.
  void setToolBarButtons(WhichToolBar which, List<ToolBarButton> buttons) {
    if (_toolBars.withButtons(which, buttons) case final bars?) {
      setToolBarsFilled(bars);
    }
  }

  /// Changes what's on the tool bars to what's on [bars].
  void setToolBarsFilled(ToolBars bars) {
    final tools = [
      for (final bar in bars.shown)
        for (final button in bars.at(bar).buttons) ?button.tool,
    ];
    if (!tools.contains(_tools.tool)) {
      _deselect();
      _tools = _tools.withTool(tools.first);
      _saveTools();
    }
    _setToolBars(bars);
  }

  void setShape(ShapeKind shape) {
    _tools = _tools.withShape(shape);
    notifyListeners();
    _saveTools();
  }

  /// Makes [tool] draw only straight lines, or freely again.
  void setDrawsStraight(EditorTool tool, bool value) {
    _tools = _tools.withStraight(tool, value);
    notifyListeners();
    _saveTools();
  }

  void setHoldForShapes(bool value) {
    _tools = _tools.withHoldForShapes(value);
    notifyListeners();
    _saveTools();
  }

  void setHoldTime(Duration time) {
    _tools = _tools.withHoldTime(time);
    notifyListeners();
    _saveTools();
  }

  /// What the ruler measures in: what the user picked, or else what's usual
  /// where they are.
  RulerUnit get rulerUnit =>
      _tools.rulerUnit ??
      (_phoneRegion?.usesInches ?? false
          ? RulerUnit.inches
          : RulerUnit.centimeters);

  void setRulerUnit(RulerUnit unit) {
    _tools = _tools.withRulerUnit(unit);
    notifyListeners();
    _saveTools();
  }

  void setEraseWholeStrokes(bool value) {
    _tools = _tools.withEraseWholeStrokes(value);
    notifyListeners();
    _saveTools();
  }

  /// Saves the tool preferences. A slider calls this many times a second,
  /// so saves that haven't started yet are merged into one.
  /// Picks the color of the topmost ink under [pointer]. Bare paper picks
  /// nothing, and picking goes on.
  void _pickColorAt(PageInk page, InkPointer pointer) {
    final at = Offset(pointer.x, pointer.y);
    final sweep = EraserSweep(at, at, pointer.hitRadius);
    final selected = page.selection.value?.strokes ?? const [];
    // Selected ink shows above the rest, and later strokes above earlier.
    final ink = [...page.strokes.value, ...selected].reversed;
    final hit = ink
        .where(
          (rendered) =>
              rendered.bounds.overlaps(sweep.bounds) &&
              touchesStroke(rendered.stroke, sweep),
        )
        .firstOrNull;
    if (hit == null) return;
    _pickingColor = false;
    if (hasSelection) {
      recolorSelection(hit.stroke.color);
    } else {
      setToolColor(hit.stroke.color);
    }
    notifyListeners();
  }

  /// Puts [color] first among the recent colors.
  void _useColor(int color) {
    _colors = _colors.withRecent(color);
    _saveColors();
  }

  void _saveColors() {
    _tellWritingChange(_colors);
    if (_colorsSaveQueued) return;
    _colorsSaveQueued = true;
    _enqueue(() {
      _colorsSaveQueued = false;
      return _settings.setColorPreferences(_colors);
    });
  }

  void _saveTools() {
    _tellWritingChange(_tools);
    if (_toolsSaveQueued) return;
    _toolsSaveQueued = true;
    _enqueue(() {
      _toolsSaveQueued = false;
      return _settings.setToolPreferences(_tools);
    });
  }

  void _tellWritingChange(Object value) =>
      _settings.tellWritingChange((by: this, value: value));

  /// Takes over what a notebook open beside this one changed: all of them
  /// write with the same pens, colors and tool bar, and the one saved last
  /// would undo the others' changes. Each keeps the tool it has picked, so
  /// one can have a highlighter while the other has a pen.
  void _onWritingChange(WritingChange change) {
    if (change.by == this || _disposed) return;
    switch (change.value) {
      case final ToolPreferences tools:
        _tools = tools.withTool(_tools.tool);
        _openWritingSound(_tools.writingSound);
      case final ColorPreferences colors:
        _colors = colors;
      case final TextPreferences text:
        if (!text.auto) _forgetUnread();
        _readyFonts([?text.font]);
        _text = text;
      case final ToolBars toolBars:
        _toolBars = toolBars;
      case penFound:
        _penDetected = true;
        // The hand that writes there may rest on this one.
        if (_drawWithFinger) unawaited(setDrawWithFinger(false));
    }
    notifyListeners();
  }

  /// Notes which page is being viewed.
  void setCurrentPage(int index) {
    if (index == _currentPage || index < 0 || index >= _pages.length) return;
    _currentPage = index;
    _readLinksNear(index);
    unawaited(_loadPagesNeeded());
    notifyListeners();
  }

  /// How many pages on each side of the one in view are read before they're
  /// scrolled to.
  static const pagesReadAhead = 3;

  /// How many pages keep what's on them once they're read, the last ones
  /// needed, so scrolling back to them stays smooth. The others let go of
  /// it, so a long notebook doesn't fill the memory.
  static const pagesKept = 24;

  /// How many places show each page now, such as the notebook's view and
  /// "All pages".
  final _showing = <PageInk, int>{};

  /// The pages read that aren't let go of yet, the last needed last.
  final _kept = <PageInk>{};

  /// The pages that couldn't be read when they were last tried.
  final _failed = <PageInk>{};

  /// The changes saved since the page being read was asked for, which it's
  /// read without; null when none is being read.
  List<PageChange>? _changedWhileRead;
  bool _loadingPages = false;

  /// Says that [page] is on screen somewhere, so what's on it is read, and
  /// kept until as many calls of [stopShowing].
  void startShowing(PageInk page) {
    _showing[page] = (_showing[page] ?? 0) + 1;
    if (page.isLoaded) {
      _keep(page);
    } else {
      // Tried again each time it comes into view.
      _failed.remove(page);
      unawaited(_loadPagesNeeded());
    }
  }

  /// Says that a place that showed [page] no longer does.
  void stopShowing(PageInk page) {
    final places = _showing.remove(page) ?? 0;
    if (places > 1) _showing[page] = places - 1;
  }

  /// Reads the pages needed one at a time, the most needed first: while one
  /// is read, scrolling may make others more needed.
  Future<void> _loadPagesNeeded() async {
    if (_loadingPages || !_pagesLoaded) return;
    _loadingPages = true;
    try {
      for (
        var page = _mostNeeded();
        page != null && !_disposed;
        page = _mostNeeded()
      ) {
        await _load(page);
      }
    } finally {
      _loadingPages = false;
    }
  }

  /// The page to read next: one on screen, or else around the one in view,
  /// the nearest first; null when they're all read.
  PageInk? _mostNeeded() {
    PageInk? most;
    var leastAway = double.infinity;
    for (final (i, page) in _pages.indexed) {
      if (page.isLoaded || _failed.contains(page) || !_isNeeded(page, i)) {
        continue;
      }
      final around = (i - _currentPage).abs();
      final away = _showing.containsKey(page) ? around : _pages.length + around;
      if (away < leastAway) {
        most = page;
        leastAway = away.toDouble();
      }
    }
    return most;
  }

  /// Whether [page], at [index], is on screen, or may be soon, as those read
  /// while the notebook opens will be.
  bool _isNeeded(PageInk page, int index) =>
      !_pagesLoaded ||
      _showing.containsKey(page) ||
      (index - _currentPage).abs() <= pagesReadAhead;

  /// Reads what's on [page].
  Future<void> _load(PageInk page) async {
    // Read in line with the changes being saved, so it has all those made
    // before now, and [_save] notes the ones after.
    final since = _changedWhileRead = [];
    PageContent? content;
    await _enqueue(
      () async => content = await _pageRepository.getContent(page.pageId),
    );
    final ink = [
      for (final stroke in content?.strokes ?? const <Stroke>[])
        RenderedStroke(stroke),
    ];
    final built = await _buildShapes(ink, page);
    _changedWhileRead = null;
    // The page may have been deleted, or the editor closed, meanwhile.
    if (!built || _disposed || !_pages.contains(page)) return;
    if (content case final content?) {
      page.load(
        ink: ink,
        images: content.images,
        texts: content.texts,
        since: since,
      );
      // The eraser may be on it already.
      if (_gesture case _Erase(:final change)) page.apply(change);
      _keep(page);
    } else {
      _failed.add(page);
      page.unreadable.value = true;
    }
  }

  /// Builds the shapes of [ink], on [page], a little at a time, so scrolling
  /// goes on smoothly meanwhile: a full page's take as long as a few frames.
  /// Gives up, and returns false, if the page is scrolled past before.
  Future<bool> _buildShapes(List<RenderedStroke> ink, PageInk page) async {
    var points = 0;
    for (final stroke in ink) {
      stroke.buildShapes();
      points += stroke.stroke.points.length;
      if (points < _pointsAtOnce) continue;
      points = 0;
      await Future<void>.delayed(Duration.zero);
      if (_disposed || !_isNeeded(page, _pages.indexOf(page))) return false;
    }
    return true;
  }

  /// How many points of ink are made into shapes at a time: a few
  /// milliseconds' work.
  static const _pointsAtOnce = 1500;

  /// Notes that [page] was just needed, and lets go of what's on those last
  /// needed longest ago.
  void _keep(PageInk page) {
    _kept
      ..remove(page)
      ..add(page);
    if (_kept.length <= pagesKept) return;
    final near = {
      for (
        var i = math.max(0, _currentPage - pagesReadAhead);
        i <= _currentPage + pagesReadAhead && i < _pages.length;
        i++
      )
        _pages[i],
    };
    for (final page in [..._kept]) {
      if (_kept.length <= pagesKept) return;
      if (_showing.containsKey(page) ||
          near.contains(page) ||
          page == _selectionPage ||
          page == _gesture?.page ||
          _unreadOn(page).isNotEmpty) {
        continue;
      }
      _kept.remove(page);
      page.unload();
    }
  }

  /// All that's on [page] as it is now, read for this if it isn't loaded.
  Future<PageContent> contentOf(PageInk page) async {
    if (!page.isLoaded) {
      // With the changes still being saved.
      await _saving;
      return _pageRepository.getContent(page.pageId);
    }
    return (
      strokes: [for (final rendered in page.allStrokes) rendered.stroke],
      images: page.images.value,
      texts: page.texts.value,
    );
  }

  /// Each PDF page's links, by page ID, read as the page comes into view.
  final _pdfLinks = <String, List<PdfPageLink>>{};

  /// Web addresses a tapped PDF link goes to, for the screen to offer.
  final _webLinks = StreamController<Uri>.broadcast();
  Stream<Uri> get webLinks => _webLinks.stream;

  /// Starts reading the links of the PDF pages around [index], so a tap on
  /// one can follow it.
  void _readLinksNear(int index) {
    for (var i = index - 1; i <= index + 2; i++) {
      if (i >= 0 && i < _pages.length) _readLinks(_pages[i]);
    }
  }

  void _readLinks(PageInk page) {
    final pdfPage = page.pdfPage;
    if (pdfPage == null || _pdfLinks.containsKey(page.pageId)) return;
    _pdfLinks[page.pageId] = const [];
    pdfPage.links().then(
      (links) => _pdfLinks[page.pageId] = links,
      onError: (Object error, StackTrace stackTrace) {
        _report(error, stackTrace);
        return const <PdfPageLink>[];
      },
    );
  }

  /// The link of [page]'s PDF at [at], if any.
  PdfPageLink? _pdfLinkAt(PageInk page, Offset at) {
    for (final link in _pdfLinks[page.pageId] ?? const <PdfPageLink>[]) {
      // A little slack around small links, for fingers.
      if (link.areas.any((area) => area.inflate(2).contains(at))) return link;
    }
    return null;
  }

  /// Goes where [link], on [page], leads: to the notebook page showing the
  /// PDF page it names, or offers its web address.
  void _followPdfLink(PageInk page, PdfPageLink link) {
    if (link.url case final url?) {
      _webLinks.add(url);
      return;
    }
    final fileId = page.pdf?.fileId;
    final target = link.page;
    if (fileId == null || target == null) return;
    final index = _pages.indexWhere(
      (other) => other.pdf?.fileId == fileId && other.pdf?.index == target,
    );
    if (index >= 0) _pagesToShow.add((index: index, inPlaceOf: null));
  }

  final PageDesignRepository? _designRepository;
  StreamSubscription<List<PageDesign>>? _designsSubscription;
  List<PageDesign> _designs = const [];

  /// The pages the user saved as designs, oldest first.
  List<PageDesign> get designs => _designs;

  /// Whether the page being viewed can be saved as a design: not a PDF's.
  bool get canSaveDesign =>
      _designRepository != null &&
      _pages.isNotEmpty &&
      _pages[_currentPage].pdf == null;

  /// Saves the page being viewed as a design called [name], with all that's
  /// on it, to use again for new pages and notebooks. Returns null if there
  /// are as many designs as can be kept, or the page can't be one.
  Future<PageDesign?> savePageAsDesign(String name) async {
    final repository = _designRepository;
    if (repository == null || !canSaveDesign) return null;
    final page = _pages[_currentPage];
    final content = await contentOf(page);
    final files = <String, DesignFile>{};
    for (final image in content.images) {
      if (files.containsKey(image.fileId)) continue;
      final file = await _imageRepository.readFile(image.fileId);
      files[image.fileId] = (bytes: file.bytes, name: file.name);
    }
    return repository.save(
      name: name,
      paper: page.paper,
      width: page.width,
      height: page.height,
      strokes: content.strokes,
      texts: content.texts,
      images: content.images,
      files: files,
    );
  }

  /// Adds a page made from [design] after the one being viewed, makes it
  /// the page being viewed, and returns its index. A binder planner's page
  /// keeps its tabs.
  Future<int?> addPageFromDesign(PageDesign design) async {
    final repository = _designRepository;
    if (repository == null) return null;
    final pageId = _uuid.v7();
    final change = await repository.contentFor(
      design,
      notebookId: notebookId,
      pageId: pageId,
      images: _imageRepository,
    );
    if (_disposed) return null;
    final current = _pages.isEmpty ? null : _pages[_currentPage];
    final template = current?.paper.template;
    final index = _insertPage(
      current == null ? 0 : _currentPage + 1,
      template != null && template.binder
          ? design.paper.withTemplate(template.notesPage(template))
          : design.paper,
      width: design.width,
      height: design.height,
      id: pageId,
    );
    // The page comes with them, and adding it isn't undone.
    _show(change);
    _save(change);
    notifyListeners();
    return index;
  }

  /// What's on design [id], to show it.
  Future<PageDesignContent> designContent(String id) async =>
      await _designRepository?.content(id) ?? const PageDesignContent();

  /// Renames design [id].
  Future<void> renameDesign(String id, String name) async =>
      _designRepository?.rename(id, name);

  /// Deletes design [id]. Pages made from it stay as they are.
  Future<void> deleteDesign(String id) async => _designRepository?.delete(id);

  /// Adds a page after the one being viewed, or after the last one if [last],
  /// with the same paper and size, makes it the page being viewed, and
  /// returns its index.
  int addPage({bool last = false}) {
    final index = last ? _pages.length : _currentPage + 1;
    final before = _pages.isEmpty ? null : _pages[index - 1];
    final paper = before?.paper ?? const PagePaper();
    final template = paper.template;
    return _insertPage(
      before == null ? 0 : index,
      // A planner's page added for notes doesn't repeat its date; a binder
      // planner's keeps its cover and tabs.
      template != null && template.binder
          ? paper.withTemplate(template.notesPage(template))
          : paper.withoutTemplate,
      width: before?.width,
      height: before?.height,
    );
  }

  /// Adds a page of [paper] at [index], makes it the page being viewed, and
  /// returns its index.
  int _insertPage(
    int index,
    PagePaper paper, {
    double? width,
    double? height,
    String? id,
  }) {
    final page = NotebookPage(
      id: id ?? _uuid.v7(),
      notebookId: notebookId,
      position: index,
      paper: paper,
      width: width ?? NotebookPage.a4Width,
      height: height ?? NotebookPage.a4Height,
    );
    _pages = [..._pages]
      ..insert(
        index,
        PageInk(
          page.id,
          const [],
          paper: page.paper,
          width: page.width,
          height: page.height,
        ),
      );
    _currentPage = index;
    notifyListeners();
    _savePages(() => _pageRepository.insertPage(page));
    return index;
  }

  /// Adds a page of [style] to the end of a binder planner's notes section,
  /// or of the section of the user's tab [section], and turns to it in place
  /// of the page at [from].
  void _addNotesPage(PaperStyle style, {required int from, String? section}) {
    var last = -1;
    for (final (i, page) in _pages.indexed) {
      final kind = page.paper.template?.kind;
      if ((kind == PlannerPageKind.notes || kind == PlannerPageKind.paper) &&
          page.paper.template!.section == section) {
        last = i;
      }
    }
    if (last < 0) return;
    final before = _pages[last];
    final template = before.paper.template!;
    final index = _insertPage(
      last + 1,
      PagePaper(style: style, template: template.notesPage(template)),
      width: before.width,
      height: before.height,
    );
    _pagesToShow.add((index: index, inPlaceOf: from));
  }

  /// Deletes [page] and its ink, which can't be undone. A notebook keeps at
  /// least one page.
  void deletePage(PageInk page) {
    final index = _pages.indexOf(page);
    if (index < 0 || _pages.length < 2) return;
    if (_gesture?.page == page) _cancelGesture();
    if (_selectionPage == page) _deselect();
    _history.forgetPage(page.pageId);
    _saveUndoSoon();
    _pages = [..._pages]..removeAt(index);
    _kept.remove(page);
    _tape.remove(page.pageId);
    if (index < _currentPage || _currentPage == _pages.length) {
      _currentPage--;
    }
    notifyListeners();
    _savePages(() => _pageRepository.deletePage(page.pageId));
    // Its painters stop listening when the screen rebuilds, which is allowed
    // after disposal.
    page.dispose();
  }

  /// Moves the page at [from] to [to], keeping the page being viewed.
  void movePage(int from, int to) {
    if (from == to ||
        from < 0 ||
        to < 0 ||
        from >= _pages.length ||
        to >= _pages.length) {
      return;
    }
    final viewed = _pages[_currentPage];
    _pages = [..._pages];
    _pages.insert(to, _pages.removeAt(from));
    _currentPage = _pages.indexOf(viewed);
    notifyListeners();
    final order = [for (final page in _pages) page.pageId];
    _savePages(() => _pageRepository.reorderPages(notebookId, order));
  }

  /// Deletes [pages], keeping at least one page in the notebook.
  void deletePages(Iterable<PageInk> pages) {
    for (final page in pages.toList()) {
      deletePage(page);
    }
  }

  /// Gives the page being viewed [paper], or [everyPage]. Other pages from
  /// PDFs stay as they are then, as lines would cover what's on them.
  void setPaper(PagePaper paper, {bool everyPage = false}) {
    if (_pages.isEmpty) return;
    final changed = {
      for (final (index, page) in _pages.indexed)
        if (index == _currentPage || everyPage && page.pdf == null)
          if (page.paper != paper) (page..paper = paper).pageId,
    };
    if (changed.isEmpty) return;
    notifyListeners();
    _enqueue(() => _pageRepository.setPaper(changed, paper));
  }

  /// The bookmarked pages, in order: their index, and their bookmark's
  /// name, or "Page" and its number when it has none.
  List<({int index, String name})> get bookmarks => [
    for (final (index, page) in _pages.indexed)
      if (page.bookmark.value case final name?)
        (index: index, name: bookmarkName(index, name)),
  ];

  /// What a bookmark on the page at [index] named [name] is called.
  static String bookmarkName(int index, String name) =>
      name.trim().isEmpty ? 'Page ${index + 1}' : name.trim();

  /// The bookmark of the page at [index]: its name, empty if it has none;
  /// null when it isn't bookmarked.
  String? bookmarkOf(int index) =>
      index >= 0 && index < _pages.length ? _pages[index].bookmark.value : null;

  /// The longest a bookmark's name can be.
  static const maxBookmarkLength = 80;

  /// Bookmarks the page at [index] as [name], empty for no name, or takes
  /// its bookmark away when [name] is null.
  void setBookmark(int index, String? name) {
    if (index < 0 || index >= _pages.length) return;
    final page = _pages[index];
    final kept = name?.trim();
    final saved = kept == null ? null : firstPart(kept, maxBookmarkLength);
    if (page.bookmark.value == saved) return;
    page.bookmark.value = saved;
    notifyListeners();
    _enqueue(() => _pageRepository.setBookmark(page.pageId, saved));
  }

  /// Deletes the selected ink, images and text.
  void deleteSelection() {
    _cancelGesture();
    final page = _selectionPage;
    final selected = page?.selection.value;
    if (page == null || selected == null) return;
    _selectionPage = null;
    _justDrawnShape = false;
    page.selection.value = null;
    final change = PageChange(
      removedStrokes: [
        for (final rendered in selected.strokes) rendered.stroke,
      ],
      removedImages: selected.images,
      removedTexts: selected.texts,
    );
    // Selected strokes are off the page already; the rest leaves it now.
    page.apply(change);
    _commit(change);
    notifyListeners();
  }

  /// Changes the selected ink and text to [color], as 32-bit ARGB. Images
  /// keep their colors.
  void recolorSelection(int color) {
    _cancelGesture();
    final page = _selectionPage;
    final selected = page?.selection.value;
    if (page == null || selected == null || !selectionHasColor) return;
    final before = [for (final rendered in selected.strokes) rendered.stroke];
    final after = [for (final stroke in before) stroke.copyWith(color: color)];
    final texts = [
      for (final text in selected.texts) text.copyWith(color: color),
    ];
    page.replaceSelection(
      after,
      updatedImages: selected.images,
      updatedTexts: texts,
    );
    _commit(
      PageChange(
        addedStrokes: after,
        removedStrokes: before,
        addedTexts: texts,
        removedTexts: selected.texts,
      ),
    );
    _useColor(color);
    notifyListeners();
  }

  /// Changes the selected text to [change] of it, with its frame as high
  /// as its lines then are. Empty text is deleted.
  void _changeText(PageText Function(PageText text) change) {
    _cancelGesture();
    final page = _selectionPage;
    final before = selectedText;
    if (page == null || before == null) return;
    final changed = change(before);
    if (changed.content.trim().isEmpty && changed.table == null) {
      deleteSelection();
      return;
    }
    final after = fitted(changed);
    page.replaceSelection(const [], updatedTexts: [after]);
    _commit(PageChange(addedTexts: [after], removedTexts: [before]));
    notifyListeners();
  }

  /// Changes what the selected text says and how it looks: all of it is
  /// plain without [look].
  void editText(String content, {TextLook? look}) {
    final before = selectedText;
    if (content == before?.content && '$look' == '${before?.look}') return;
    _changeText((text) => text.copyWith(content: content, look: () => look));
  }

  /// The checkbox at [at] on [page], if one of its texts has one there.
  ({String textId, int line})? _checkboxAt(PageInk page, Offset at) {
    for (final text in page.texts.value.reversed) {
      final look = text.look;
      if (look == null ||
          !look.lines.any((line) => line.marker == LineMarker.checkbox) ||
          !text.frame
              .inflate(_checkboxReach)
              .contains(turnedAbout(text.frame.center, at, -text.rotation))) {
        continue;
      }
      final point =
          turnedAbout(text.frame.center, at, -text.rotation) -
          text.frame.topLeft;
      final laidOut = LaidOutText(text);
      final signs = laidOut.signs;
      laidOut.dispose();
      ({String textId, int line})? nearest;
      var closest = double.infinity;
      for (final sign in signs) {
        if (sign.look.marker != LineMarker.checkbox) continue;
        final away = (sign.box.center - point).distance;
        if (away < closest &&
            sign.box.inflate(_checkboxReach).contains(point)) {
          closest = away;
          nearest = (textId: text.id, line: sign.line);
        }
      }
      if (nearest != null) return nearest;
    }
    return null;
  }

  /// How far beside a checkbox a tap still counts, in page points.
  static const _checkboxReach = 6.0;

  /// Ticks the checkbox before [line] of [text] on [page], or unticks it.
  void _tickLine(PageInk page, String id, int line) {
    final before = page.texts.value.where((text) => text.id == id).firstOrNull;
    final look = before?.look;
    if (before == null || look == null || line >= look.lines.length) return;
    _cancelGesture();
    final after = before.copyWith(
      look: () => look.copyWith(
        lines: [
          for (final (i, each) in look.lines.indexed)
            i == line ? each.copyWith(isDone: !each.isDone) : each,
        ],
      ),
    );
    final change = PageChange(addedTexts: [after], removedTexts: [before]);
    _show(change);
    _commit(change);
    notifyListeners();
  }

  /// Makes the selected text a link to [link], or no link if it's null.
  void setTextLink(PageLink? link) {
    if (link == selectedText?.link) return;
    _changeText((text) => text.copyWith(link: () => link));
  }

  /// Links the user follows, for the screen to go where they lead.
  Stream<PageLink> get linksToFollow => _linksToFollow.stream;
  final _linksToFollow = StreamController<PageLink>.broadcast();

  /// Goes where [link] leads.
  void followLink(PageLink link) => _linksToFollow.add(link);

  /// The index of the page of this notebook that [link] leads to, as it is
  /// now, which may not be saved yet; null if it leads elsewhere.
  int? indexOfLink(PageLink link) {
    if (link.pageId == null) return link.notebookId == notebookId ? 0 : null;
    final index = _pages.indexWhere((page) => page.pageId == link.pageId);
    return index < 0 ? null : index;
  }

  /// Where [link] leads in another notebook; null if that's gone.
  Future<({String notebookId, int index})?> placeOfLink(PageLink link) =>
      _pageRepository.placeOf(link);

  /// The pages of notebook [id] that can be linked to.
  Future<List<({String id, String? bookmark})>> pagesToLink(String id) =>
      _pageRepository.pagesToLink(id);

  /// The folders the notebooks are in.
  Future<Library> library() => _settings.library();

  /// Puts the selected text in the font with [key], or in the app's own if
  /// it's null. Text made later gets it too.
  void setTextFont(String? key) {
    setDefaultFont(key);
    if (key == selectedText?.font) return;
    _changeText((text) => text.copyWith(font: () => key));
  }

  /// The language handwriting is read in, and the font new text gets.
  TextPreferences get textPreferences => _text;

  void setDefaultFont(String? key) {
    _readyFonts([?key]);
    _setTextPreferences(_text.withFont(key));
  }

  void setHandwritingLanguage(String language) =>
      _setTextPreferences(_text.withLanguage(language));

  /// Turns on or off that writing becomes text by itself after a pause.
  void setAutoText(bool value) {
    if (!value) _forgetUnread();
    _setTextPreferences(_text.withAuto(value));
  }

  void setAutoTextPause(Duration pause) =>
      _setTextPreferences(_text.withPause(pause));

  /// Fires when writing should have become text, but its language isn't on
  /// the device; once each time the notebook is open.
  Stream<void> get onLanguageMissing => _languageMissing.stream;

  void _setTextPreferences(TextPreferences value) {
    _text = value;
    notifyListeners();
    _tellWritingChange(value);
    _enqueue(() => _settings.setTextPreferences(value));
  }

  /// Takes over the text settings as they're saved, as when the language of
  /// the handwriting was picked outside the notebook.
  Future<void> reloadTextPreferences() async {
    await saved;
    final text = await _settings.textPreferences();
    if (_disposed) return;
    _text = text;
    notifyListeners();
  }

  /// Whether the selection has handwriting to turn into text.
  bool get canConvert =>
      _selectionPage?.selection.value?.strokes.any(
        (rendered) => HandwritingRepository.isWriting(rendered.stroke),
      ) ??
      false;

  /// Whether the picked language is on the device, ready to read.
  Future<bool> canReadHandwriting() =>
      _handwritingRepository.isReady(_text.language);

  /// Downloads the picked language, which needs internet.
  Future<void> downloadHandwriting() =>
      _handwritingRepository.download(_text.language);

  /// What the selected handwriting says. Empty if it can't be read.
  Future<String> readHandwriting() => _handwritingRepository.read([
    for (final rendered
        in _selectionPage?.selection.value?.strokes ?? const <RenderedStroke>[])
      rendered.stroke,
  ], language: _text.language);

  /// Puts typed text saying [content] where the selected handwriting is, as
  /// big as it was and in its color, and selects it, in one undo step.
  /// Highlights, shapes and images that were selected too stay.
  void convertHandwriting(String content) {
    _cancelGesture();
    final page = _selectionPage;
    final writing = [
      for (final rendered
          in page?.selection.value?.strokes ?? const <RenderedStroke>[])
        if (HandwritingRepository.isWriting(rendered.stroke)) rendered.stroke,
    ];
    final said = content.trim();
    if (page == null || writing.isEmpty || said.isEmpty) return;
    final lines = handwritingLines(writing);
    final left = lines.map((line) => line.left).reduce(math.min);
    final top = lines.first.top;
    final right = lines.map((line) => line.right).reduce(math.max);
    final heights = [for (final line in lines) line.height]..sort();
    var text = PageText(
      id: _uuid.v7(),
      pageId: page.pageId,
      content: said,
      font: _text.font,
      fontSize: (heights[heights.length ~/ 2] * _typedShare).clamp(
        _minConvertedSize,
        _maxConvertedSize,
      ),
      color: writing.first.color,
      x: math.max(0, left),
      y: math.max(0, top),
      width: 1,
      height: 1,
      addedAt: _clock(),
    );
    text = _widened(text, page, right);
    page.deselect();
    final change = PageChange(removedStrokes: writing, addedTexts: [text]);
    _show(change);
    _commit(change);
    page.select(const {}, textIds: {text.id});
    notifyListeners();
  }

  /// Notes writing that should become text after a pause.
  void _noteWritten(Stroke stroke) {
    if (!_text.auto || !HandwritingRepository.isWriting(stroke)) return;
    _unread.add(stroke.id);
    _readSoon();
  }

  void _readSoon() {
    _readTimer?.cancel();
    _readTimer = Timer(_text.pause, () => unawaited(_readUnread()));
  }

  void _forgetUnread() {
    _readTimer?.cancel();
    _unread.clear();
  }

  /// The writing on [page] to turn into text, as it is now.
  List<Stroke> _unreadOn(PageInk page) => [
    for (final rendered in page.strokes.value)
      if (_unread.contains(rendered.stroke.id)) rendered.stroke,
  ];

  /// Turns what was written since the last pause into text. If the user goes
  /// on writing meanwhile, it waits for the next pause.
  Future<void> _readUnread() async {
    if (_disposed || _unread.isEmpty) return;
    if (_gesture != null || hasSelection || _reading) return _readSoon();
    final language = _text.language;
    final ids = {..._unread};
    final writing = {for (final page in _pages) page: _unreadOn(page)}
      ..removeWhere((page, strokes) => strokes.isEmpty);
    final read = <PageInk, List<({HandwritingLine line, String text})>>{};
    _reading = true;
    try {
      if (!await _handwritingRepository.isReady(language)) {
        if (_disposed) return;
        _forgetUnread();
        if (!_toldLanguageMissing) _languageMissing.add(null);
        _toldLanguageMissing = true;
        return;
      }
      for (final MapEntry(key: page, value: strokes) in writing.entries) {
        read[page] = await _handwritingRepository.readLines(
          strokes,
          language: language,
        );
      }
    } catch (error, stackTrace) {
      _report(error, stackTrace);
      // It stays as it was written.
      _unread.removeAll(ids);
      return;
    } finally {
      _reading = false;
    }
    // Turned off meanwhile.
    if (_disposed || _unread.isEmpty) return;
    final changed =
        !setEquals(ids, _unread) ||
        writing.entries.any(
          (entry) =>
              _pages.contains(entry.key) &&
              !listEquals(_unreadOn(entry.key), entry.value),
        );
    if (changed || _gesture != null || hasSelection) return _readSoon();
    _unread.clear();
    for (final MapEntry(key: page, value: lines) in read.entries) {
      if (_pages.contains(page)) _typeLines(page, lines, language);
    }
  }

  /// Puts text in place of each of [lines] on [page], in one undo step. A
  /// line that goes on after text made this way is added to that text.
  void _typeLines(
    PageInk page,
    List<({HandwritingLine line, String text})> lines,
    String language,
  ) {
    final removedStrokes = <Stroke>[];
    final removedTexts = <PageText>[];
    final added = <PageText>[];
    for (final (:line, text: said) in lines) {
      // Too big to be writing: a drawing.
      if (line.height > _maxWritingHeight) continue;
      removedStrokes.addAll(line.strokes);
      final earlier = added.where((text) => _continues(text, line, language));
      final before =
          earlier.firstOrNull ??
          page.texts.value
              .where(
                (text) =>
                    !removedTexts.contains(text) &&
                    _continues(text, line, language),
              )
              .firstOrNull;
      PageText text;
      if (before != null) {
        if (!added.remove(before)) removedTexts.add(before);
        final gap = line.left - _typedInkEnds[before.id]!;
        final space =
            _unspaced.contains(language.split('-').first) ||
                gap < line.height * _letterGap
            ? ''
            : ' ';
        text = before.copyWith(content: '${before.content}$space$said');
      } else {
        final own = (line.height * _typedShare).clamp(
          _minConvertedSize,
          _maxConvertedSize,
        );
        // Lines without tall letters measure small. Ones near the size of
        // the last line are meant to be the same.
        final last = _lastTypedSize;
        final size = last != null && own > last * 0.4 && own < last * 1.6
            ? last
            : own;
        _lastTypedSize = size;
        final height = size * textLineHeight;
        text = PageText(
          id: _uuid.v7(),
          pageId: page.pageId,
          content: said,
          font: _text.font,
          fontSize: size,
          color: line.strokes.first.color,
          x: math.max(0, line.left),
          y: math.max(0, (line.top + line.bottom - height) / 2),
          width: 1,
          height: height,
          addedAt: _clock(),
        );
      }
      text = _widened(text, page, line.right);
      _typedInkEnds[text.id] = line.right;
      added.add(text);
    }
    if (added.isEmpty) return;
    final change = PageChange(
      removedStrokes: removedStrokes,
      addedTexts: added,
      removedTexts: removedTexts,
    );
    _show(change);
    _commit(change);
    notifyListeners();
  }

  /// Whether [line] goes on where [text], made from writing since the
  /// notebook was opened, ended.
  bool _continues(PageText text, HandwritingLine line, String language) {
    final end = _typedInkEnds[text.id];
    if (end == null ||
        text.rotation != 0 ||
        text.height > text.fontSize * textLineHeight * 1.5 ||
        text.color != line.strokes.first.color ||
        _leftwards.contains(language.split('-').first)) {
      return false;
    }
    final middle = (line.top + line.bottom) / 2;
    final gap = line.left - end;
    return (middle - (text.y + text.height / 2)).abs() < text.height * 0.5 &&
        gap > -text.fontSize &&
        gap < text.fontSize * 3;
  }

  /// [text] wide enough to reach [right], where its writing ended, and not
  /// to wrap if the page has room.
  PageText _widened(PageText text, PageInk page, double right) => fitted(
    text.copyWith(
      // A hair more, so rounding can't wrap the longest line.
      width: math.min(
        math.max(right - text.x, unwrappedWidth(text) + 1),
        math.max(page.width - text.x, right - text.x),
      ),
    ),
  );

  /// The writing to turn into text at the next pause, by stroke.
  final _unread = <String>{};
  Timer? _readTimer;
  bool _reading = false;
  bool _toldLanguageMissing = false;
  final _languageMissing = StreamController<void>.broadcast();

  /// Where the writing ended that each text was made from by itself.
  final _typedInkEnds = <String, double>{};
  double? _lastTypedSize;

  /// Lines higher than this, in page points, are drawings.
  static const _maxWritingHeight = 120.0;

  /// Less space than this before a letter, as a share of its line's height,
  /// means it belongs to the word before.
  static const _letterGap = 0.2;

  /// Languages written without spaces, and from right to left.
  static const _unspaced = {'ja', 'zh', 'th'};
  static const _leftwards = {'ar', 'fa', 'he', 'ur'};

  /// The size of typed letters next to handwriting, from the top of its
  /// tall letters to the bottom of its tails.
  static const _typedShare = 0.8;
  static const _minConvertedSize = 10.0;
  static const _maxConvertedSize = 72.0;

  /// The sizes typed text can have, in page points.
  static const minFontSize = 6.0;
  static const maxFontSize = 144.0;

  /// Makes the selected text's letters [by] page points bigger, in the same
  /// width.
  void resizeText(double by) => _changeText(
    (text) => text.copyWith(
      fontSize: (text.fontSize.roundToDouble() + by)
          .clamp(minFontSize, maxFontSize)
          .toDouble(),
    ),
  );

  /// Gets fonts ready to draw with. Text shows in the app's own until then.
  void _readyFonts(Iterable<String> keys) {
    for (final key in keys.toSet()) {
      unawaited(
        _fontRepository.ensureReady(key).then<void>((_) {}, onError: _report),
      );
    }
  }

  /// Lets go of the selected ink, images and text.
  void clearSelection() => _deselect();

  /// Image file [fileId], decoded to show whole, such as to crop it.
  Future<ui.Image> loadPicture(String fileId) => _imageRepository.load(fileId);

  /// Turns the selection a quarter turn clockwise about its middle, in one
  /// undo step.
  void turnSelection() {
    _cancelGesture();
    final page = _selectionPage;
    final selected = page?.selection.value;
    if (page == null || selected == null) return;
    _transformSelection(
      page,
      SelectionTransform(origin: selected.bounds.center, rotation: math.pi / 2),
    );
  }

  /// Makes the selected image [imageId] show [crop] of its picture, with
  /// what it still shows where it was on the page.
  void cropImage(String imageId, ImageCrop crop) {
    _cancelGesture();
    final page = _selectionPage;
    final before = selectedImage;
    if (page == null || before?.id != imageId || before!.crop == crop) return;
    final after = before.croppedTo(crop);
    page.replaceSelection(const [], updatedImages: [after]);
    _commit(PageChange(addedImages: [after], removedImages: [before]));
  }

  /// Makes the selected image [imageId] show the picture in [jpeg] instead,
  /// such as its own straightened, where it was on the page.
  Future<void> replacePicture(String imageId, Uint8List jpeg) async {
    final before = selectedImage;
    if (before == null || before.id != imageId) return;
    final file = await _imageRepository.importBytes(
      notebookId,
      jpeg,
      name: 'Photo',
    );
    // It may have been changed, or the editor closed, meanwhile.
    final page = _selectionPage;
    if (_disposed || page == null || selectedImage != before) return;
    _cancelGesture();
    final after = before.showing(file);
    page.replaceSelection(const [], updatedImages: [after]);
    _commit(PageChange(addedImages: [after], removedImages: [before]));
  }

  /// The path of a photo taken now with the camera; null if the user didn't
  /// take one.
  Future<String?> takePhoto() async => _photoRepository?.takePhoto(notebookId);

  /// The path of a photo taken for this notebook just before Android closed
  /// the app; null if there's none.
  Future<String?> lostPhoto() async => _photoRepository?.lostPhoto(notebookId);

  /// The photo at [path], to straighten.
  Future<ui.Image> loadPhoto(String path) => _photoRepository!.load(path);

  /// Deletes the app's copy of the photo at [path], once it's on a page or
  /// isn't wanted.
  Future<void> forgetPhoto(String path) async => _photoRepository?.forget(path);

  /// Puts the photo in [jpeg] on [page], centered on [center], in page
  /// points, and selects it, as [addImages] does.
  Future<void> addPhoto(
    PageInk page,
    Uint8List jpeg, {
    required Offset center,
    required double pointsPerPixel,
  }) async {
    final file = await _imageRepository.importBytes(
      notebookId,
      jpeg,
      name: 'Photo',
    );
    _placeImages(page, [file], center: center, pointsPerPixel: pointsPerPixel);
  }

  /// Starts photographing pages in one go, to go after the one being viewed.
  Future<void> startScan() async {
    await _scanRepository?.start(
      notebookId: notebookId,
      afterPageId: _pages.isEmpty ? null : _pages[_currentPage].pageId,
    );
  }

  /// The pages photographed for this notebook that aren't in it yet; null if
  /// there are none.
  Future<Scan?> scanUnderWay() async {
    final scan = await _scanRepository?.current();
    return scan != null && scan.isUnderWay && scan.notebookId == notebookId
        ? scan
        : null;
  }

  /// Adds the pages photographed, each filled with its picture, after the one
  /// that was being viewed, and makes the first of them the page being
  /// viewed. Returns its index and how many there are.
  ///
  /// Each photo goes once its page is saved, so if the app is closed in
  /// between, or this fails, the others are added next time and none twice.
  Future<({int first, int count})?> addScannedPages() async {
    final scans = _scanRepository;
    final scan = await scanUnderWay();
    if (scans == null || scan == null || _disposed) return null;
    var before = scan.afterPageId;
    final added = <String>[];
    for (final scanned in scan.pages) {
      final pictureId = scanned.pictureId;
      if (pictureId == null) continue;
      if (_pages.every((page) => page.pageId != scanned.id)) {
        final file = await _imageRepository.importBytes(
          notebookId,
          await scans.readPicture(pictureId),
          name: 'Page',
        );
        if (_disposed) return null;
        final after = _pages.indexWhere((page) => page.pageId == before);
        await _insertPicturePage(
          scanned.id,
          file,
          after: after >= 0 ? after : _currentPage,
        );
      }
      before = scanned.id;
      added.add(scanned.id);
      await scans.added(scanned.id);
      if (_disposed) return null;
    }
    if (added.isEmpty) return null;
    if (scan.isNewNotebook) await _deleteStartPage(except: added);
    final first = _pages.indexWhere((page) => page.pageId == added.first);
    if (_disposed || first < 0) return null;
    _currentPage = first;
    notifyListeners();
    return (first: first, count: added.length);
  }

  /// How wide a page made from a picture can be, in points, to be as wide as
  /// those around it.
  static const _pictureWidths = (300.0, 1300.0);

  /// Adds page [id], filled with the picture in [file], after the page at
  /// [after], and saves it. It's as wide as that one, and as high as the
  /// picture needs. Throws if it can't be saved, and leaves the page out.
  Future<void> _insertPicturePage(
    String id,
    ImageFile file, {
    required int after,
  }) async {
    final (narrowest, widest) = _pictureWidths;
    final beside = after < _pages.length ? _pages[after].width : 0;
    final width = beside >= narrowest && beside <= widest
        ? beside.toDouble()
        : NotebookPage.a4Width;
    final height = (width * file.height / file.width).clamp(
      width / 3,
      width * 3,
    );
    final scale = math.min(width / file.width, height / file.height);
    final size = Size(file.width * scale, file.height * scale);
    final image = PageImage(
      id: _uuid.v7(),
      pageId: id,
      fileId: file.id,
      x: (width - size.width) / 2,
      y: (height - size.height) / 2,
      width: size.width,
      height: size.height,
      addedAt: _clock(),
    );
    final index = math.min(after + 1, _pages.length);
    final page = NotebookPage(
      id: id,
      notebookId: notebookId,
      position: index,
      width: width,
      height: height,
    );
    final ink = PageInk(
      id,
      const [],
      images: [image],
      width: width,
      height: height,
    );
    _pages = [..._pages]..insert(index, ink);
    if (index <= _currentPage) _currentPage++;
    notifyListeners();
    var saved = false;
    await _savePages(() async {
      await _pageRepository.insertPage(
        page,
        content: PageChange(addedImages: [image]),
      );
      saved = true;
    });
    if (saved) return;
    if (!_disposed) {
      final at = _pages.indexOf(ink);
      _pages = [..._pages]..remove(ink);
      if (at >= 0 && at < _currentPage) _currentPage--;
      notifyListeners();
      ink.dispose();
    }
    throw StateError("Couldn't save the page");
  }

  /// Deletes the page a new notebook starts with, once there are pages from
  /// photos in it, unless something is on it already.
  Future<void> _deleteStartPage({required List<String> except}) async {
    final start = _pages.first;
    if (except.contains(start.pageId)) return;
    await _saving;
    final content = await _pageRepository.getContent(start.pageId);
    if (_disposed ||
        content.strokes.isNotEmpty ||
        content.images.isNotEmpty ||
        content.texts.isNotEmpty) {
      return;
    }
    deletePage(start);
  }

  /// Puts the images in [files] on [page], centered on [center], in page
  /// points, each a little below and right of the one before, and selects
  /// them so they can be moved into place. An image starts at [pointsPerPixel]
  /// page points to its pixel, so one dropped from another app is as big as
  /// it was there, but no bigger than most of the page. [files] have a path
  /// and the name to keep.
  ///
  /// Returns how many of [files] it couldn't add, being too big or not
  /// images.
  Future<int> addImages(
    PageInk page,
    List<({String path, String name})> files, {
    required Offset center,
    required double pointsPerPixel,
  }) async {
    final added = <ImageFile>[];
    var failed = 0;
    for (final file in files) {
      try {
        added.add(
          await _imageRepository.importImage(
            notebookId,
            file.path,
            name: file.name,
          ),
        );
      } on ImageImportException {
        failed++;
      }
    }
    _placeImages(page, added, center: center, pointsPerPixel: pointsPerPixel);
    return failed;
  }

  /// Puts [added] on [page] and selects them, as [addImages] says.
  void _placeImages(
    PageInk page,
    List<ImageFile> added, {
    required Offset center,
    required double pointsPerPixel,
  }) {
    // The page may have been deleted, or the editor closed, meanwhile. The
    // kept files go when the notebook is next opened.
    if (added.isEmpty || _disposed || !_pages.contains(page)) return;

    _cancelGesture();
    _deselect();
    final now = _clock();
    // In order, so the last one is on top.
    final ids = [for (final _ in added) _uuid.v7()]..sort();
    final images = <PageImage>[];
    for (final (i, file) in added.indexed) {
      var size = Size(
        file.width * pointsPerPixel,
        file.height * pointsPerPixel,
      );
      final fit = math.min(
        page.width * _maxImageShare / size.width,
        page.height * _maxImageShare / size.height,
      );
      if (fit < 1) size *= fit;
      final middle = center + Offset(i * _imageStep, i * _imageStep);
      images.add(
        PageImage(
          id: ids[i],
          pageId: page.pageId,
          fileId: file.id,
          x: (middle.dx - size.width / 2).clamp(0, page.width - size.width),
          y: (middle.dy - size.height / 2).clamp(0, page.height - size.height),
          width: size.width,
          height: size.height,
          addedAt: now,
        ),
      );
    }
    final change = PageChange(addedImages: images);
    _show(change);
    _commit(change);
    page.select(const {}, imageIds: {for (final image in images) image.id});
    _selectionPage = page;
    _justDrawnShape = false;
    notifyListeners();
  }

  /// Saves the selected ink, images and text to the sticker collection, to
  /// put on pages again. Their pictures are copied, so the sticker keeps them
  /// if the notebook goes.
  Future<void> saveSticker() async {
    _cancelGesture();
    final selected = _selectionPage?.selection.value;
    if (selected == null) return;
    final copy = await _copyOf(selected);
    final sticker = copy.content;
    await _stickerRepository.addSticker(
      width: sticker.width,
      height: sticker.height,
      ink: sticker.ink,
      images: [
        for (final image in sticker.images)
          (
            bytes: copy.pictures[image.fileId]!,
            name: image.name,
            format: image.format,
            x: image.x,
            y: image.y,
            width: image.width,
            height: image.height,
            crop: image.crop,
            rotation: image.rotation,
          ),
      ],
      texts: sticker.texts,
    );
  }

  /// Copies the selected ink, images and text, to paste on a page of any
  /// notebook, and lets go of them.
  Future<void> copySelection() => _copySelection(cut: false);

  /// Copies the selection, as [copySelection] does, and takes it off the
  /// page.
  Future<void> cutSelection() => _copySelection(cut: true);

  Future<void> _copySelection({required bool cut}) async {
    _cancelGesture();
    final page = _selectionPage;
    final selected = page?.selection.value;
    final clips = _clipRepository;
    if (page == null || selected == null || clips == null) return;
    clips.copy(await _copyOf(selected));
    // It may have been moved or let go of, or the editor closed, meanwhile.
    if (_disposed ||
        page != _selectionPage ||
        page.selection.value != selected) {
      return;
    }
    if (cut) {
      deleteSelection();
    } else {
      clearSelection();
    }
  }

  /// A copy of what's [selected], with the files of its pictures.
  Future<PageClip> _copyOf(InkSelection selected) async {
    final bounds = selected.bounds;
    // From its top left.
    final shift = SelectionTransform(
      origin: Offset.zero,
      offset: -bounds.topLeft,
    );
    final pictures = <String, Uint8List>{};
    final images = <StickerImage>[];
    for (final image in selected.images) {
      final file = await _imageRepository.readFile(image.fileId);
      pictures[image.fileId] = file.bytes;
      final frame = shift.applyToRect(image.frame);
      images.add(
        StickerImage(
          fileId: image.fileId,
          name: file.name,
          format: file.format,
          x: frame.left,
          y: frame.top,
          width: frame.width,
          height: frame.height,
          crop: image.crop,
          rotation: image.rotation,
        ),
      );
    }
    return PageClip(
      content: Sticker(
        id: _uuid.v7(),
        width: bounds.width,
        height: bounds.height,
        ink: [
          for (final rendered in selected.strokes)
            _stickerInk(shift.applyToStroke(rendered.stroke)),
        ],
        images: images,
        texts: [
          for (final text in selected.texts)
            StickerText.of(shift.applyToText(text)),
        ],
        createdAt: _clock(),
      ),
      pictures: pictures,
    );
  }

  static StickerInk _stickerInk(Stroke stroke) => StickerInk(
    tool: stroke.tool,
    color: stroke.color,
    width: stroke.width,
    points: stroke.points,
    pattern: stroke.pattern,
    roundEnds: stroke.roundEnds,
  );

  /// Puts a copy of [sticker] on [page], centered on [center] in page
  /// points, and selects it, in one undo step. It's made smaller if it
  /// doesn't fit the page. Its pictures are kept with the notebook, once
  /// however often it's put in. Returns how many of them couldn't be read
  /// and were left out.
  Future<int> addSticker(
    PageInk page,
    Sticker sticker, {
    required Offset center,
  }) => _addCopy(
    page,
    sticker,
    center: center,
    read: _stickerRepository.readImage,
    maxShare: _maxImageShare,
  );

  /// Whether pasting puts what was copied from a page last, rather than
  /// what's on the phone's clipboard: whichever was copied last.
  Future<bool> pastesCopy() async => await _clipRepository?.isNewest() ?? false;

  /// Puts what was copied from a page last on [page], centered on [center]
  /// in page points, and selects it, in one undo step. Pasting again in the
  /// same place puts it a little below and right of the one before.
  Future<void> paste(PageInk page, {required Offset center}) async {
    final clips = _clipRepository;
    final clip = clips?.clip;
    if (clips == null || clip == null) return;
    final last = _lastPaste;
    final again =
        last != null &&
        last.clip == clip &&
        last.page == page &&
        last.center == center;
    final times = again ? last.times + 1 : 0;
    _lastPaste = (clip: clip, page: page, center: center, times: times);
    await _addCopy(
      page,
      clip.content,
      center: center + Offset(_imageStep, _imageStep) * times.toDouble(),
      read: (image) async => clip.pictures[image.fileId]!,
      maxShare: 1,
    );
    clips.pasted();
  }

  ({PageClip clip, PageInk page, Offset center, int times})? _lastPaste;

  /// Puts what was copied away, so it's no longer offered.
  void forgetCopy() => _clipRepository?.forget();

  /// Puts a copy of [sticker] on [page], as [addSticker] says, at most
  /// [maxShare] of the page's width and height. [read] gets the file of one
  /// of its pictures.
  Future<int> _addCopy(
    PageInk page,
    Sticker sticker, {
    required Offset center,
    required Future<Uint8List> Function(StickerImage image) read,
    required double maxShare,
  }) async {
    final kept = <(StickerImage, String)>[];
    var failed = 0;
    for (final image in sticker.images) {
      try {
        final file = await _imageRepository.importBytes(
          notebookId,
          await read(image),
          name: image.name,
          sourceId: image.fileId,
        );
        kept.add((image, file.id));
      } on Exception {
        failed++;
      }
    }
    // The page may have been deleted, or the editor closed, meanwhile. The
    // kept files go when the notebook is next opened.
    if (kept.isEmpty && sticker.ink.isEmpty && sticker.texts.isEmpty ||
        _disposed ||
        !_pages.contains(page)) {
      return failed;
    }

    _cancelGesture();
    _deselect();
    final scale = math.min(
      1.0,
      math.min(
        page.width * maxShare / sticker.width,
        page.height * maxShare / sticker.height,
      ),
    );
    final width = sticker.width * scale;
    final height = sticker.height * scale;
    final place = SelectionTransform(
      origin: Offset.zero,
      scale: scale,
      offset: Offset(
        (center.dx - width / 2).clamp(0, page.width - width),
        (center.dy - height / 2).clamp(0, page.height - height),
      ),
    );
    final now = _clock();
    // In order, so the sticker's ink and pictures stack as they did.
    final strokeIds = [for (final _ in sticker.ink) _uuid.v7()]..sort();
    final imageIds = [for (final _ in kept) _uuid.v7()]..sort();
    final textIds = [for (final _ in sticker.texts) _uuid.v7()]..sort();
    final images = <PageImage>[];
    for (final (i, (image, fileId)) in kept.indexed) {
      final frame = place.applyToRect(
        Rect.fromLTWH(image.x, image.y, image.width, image.height),
      );
      images.add(
        PageImage(
          id: imageIds[i],
          pageId: page.pageId,
          fileId: fileId,
          x: frame.left,
          y: frame.top,
          width: frame.width,
          height: frame.height,
          crop: image.crop,
          rotation: image.rotation,
          addedAt: now,
        ),
      );
    }
    final change = PageChange(
      addedStrokes: [
        for (final (i, ink) in sticker.ink.indexed)
          place.applyToStroke(
            Stroke(
              id: strokeIds[i],
              pageId: page.pageId,
              tool: ink.tool,
              color: ink.color,
              width: ink.width,
              points: ink.points,
              startedAt: now,
              pattern: ink.pattern,
              roundEnds: ink.roundEnds,
            ),
          ),
      ],
      addedImages: images,
      addedTexts: [
        for (final (i, text) in sticker.texts.indexed)
          place.applyToText(
            text.onPage(id: textIds[i], pageId: page.pageId, addedAt: now),
          ),
      ],
    );
    _readyFonts([for (final text in sticker.texts) ?text.font]);
    _show(change);
    _commit(change);
    page.select(
      {for (final stroke in change.addedStrokes) stroke.id},
      imageIds: {for (final image in change.addedImages) image.id},
      textIds: {for (final text in change.addedTexts) text.id},
    );
    _selectionPage = page;
    _justDrawnShape = false;
    notifyListeners();
    return failed;
  }

  /// The most of the page's width or height a new image takes.
  static const _maxImageShare = 0.8;

  /// How far right and down each new image is from the one before, in page
  /// points.
  static const _imageStep = 24.0;

  void undo() {
    _cancelGesture();
    _deselect();
    final change = _history.undo();
    if (change == null) return;
    _show(change);
    _save(change);
    _saveUndoSoon();
    notifyListeners();
  }

  void redo() {
    _cancelGesture();
    _deselect();
    final change = _history.redo();
    if (change == null) return;
    _show(change);
    _save(change);
    _saveUndoSoon();
    notifyListeners();
  }

  /// The fingers on the pages now, and whether each is in the zoom box.
  final _fingersDown = <int, bool>{};

  /// A pointer touched [page], or [inZoomBox] what that shows of it. There
  /// fingers write until a pen is used, also while the hand is picked, which
  /// is to scroll the pages. What's drawn keeps to [along], a tool that lies
  /// on the page, such as the ruler.
  void pointerDown(
    PageInk page,
    InkPointer pointer, {
    bool inZoomBox = false,
    ToolOnPage? along,
  }) => _pointerDown(
    page,
    pointer,
    inZoomBox: inZoomBox,
    guide: along == null ? null : () => _guideOf(along, pointer),
  );

  /// As [pointerDown], kept to a tool on the page by [guide], if one is out.
  void _pointerDown(
    PageInk page,
    InkPointer pointer, {
    bool inZoomBox = false,
    ValueGetter<Guide?>? guide,
  }) {
    final finger = pointer.kind == PointerDeviceKind.touch;
    if (finger) _fingersDown[pointer.pointer] = inZoomBox;
    if (_pickingColor) {
      if (pointer.isPen) _notePenUsed();
      _pickColorAt(page, pointer);
      return;
    }
    if (_openToolOptions.isNotEmpty) {
      // The touch closes a tool's options, as a touch beside a menu does,
      // and doesn't draw. Without a gesture, its moves and lifting do
      // nothing either.
      if (pointer.isPen) _notePenUsed();
      return;
    }
    var gesture = _gesture;
    if (finger && gesture != null && !gesture.isPen) {
      // A finger in the zoom box writes while another rests on the pages,
      // such as the thumb of the hand that holds the phone.
      final writesInBox = _fingersDown[gesture.pointer] ?? false;
      if (writesInBox && !inZoomBox) return;
      if (inZoomBox && !writesInBox) {
        _tapeTap = null;
        _cancelGesture();
        gesture = null;
      }
    }
    if (finger &&
        _fingersDown.values.where((inBox) => inBox == inZoomBox).length > 1) {
      // Fingers together are a gesture, such as a pinch or a two-finger
      // tap: none of them draws, ticks or follows a link.
      _tapeTap = null;
      if (gesture != null && !gesture.isPen) _cancelGesture();
      return;
    }
    if (pointer.isPen && gesture?.isPen != true) _useButtonTool(pointer);
    _watchForTapeTap(page, pointer);
    if (pointer.isPen) {
      _notePenUsed();
      if (gesture != null) {
        if (gesture.isPen) return;
        _cancelGesture();
      }
      _startGesture(page, pointer, guide);
      return;
    }
    if (gesture != null) {
      if (!gesture.isPen) _cancelGesture();
      return;
    }
    if (finger && !_drawWithFinger && !(inZoomBox && handPicked)) {
      // Fingers don't draw, but they can move what's selected.
      _startSelectionDrag(page, pointer);
      return;
    }
    _startGesture(page, pointer, guide);
  }

  /// Stops what a finger is doing: a pen landed, maybe in a notebook open
  /// beside this one, so it's the hand that holds it.
  void cancelFinger() {
    if (_gesture?.isPen ?? true) return;
    _tapeTap = null;
    _cancelGesture();
  }

  /// Whether the gesture of [pointer] is writing, rather than erasing,
  /// selecting or drawing a shape.
  bool isWriting(int pointer) =>
      _gesture is _StrokeDraft &&
      _gesture?.pointer == pointer &&
      tool.canSteady;

  /// The longest and furthest a touch lasts and moves as a tap.
  static const _tapTime = Duration(milliseconds: 400);
  static const _tapWobble = 10.0;

  /// Notes if [pointer] landed on tape, which a tap shows through or covers
  /// again, whatever the tool. Not with the eraser, which takes tape off,
  /// nor with more than one finger.
  void _watchForTapeTap(PageInk page, InkPointer pointer) {
    final touching = _tapeTap != null || _gesture != null;
    _tapeTap = null;
    if (touching && !pointer.isPen) return;
    if (_gesture?.isPen ?? false) return;
    if (tool == EditorTool.eraser || pointer.wantsEraser) return;
    final at = Offset(pointer.x, pointer.y);
    if (page.selection.value?.covers(at) ?? false) return;
    final tape = page.tapeAt(at);
    final template = page.paper.template;
    final size = Size(page.width, page.height);
    final link = switch (tape == null && template != null
        ? plannerLinkAt(template, size, at)
        : null) {
      // Adding needs the planner.
      final link? when link.add != null && _plannerRepository == null => null,
      final link => link,
    };
    final tick = tape == null && link == null && template != null
        ? plannerTickAt(template, size, plannerFill.value.items, at)
        : null;
    _readLinks(page);
    final pdfLink = tape == null && link == null && tick == null
        ? _pdfLinkAt(page, at)
        : null;
    // The lasso picks text, and the text tool changes it.
    final textLink =
        tape == null &&
            link == null &&
            tick == null &&
            tool != EditorTool.lasso &&
            tool != EditorTool.text
        ? page.textAt(at)?.link
        : null;
    final check =
        tape == null &&
            link == null &&
            tick == null &&
            tool != EditorTool.lasso &&
            tool != EditorTool.text
        ? _checkboxAt(page, at)
        : null;
    // Sticky notes open with any tool that doesn't pick them.
    final note =
        tape == null && link == null && tick == null && tool != EditorTool.lasso
        ? page.texts.value.reversed
              .where(
                (text) =>
                    text.isNote && text.frame.inflate(_noteReach).contains(at),
              )
              .firstOrNull
        : null;
    if (tape == null &&
        link == null &&
        tick == null &&
        pdfLink == null &&
        textLink == null &&
        check == null &&
        note == null) {
      return;
    }
    _tapeTap = _TapeTap(
      page: page,
      tapeId: tape?.id,
      link: link,
      tick: tick,
      pdfLink: pdfLink,
      textLink: textLink,
      check: check,
      note: note,
      pointer: pointer.pointer,
      at: at,
      time: pointer.timeStamp,
    );
  }

  /// The IDs of the tape on the pages, by page ID, also on those that
  /// aren't loaded.
  final _tape = <String, Set<String>>{};

  /// Whether any tape in the notebook shows what's under it.
  bool get anyTapeShownThrough => _pages.any((page) {
    final tape = _tape[page.pageId];
    return tape != null && page.shownThrough.value.any(tape.contains);
  });

  /// Whether the notebook has tape.
  bool get hasTape => _tape.values.any((tape) => tape.isNotEmpty);

  /// Shows what's under all the notebook's tape, or covers it again.
  void showThroughAllTape(bool show) {
    for (final page in _pages) {
      page.shownThrough.value = {if (show) ...?_tape[page.pageId]};
    }
    notifyListeners();
  }

  void pointerMove(InkPointer pointer) {
    if (_tapeTap case final tap?
        when tap.pointer == pointer.pointer &&
            (Offset(pointer.x, pointer.y) - tap.at).distance >
                _tapWobble * pointer.pixel) {
      _tapeTap = null;
    }
    final gesture = _gesture;
    if (gesture == null || gesture.pointer != pointer.pointer) return;
    if (_guide case final guide?) {
      pointer = guide.follow(pointer);
      _addBends(gesture, guide);
    }
    switch (gesture) {
      case _StrokeDraft(neat: _?):
        _dragNeat(gesture, pointer);
      case _StrokeDraft():
        if (_addPoint(gesture, pointer)) _showDraft(gesture);
        _measureStroke(gesture, pointer);
        _watchForHold(gesture, pointer);
        _moveWritingSound(gesture, pointer);
      case _ShapeDraft():
        _dragShape(gesture, Offset(pointer.x, pointer.y), _guide);
        _showShape(gesture);
        _measureLine(gesture, _guide);
      case _Erase():
        _eraseTo(gesture, pointer);
      case _LassoDraft():
        final at = Offset(pointer.x, pointer.y);
        if ((at - gesture.points.last).distance < _minStep) return;
        gesture.points.add(at);
        gesture.page.lasso.value = List.unmodifiable(gesture.points);
      case _SelectionDrag():
        gesture.page.transformSelection(_dragTransform(gesture, pointer));
      case _LaserDraft():
        final at = Offset(pointer.x, pointer.y);
        final marks = gesture.page.laser;
        if ((at - marks.value.lines.last.points.last).distance < _minStep) {
          return;
        }
        marks.value = marks.value.goingTo(at);
      case _TextTap():
        // A drag isn't a tap.
        if ((Offset(pointer.x, pointer.y) - gesture.at).distance >
            pointer.hitRadius) {
          _gesture = null;
        }
    }
  }

  /// The page the gesture of [pointer] is on, if it has one.
  PageInk? gesturePageOf(int pointer) => switch (_gesture) {
    final gesture? when gesture.pointer == pointer => gesture.page,
    _ => null,
  };

  /// Whether the gesture of [pointer] carries on onto another page when it
  /// moves there: writing, erasing and pointing do; moving, selecting and
  /// shapes stay on their page.
  bool carriesAcross(int pointer) => switch (_gesture) {
    final _StrokeDraft draft when draft.pointer == pointer =>
      draft.neat == null,
    final _Erase erase when erase.pointer == pointer => true,
    final _LaserDraft laser when laser.pointer == pointer => true,
    _ => false,
  };

  /// [pointer] moved off its gesture's page onto [next], where it is
  /// [onNext]: the gesture ends at the edge of its page, as if lifted
  /// there, and the same goes on on [next], along the same tool, which lies
  /// there as [along].
  void pointerCrossed(
    InkPointer pointer,
    PageInk next,
    InkPointer onNext, {
    ToolOnPage? along,
  }) {
    final gesture = _gesture;
    if (gesture == null || gesture.pointer != pointer.pointer) return;
    final page = gesture.page;
    final guide = _guide;
    if (guide != null) {
      pointer = guide.follow(pointer);
      _addBends(gesture, guide);
    }
    var end = Offset(pointer.x, pointer.y);
    if (gesture case _StrokeDraft(:final points)) {
      // Points between the pages are off this one: the stroke ends where
      // it left the page, not bent back along its edge.
      bool onPage(StrokePoint point) =>
          point.x >= 0 &&
          point.x <= page.width &&
          point.y >= 0 &&
          point.y <= page.height;
      while (points.length > 1 && !onPage(points.last)) {
        points.removeLast();
      }
      end = _whereItLeaves(
        Offset(points.last.x, points.last.y),
        end,
        Size(page.width, page.height),
      );
    }
    _pointerUp(
      pointer.onAnotherPage(
        end.dx.clamp(0, page.width),
        end.dy.clamp(0, page.height),
        1 / pointer.pixel,
      ),
      followed: guide,
    );
    _tapeTap = null;
    _pointerDown(
      next,
      onNext,
      guide: guide == null || along == null ? null : () => guide.on(along),
    );
    // Not a tap on tape where it came onto the page.
    _tapeTap = null;
  }

  /// Where the line from [from], on a page of [size], to [to] leaves the
  /// page; [to] if it doesn't.
  static Offset _whereItLeaves(Offset from, Offset to, Size size) {
    final way = to - from;
    var t = 1.0;
    void edge(double start, double move, double limit) {
      if (move == 0) return;
      final at = (limit - start) / move;
      if (at >= 0 && at < t) t = at;
    }

    if (to.dx > size.width) edge(from.dx, way.dx, size.width);
    if (to.dx < 0) edge(from.dx, way.dx, 0);
    if (to.dy > size.height) edge(from.dy, way.dy, size.height);
    if (to.dy < 0) edge(from.dy, way.dy, 0);
    return from + way * t;
  }

  void pointerUp(InkPointer pointer) {
    _fingersDown.remove(pointer.pointer);
    _pointerUp(pointer);
    if (pointer.isPen && _gesture == null) _dropButtonTool();
  }

  /// The gesture of [pointer], if it has one, ends there. It's where the
  /// tool on the page lets it be if it [followed] that already.
  void _pointerUp(InkPointer pointer, {Guide? followed}) {
    if (_tapeTap case final tap? when tap.pointer == pointer.pointer) {
      _tapeTap = null;
      if (pointer.timeStamp - tap.time <= _tapTime) {
        // Not a dot.
        _cancelGesture();
        if (tap.note case final note?) {
          _notesToOpen.add((page: tap.page, text: note));
          return;
        }
        if (tap.check case (:final textId, :final line)) {
          _tickLine(tap.page, textId, line);
          return;
        }
        if (tap.link case final link? when link.add != null) {
          final date = link.date;
          _entriesToAdd.add((
            day: DateTime(date.year, date.month, date.day),
            hour: link.add == PlannerAdd.atHour ? date.hour : null,
            todo: link.add == PlannerAdd.todo,
          ));
          return;
        }
        if (tap.tick case final item?) {
          unawaited(_tickPlanEntry(item));
          return;
        }
        if (tap.link case final link?) {
          final from = _pages.indexOf(tap.page);
          if (link.paper case final style?) {
            if (link.kind == PlannerPageKind.dayNotes) {
              if (_addDayNotesPage(link.date, style) case final index?) {
                _pagesToShow.add((index: index, inPlaceOf: from));
              }
            } else {
              _addNotesPage(style, from: from, section: link.section);
            }
          } else {
            showPlannerPage(
              link.kind,
              link.date,
              from: from,
              section: link.section,
            );
          }
          return;
        }
        if (tap.textLink case final link?) {
          followLink(link);
          return;
        }
        if (tap.pdfLink case final link?) {
          _followPdfLink(tap.page, link);
          return;
        }
        final shown = tap.page.shownThrough;
        final tapeId = tap.tapeId!;
        shown.value = shown.value.contains(tapeId)
            ? ({...shown.value}..remove(tapeId))
            : {...shown.value, tapeId};
        notifyListeners();
        return;
      }
    }
    final gesture = _gesture;
    if (gesture == null || gesture.pointer != pointer.pointer) return;
    _gesture = null;
    _holdTimer?.cancel();
    final guide = _guide;
    if (guide != null && followed == null) {
      pointer = guide.follow(pointer);
      _addBends(gesture, guide);
    }
    final alongTool = guide?.touched ?? false;
    if (gesture case final _StrokeDraft draft when draft.neat == null) {
      _measureStroke(draft, pointer);
    }
    _guide = null;
    switch (gesture) {
      case _StrokeDraft():
        drawnAlong.value = null;
        _stopWritingSound(gesture);
        if (gesture.neat == null) {
          // Lift-off often reports zero pressure, so keep the last pressure.
          _addPoint(gesture, pointer, keepPressure: true);
        } else {
          _dragNeat(gesture, pointer);
        }
        gesture.page.active.value = const [];
        final stroke = _strokeFrom(gesture);
        if (_isSpeckOfTape(stroke)) return;
        final snapped = gesture.neat == null && !alongTool
            ? _snapToText(gesture.page, stroke)
            : null;
        final change = PageChange(addedStrokes: snapped ?? [stroke]);
        _show(change);
        _commit(change);
        if (snapped == null) _noteWritten(stroke);
        if (gesture.neat != null) {
          // Ready to stretch with its handles, like one picked with the
          // lasso.
          gesture.page.select({stroke.id});
          _selectionPage = gesture.page;
          _justDrawnShape = true;
          notifyListeners();
        }
      case _ShapeDraft():
        _dragShape(gesture, Offset(pointer.x, pointer.y), guide);
        _measureLine(gesture, guide);
        drawnAlong.value = null;
        gesture.page.active.value = const [];
        // A tap isn't a shape.
        if ((gesture.to - gesture.from).distance < _minShapeSize) return;
        final shape = _shapeFrom(gesture);
        if (_isSpeckOfTape(shape)) return;
        final change = PageChange(
          addedStrokes: gesture.kind == ShapeKind.line && !alongTool
              ? _snapToText(gesture.page, shape) ?? [shape]
              : [shape],
        );
        _show(change);
        _commit(change);
      case _Erase():
        _eraseTo(gesture, pointer);
        gesture.page.eraser.value = null;
        final change = gesture.change;
        // The page already shows the erasing.
        if (!change.isEmpty) _commit(change);
      case _LassoDraft():
        final page = gesture.page;
        final points = gesture.points;
        page.lasso.value = const [];
        final strokeIds = strokesInLasso([
          for (final rendered in page.strokes.value) rendered.stroke,
        ], points);
        var imageIds = imagesInLasso(page.images.value, points);
        var textIds = textsInLasso(page.texts.value, points);
        if (strokeIds.isEmpty &&
            imageIds.isEmpty &&
            textIds.isEmpty &&
            _isTap(points, pointer.hitRadius)) {
          // A tap selects the text or image under it.
          if (page.textAt(points.first) case final text?) {
            textIds = {text.id};
          } else if (page.imageAt(points.first) case final image?) {
            imageIds = {image.id};
          }
        }
        if (strokeIds.isEmpty && imageIds.isEmpty && textIds.isEmpty) return;
        page.select(strokeIds, imageIds: imageIds, textIds: textIds);
        _selectionPage = page;
        _justDrawnShape = false;
        notifyListeners();
      case _SelectionDrag():
        _transformSelection(gesture.page, _dragTransform(gesture, pointer));
      case _LaserDraft():
        _fadeLaserSoon();
      case _TextTap():
        final page = gesture.page;
        final text = page.textAt(gesture.at);
        if (text != null) {
          page.select(const {}, textIds: {text.id});
          _selectionPage = page;
          _justDrawnShape = false;
          notifyListeners();
        }
        _textWanted.add((page: page, at: gesture.at, text: text));
    }
  }

  /// Whether [stroke] is tape too short to cover anything, left by a tap
  /// that wobbled.
  static bool _isSpeckOfTape(Stroke stroke) {
    if (!stroke.tool.isTape) return false;
    final from = Offset(stroke.points.first.x, stroke.points.first.y);
    return stroke.points.every(
      (point) => (Offset(point.x, point.y) - from).distance < _minTapeLength,
    );
  }

  /// In page points.
  static const _minTapeLength = 5.0;

  /// Moves, resizes or turns the selection on [page] by [transform], in
  /// one undo step.
  void _transformSelection(PageInk page, SelectionTransform transform) {
    final selected = page.selection.value;
    if (transform.isIdentity || selected == null) {
      page.transformSelection(null);
      return;
    }
    final before = [for (final rendered in selected.strokes) rendered.stroke];
    final after = [
      for (final stroke in before) transform.applyToStroke(stroke),
    ];
    final imagesBefore = selected.images;
    final imagesAfter = [
      for (final image in imagesBefore) transform.applyToImage(image),
    ];
    final textsAfter = [
      for (final text in selected.texts) transform.applyToText(text),
    ];
    page.replaceSelection(
      after,
      updatedImages: imagesAfter,
      updatedTexts: textsAfter,
    );
    _commit(
      PageChange(
        addedStrokes: after,
        removedStrokes: before,
        addedImages: imagesAfter,
        removedImages: imagesBefore,
        addedTexts: textsAfter,
        removedTexts: selected.texts,
      ),
    );
  }

  void pointerCancel(int pointer) {
    _fingersDown.remove(pointer);
    if (_tapeTap?.pointer == pointer) _tapeTap = null;
    if (_gesture?.pointer == pointer) _cancelGesture();
    if (_gesture == null) _dropButtonTool();
  }

  /// Makes [change], already shown on the page, undoable and saves it.
  void _commit(PageChange change) {
    final before = (canUndo, canRedo);
    final unread = _unread.length;
    for (final stroke in change.removedStrokes) {
      _unread.remove(stroke.id);
    }
    if (_unread.length < unread) {
      // What's left of erased writing is still to be read.
      for (final stroke in change.addedStrokes) {
        if (HandwritingRepository.isWriting(stroke)) _unread.add(stroke.id);
      }
    }
    _history.record(change);
    _save(change);
    _saveUndoSoon();
    // Rebuild only when the undo and redo buttons change.
    if ((canUndo, canRedo) != before) notifyListeners();
  }

  void _show(PageChange change) {
    for (final page in _pages) {
      page.apply(change);
    }
  }

  void _save(PageChange change) {
    for (final stroke in change.removedStrokes) {
      _tape[stroke.pageId]?.remove(stroke.id);
    }
    for (final stroke in change.addedStrokes) {
      if (stroke.tool != StrokeTool.tape) continue;
      (_tape[stroke.pageId] ??= {}).add(stroke.id);
    }
    _changedWhileRead?.add(change);
    _savePages(() => _pageRepository.applyChange(change));
  }

  /// Tells that something was written, moved or erased on the pages, or that
  /// there are others now, or in another order.
  final _pagesChanged = StreamController<void>.broadcast();
  Stream<void> get pagesChanged => _pagesChanged.stream;

  /// Runs [write], which saves what [pagesChanged] tells of.
  Future<void> _savePages(Future<void> Function() write) {
    if (!_disposed) _pagesChanged.add(null);
    return _enqueue(write);
  }

  /// Runs writes one after another, in the order they were made, so a quick
  /// undo can never be saved before the stroke it undoes.
  Future<void> _enqueue(Future<void> Function() write) {
    return _saving = _saving.then((_) => write()).catchError((
      Object error,
      StackTrace stackTrace,
    ) {
      _report(error, stackTrace);
    });
  }

  void _notePenUsed() {
    if (_penDetected) return;
    _penDetected = true;
    _tellWritingChange(penFound);
    _enqueue(_settings.setPenDetected);
    if (_drawWithFinger) {
      setDrawWithFinger(false);
      _penFirstUsed.add(null);
    } else {
      notifyListeners(); // The tool is picked again, along with the hand.
    }
  }

  /// What's being drawn along a tool on the page now, such as the ruler, or
  /// null.
  final drawnAlong = ValueNotifier<DrawnAlong?>(null);

  void _measureStroke(_StrokeDraft draft, InkPointer pointer) =>
      _tellMeasured(draft.page, Offset(pointer.x, pointer.y), _guide?.drawn);

  void _measureLine(_ShapeDraft draft, Guide? guide) => _tellMeasured(
    draft.page,
    draft.to,
    runsAlong(draft.kind) ? guide?.between(draft.from, draft.to) : null,
  );

  void _tellMeasured(PageInk page, Offset at, ToolMeasure? measured) =>
      drawnAlong.value = measured == null || measured.isNothing
      ? null
      : DrawnAlong(page: page, at: at, measured: measured);

  /// What keeps what's being drawn to the tool that lies on the page, such as
  /// the ruler, if one is out.
  Guide? _guide;

  /// Whether something is being drawn that a tool on the page guides.
  bool get isGuided => _guide != null;

  /// [pointer] where the tool on the page lets its gesture draw.
  InkPointer guided(InkPointer pointer) => _gesture?.pointer == pointer.pointer
      ? _guide?.follow(pointer) ?? pointer
      : pointer;

  /// How [along], a tool on the page, guides what the picked tool draws from
  /// [start] on. Null for tools that don't draw: they work under it.
  Guide? _guideOf(ToolOnPage along, InkPointer start) {
    final kind = switch (tool) {
      EditorTool.shapes =>
        runsAlong(_tools.shape) ? LineKind.straight : LineKind.box,
      _ when tool.drawsFreely => LineKind.free,
      _ => null,
    };
    return kind == null
        ? null
        : along.guide(start, width: toolSize, kind: kind);
  }

  /// Adds what [gesture] passed on its way to where [guide] has it now.
  void _addBends(_Gesture gesture, Guide guide) {
    if (gesture is! _StrokeDraft || gesture.neat != null) return;
    for (final bend in guide.bends) {
      _addPoint(gesture, bend);
    }
  }

  void _startGesture(
    PageInk page,
    InkPointer pointer,
    ValueGetter<Guide?>? guideThere,
  ) {
    _guide = null;
    // The pen's eraser end erases whatever tool is picked, and so does its
    // side button unless another tool is picked for it.
    if (tool == EditorTool.eraser || pointer.wantsEraser) {
      _deselect();
      _startErase(page, pointer);
      return;
    }
    if (tool == EditorTool.laser) {
      // It only shows: nothing on the page moves.
      _deselect();
      _startLaser(page, pointer);
      return;
    }
    // What's selected moves whatever the tool, so a new image can be put in
    // place straight away. Touching elsewhere lets go of it.
    if (_startSelectionDrag(page, pointer)) return;
    _deselect();
    final guide = _guide = guideThere?.call();
    if (guide != null) pointer = guide.follow(pointer);
    final alongTool = guide?.touched ?? false;
    if (tool == EditorTool.lasso) {
      _startLasso(page, pointer);
    } else if (tool == EditorTool.text) {
      _gesture = _TextTap(
        page: page,
        pointer: pointer.pointer,
        isPen: pointer.isPen,
        at: Offset(pointer.x, pointer.y),
      );
    } else if (tool == EditorTool.shapes) {
      _startShape(page, pointer, kind: _tools.shape);
    } else if (!alongTool && _tools.straight.contains(tool)) {
      _startShape(page, pointer, kind: ShapeKind.line, levels: true);
    } else {
      _startDraft(page, pointer);
    }
  }

  void _cancelGesture() {
    final gesture = _gesture;
    _gesture = null;
    _guide = null;
    drawnAlong.value = null;
    _holdTimer?.cancel();
    switch (gesture) {
      case null:
        return;
      case _StrokeDraft():
        _stopWritingSound(gesture);
        gesture.page.active.value = const [];
      case _ShapeDraft():
        gesture.page.active.value = const [];
      case _Erase():
        gesture.page.eraser.value = null;
        gesture.page.apply(gesture.change.inverse);
      case _LassoDraft():
        gesture.page.lasso.value = const [];
      case _SelectionDrag():
        gesture.page.transformSelection(null);
      case _LaserDraft():
        gesture.page.laser.value = gesture.page.laser.value.withoutLast;
        _fadeLaserSoon();
      case _TextTap():
        break;
    }
  }

  /// The pages with laser lines on them, and what fades those.
  final _laserPages = <PageInk>{};
  Timer? _laserTimer;

  /// Starts a line of the laser pointer. The lines before it stay as long as
  /// there are new ones, so a word can be underlined and circled.
  void _startLaser(PageInk page, InkPointer pointer) {
    _laserTimer?.cancel();
    if (_laserPages.any((page) => page.laser.value.isFading)) _clearLaser();
    _laserPages.add(page);
    page.laser.value = page.laser.value.startingAt(
      Offset(pointer.x, pointer.y),
      toolColor!,
    );
    _gesture = _LaserDraft(
      page: page,
      pointer: pointer.pointer,
      isPen: pointer.isPen,
    );
  }

  void _fadeLaserSoon() {
    _laserTimer?.cancel();
    _laserTimer = Timer(LaserMarks.staysFor, () {
      for (final page in _laserPages.where(_pages.contains)) {
        page.laser.value = page.laser.value.fading;
      }
      _laserTimer = Timer(LaserMarks.fadesFor, _clearLaser);
    });
  }

  void _clearLaser() {
    for (final page in _laserPages.where(_pages.contains)) {
      page.laser.value = const LaserMarks();
    }
    _laserPages.clear();
  }

  /// Each PDF page's letters, by page ID, read as the highlighter first
  /// touches the page.
  final _letters = <String, List<Rect>>{};

  /// Starts reading the letters on [page], if it's a PDF page, so a
  /// highlighter stroke can snap to them.
  void _readLetters(PageInk page) {
    final pdfPage = page.pdfPage;
    if (pdfPage == null ||
        tool != EditorTool.highlighter ||
        !_tools.snapHighlights ||
        _letters.containsKey(page.pageId)) {
      return;
    }
    _letters[page.pageId] = const [];
    pdfPage.letterBoxes().then(
      (letters) => _letters[page.pageId] = letters,
      onError: (Object error, StackTrace stackTrace) {
        _report(error, stackTrace);
        return const <Rect>[];
      },
    );
  }

  /// [stroke] as neat highlights over the words of the PDF page it's on,
  /// one strip per line; null if it isn't highlighter on a PDF page's text.
  List<Stroke>? _snapToText(PageInk page, Stroke stroke) {
    if (!_tools.snapHighlights ||
        (stroke.tool != StrokeTool.highlighter &&
            stroke.tool != StrokeTool.highlighterLine)) {
      return null;
    }
    final letters = _letters[page.pageId];
    if (letters == null || letters.isEmpty) return null;
    final lines = highlightedLines(letters, [
      for (final point in stroke.points) Offset(point.x, point.y),
    ], stroke.width);
    if (lines.isEmpty) return null;
    return [
      for (final (i, line) in lines.indexed)
        _highlightOver(stroke, line, i == 0 ? stroke.id : _uuid.v7()),
    ];
  }

  /// An even highlighter strip covering [line], a line of text, in
  /// [stroke]'s color.
  static Stroke _highlightOver(Stroke stroke, Rect line, String id) {
    final width = line.height * 1.15;
    // Its round ends reach past its points by half its width; keep most of
    // that within the words.
    final inset = math.min(width * 0.35, line.width / 2);
    return Stroke(
      id: id,
      pageId: stroke.pageId,
      tool: StrokeTool.highlighterLine,
      color: stroke.color,
      width: width,
      points: [
        StrokePoint(x: line.left + inset, y: line.center.dy),
        StrokePoint(x: line.right - inset, y: line.center.dy),
      ],
      startedAt: stroke.startedAt,
    );
  }

  void _startDraft(PageInk page, InkPointer pointer) {
    final strokeTool = _tools.strokeToolOf(tool);
    if (strokeTool == null) return;
    _readLetters(page);
    final steadiness = _tools.steadinessOf(tool);
    final draft = _StrokeDraft(
      page: page,
      pointer: pointer.pointer,
      isPen: pointer.isPen,
      tool: strokeTool,
      color: toolColor!,
      width: toolSize,
      id: _uuid.v7(),
      startedAt: _clock(),
      startTime: pointer.timeStamp,
      pattern: tool == EditorTool.tape ? _tools.tapePattern?.name : null,
      roundEnds: tool == EditorTool.tape ? _tools.tapeRoundEnds : 0,
      // It would take the bends out of a line round a tool.
      steady: steadiness > 0 && (_guide?.isStraight ?? true)
          ? SteadyInk(steadiness)
          : null,
    );
    _gesture = draft;
    _addPoint(draft, pointer);
    _showDraft(draft);
    _watchForHold(draft, pointer);
    _startWritingSound(draft, pointer);
  }

  /// Starts the sound of [draft]'s tool on paper, if writing sounds; not
  /// while recording, which would hear it.
  void _startWritingSound(_StrokeDraft draft, InkPointer pointer) {
    final sound = _writingSound;
    final kind = writingSoundOf(draft.tool);
    if (sound == null || kind == null) return;
    if (!_tools.writingSound || _recording != null) return;
    sound.start(kind, volume: _tools.writingSoundVolume);
    draft
      ..sounds = true
      ..soundFrom = Offset(pointer.x, pointer.y)
      ..soundAt = pointer.timeStamp;
  }

  /// Tells the sound of [draft] how fast [pointer] moves now.
  void _moveWritingSound(_StrokeDraft draft, InkPointer pointer) {
    if (!draft.sounds) return;
    final at = Offset(pointer.x, pointer.y);
    final from = draft.soundFrom;
    final since = draft.soundAt;
    draft
      ..soundFrom = at
      ..soundAt = pointer.timeStamp;
    if (from == null || since == null) return;
    final seconds =
        (pointer.timeStamp - since).inMicroseconds /
        Duration.microsecondsPerSecond;
    if (seconds <= 0) return;
    // In logical pixels, so it sounds the same at any zoom.
    _writingSound?.move((at - from).distance / pointer.pixel / seconds);
  }

  void _stopWritingSound(_StrokeDraft draft) {
    if (!draft.sounds) return;
    draft.sounds = false;
    _writingSound?.stop();
  }

  /// How far a pointer may wobble while it holds still, in pixels.
  static const _holdWobble = 6.0;

  /// Starts counting how long the pointer drawing [draft] holds still, or
  /// starts over if it moved on.
  void _watchForHold(_StrokeDraft draft, InkPointer pointer) {
    // Along a tool it's neat already.
    if (!_tools.holdForShapes || (_guide?.touched ?? false)) {
      _holdTimer?.cancel();
      return;
    }
    final at = Offset(pointer.x, pointer.y);
    final since = draft.holdingAt;
    if (since != null && (at - since).distance <= _holdWobble * pointer.pixel) {
      return;
    }
    draft.holdingAt = at;
    _holdTimer?.cancel();
    _holdTimer = Timer(_tools.holdTime, () => _makeNeat(draft));
  }

  /// Shows [draft] as the neat shape it looks like, if it does.
  void _makeNeat(_StrokeDraft draft) {
    if (_gesture != draft) return;
    final neat = recognizeShape([
      for (final point in draft.points) Offset(point.x, point.y),
    ], onlyLines: draft.tool.isTape);
    if (neat == null) return;
    draft
      ..neat = neat
      ..neatAsDrawn = neat
      ..neatAt = Offset(draft.points.last.x, draft.points.last.y);
    // Moving the shape isn't writing.
    _stopWritingSound(draft);
    _showDraft(draft);
  }

  /// Moves the end of the line, or resizes the shape, that [draft] became
  /// while the pointer was held still. Moves as small as a finger makes
  /// when it lifts change nothing.
  void _dragNeat(_StrokeDraft draft, InkPointer pointer) {
    final at = Offset(pointer.x, pointer.y);
    final from = draft.neatAt!;
    if (!draft.draggingNeat &&
        (at - from).distance <= 2 * _holdWobble * pointer.pixel) {
      return;
    }
    draft
      ..draggingNeat = true
      ..neat = draft.neatAsDrawn!.draggedTo(at, from: from);
    _showDraft(draft);
  }

  /// Adds the pointer's position, skipping moves too small to matter.
  /// Returns whether a point was added.
  bool _addPoint(
    _StrokeDraft draft,
    InkPointer pointer, {
    bool keepPressure = false,
  }) {
    final last = draft.points.lastOrNull;
    if (last != null) {
      final dx = pointer.x - last.x;
      final dy = pointer.y - last.y;
      if (dx * dx + dy * dy < _minStep * _minStep) return false;
    }
    draft.points.add(
      StrokePoint(
        x: pointer.x,
        y: pointer.y,
        pressure: keepPressure && last != null
            ? last.pressure
            : pointer.pressure ?? StrokePoint.defaultPressure,
        tilt: pointer.tilt,
        orientation: pointer.orientation,
        time: (pointer.timeStamp - draft.startTime).inMilliseconds,
      ),
    );
    return true;
  }

  /// Smallest distance between points, in page points.
  static const _minStep = 0.2;

  void _showDraft(_StrokeDraft draft) {
    draft.page.active.value = [
      RenderedStroke(_strokeFrom(draft), isComplete: false),
    ];
  }

  Stroke _strokeFrom(_StrokeDraft draft) {
    final neat = draft.neat;
    return Stroke(
      id: draft.id,
      pageId: draft.page.pageId,
      tool: neat == null ? draft.tool : draft.tool.even,
      color: draft.color,
      width: neat == null ? draft.width : _averageWidth(draft),
      points: List.unmodifiable(
        neat == null
            ? draft.steady?.steady(draft.points) ?? draft.points
            : [
                for (final point in neat.outline)
                  StrokePoint(x: point.dx, y: point.dy),
              ],
      ),
      startedAt: draft.startedAt,
      pattern: draft.tool.isTape ? draft.pattern : null,
      roundEnds: draft.tool.isTape ? draft.roundEnds : 0,
    );
  }

  /// How thick [draft] is on average, for an even line as bold as it.
  static double _averageWidth(_StrokeDraft draft) {
    var sum = 0.0;
    for (final point in draft.points) {
      sum += 2 * strokeHalfWidth(draft.tool, draft.width, point.pressure);
    }
    return sum / draft.points.length;
  }

  /// Starts dragging the selection if [pointer] is on it, resizing it if
  /// it's on a resize handle, or turning it if it's on the turning
  /// handle. Returns whether it did.
  bool _startSelectionDrag(PageInk page, InkPointer pointer) {
    final selected = page.selection.value;
    if (selected == null) return false;
    final at = Offset(pointer.x, pointer.y);
    final resizeHandle = selected.handleAt(
      at,
      reach: pointer.hitRadius,
      pixel: pointer.pixel,
    );
    final turnHandle = selected
        .turnHandle(pixel: pointer.pixel, pageHeight: page.height)
        .handle;
    final _DragKind kind;
    if (resizeHandle != null) {
      kind = _DragKind.resize;
    } else if ((at - turnHandle).distance <= pointer.hitRadius) {
      kind = _DragKind.turn;
    } else if (selected.covers(at) && !_justDrawnShape) {
      kind = _DragKind.move;
    } else {
      return false;
    }
    _gesture = _SelectionDrag(
      page: page,
      pointer: pointer.pointer,
      isPen: pointer.isPen,
      start: at,
      kind: kind,
      handle: resizeHandle,
      box: selected.box,
      tilt: selected.tilt,
      turned: selected.turned,
    );
    return true;
  }

  /// Starts a lasso, which selects the ink and images it goes around.
  void _startLasso(PageInk page, InkPointer pointer) {
    final at = Offset(pointer.x, pointer.y);
    final lasso = _LassoDraft(
      page: page,
      pointer: pointer.pointer,
      isPen: pointer.isPen,
    )..points.add(at);
    _gesture = lasso;
    page.lasso.value = List.unmodifiable(lasso.points);
  }

  /// Whether a lasso through [points] stayed within [radius] of where it
  /// started, like a tap.
  static bool _isTap(List<Offset> points, double radius) =>
      points.every((point) => (point - points.first).distance <= radius);

  SelectionTransform _dragTransform(_SelectionDrag drag, InkPointer pointer) {
    final at = Offset(pointer.x, pointer.y);
    return switch (drag.kind) {
      _DragKind.move => SelectionTransform.move(drag.box, at - drag.start),
      _DragKind.resize => SelectionTransform.resize(
        drag.box,
        at - drag.start,
        handle: drag.handle!,
        axis: drag.tilt,
      ),
      _DragKind.turn => SelectionTransform.rotate(
        drag.box,
        drag.start,
        at,
        turned: drag.turned,
      ),
    };
  }

  /// Lets go of the selection, putting selected ink back among the page's
  /// strokes.
  void _deselect() {
    final page = _selectionPage;
    if (page == null) return;
    _selectionPage = null;
    _justDrawnShape = false;
    page.deselect();
    notifyListeners();
  }

  /// Starts a [kind] shape in the picked tool's ink. With [levels], a line
  /// that's nearly level or upright becomes exactly so.
  void _startShape(
    PageInk page,
    InkPointer pointer, {
    required ShapeKind kind,
    bool levels = false,
  }) {
    _readLetters(page);
    final at = Offset(pointer.x, pointer.y);
    final draft = _ShapeDraft(
      page: page,
      pointer: pointer.pointer,
      isPen: pointer.isPen,
      kind: kind,
      levels: levels,
      tool: _tools.strokeToolOf(tool)!.even,
      color: toolColor!,
      width: toolSize,
      id: _uuid.v7(),
      startedAt: _clock(),
      from: at,
      pattern: tool == EditorTool.tape ? _tools.tapePattern?.name : null,
      roundEnds: tool == EditorTool.tape ? _tools.tapeRoundEnds : 0,
    );
    _gesture = draft;
    _showShape(draft);
  }

  /// Drags [draft] to [at], as big as the tool on the page lets it be, which
  /// [guide] keeps it off.
  void _dragShape(_ShapeDraft draft, Offset at, Guide? guide) {
    draft.dragTo(at);
    if (guide == null) return;
    bool fits(Offset to) {
      if (runsAlong(draft.kind)) return !guide.blocks(draft.from, to);
      final points = [
        for (final point in shapePoints(
          draft.kind,
          draft.from,
          to,
          width: draft.width,
        ))
          Offset(point.x, point.y),
      ];
      for (var i = 1; i < points.length; i++) {
        if (guide.blocks(points[i - 1], points[i])) return false;
      }
      return true;
    }

    // Made level, a line could end past the edge.
    if (fits(draft.to)) return;
    if (fits(at)) {
      draft.to = at;
      return;
    }
    var (small, big) = (0.0, 1.0);
    for (var i = 0; i < 10; i++) {
      final between = (small + big) / 2;
      if (fits(Offset.lerp(draft.from, at, between)!)) {
        small = between;
      } else {
        big = between;
      }
    }
    draft.to = Offset.lerp(draft.from, at, small)!;
  }

  /// Shapes smaller than this, in page points, are taps.
  static const _minShapeSize = 1.0;

  void _showShape(_ShapeDraft draft) {
    draft.page.active.value = [RenderedStroke(_shapeFrom(draft))];
  }

  Stroke _shapeFrom(_ShapeDraft draft) => Stroke(
    id: draft.id,
    pageId: draft.page.pageId,
    tool: draft.tool,
    color: draft.color,
    width: draft.width,
    points: List.unmodifiable(
      shapePoints(draft.kind, draft.from, draft.to, width: draft.width),
    ),
    startedAt: draft.startedAt,
    pattern: draft.tool.isTape ? draft.pattern : null,
    roundEnds: draft.tool.isTape ? draft.roundEnds : 0,
  );

  void _startErase(PageInk page, InkPointer pointer) {
    final erase = _Erase(
      page: page,
      pointer: pointer.pointer,
      isPen: pointer.isPen,
      wholeStrokes: _tools.eraseWholeStrokes,
      radius: _tools.sizeOf(EditorTool.eraser) / 2,
      last: Offset(pointer.x, pointer.y),
    );
    _gesture = erase;
    _eraseTo(erase, pointer);
  }

  /// Erases along the line from the last eraser position to [pointer],
  /// updating the page straight away. The whole gesture is saved, and undone,
  /// as one change when the pointer lifts.
  void _eraseTo(_Erase erase, InkPointer pointer) {
    final to = Offset(pointer.x, pointer.y);
    final sweep = EraserSweep(erase.last, to, erase.radius);
    erase.last = to;
    erase.page.eraser.value = EraserCursor(to, erase.radius);
    final area = sweep.bounds;
    final removed = <Stroke>[];
    final added = <Stroke>[];
    for (final rendered in erase.page.strokes.value) {
      if (!rendered.bounds.overlaps(area)) continue;
      final stroke = rendered.stroke;
      if (erase.wholeStrokes) {
        if (touchesStroke(stroke, sweep)) removed.add(stroke);
        continue;
      }
      final pieces = eraseFromStroke(stroke, sweep);
      if (pieces == null) continue;
      removed.add(stroke);
      for (final points in pieces) {
        // Pieces keep the stroke's start time, so they stay in its place in
        // the drawing order and stay in sync with any recording.
        added.add(
          stroke.copyWith(id: _uuid.v7(), points: List.unmodifiable(points)),
        );
      }
    }
    if (removed.isEmpty) return;
    erase.page.apply(PageChange(addedStrokes: added, removedStrokes: removed));
    erase.track(removed: removed, added: added);
  }

  /// Opens the notebook: all its pages, and what's on those around the one
  /// it opens at. The others are read as they're needed.
  Future<void> _loadPages() async {
    final pages = <PageInk>[];
    final pdfs = <String, OpenPdf?>{};
    var fonts = const <String>{};
    try {
      // Images deleted in an earlier session can't come back now.
      await _imageRepository.deleteUnused(notebookId);
    } catch (error, stackTrace) {
      // They're deleted next time.
      _report(error, stackTrace);
    }
    try {
      _drawWithFinger = await _settings.drawWithFinger();
      _twoPages = await _settings.twoPages(notebookId);
      _penDetected = await _settings.penDetected();
      _tools = await _settings.toolPreferences();
      _openWritingSound(_tools.writingSound);
      _toolBars = await _settings.toolBars();
      _colors = await _settings.colorPreferences();
      _text = await _settings.textPreferences();
      for (final page in await _pageRepository.getPages(notebookId)) {
        pages.add(
          PageInk.unloaded(page, pdfPage: await _pdfPage(page.pdf, pdfs)),
        );
      }
      _tape.addAll(await _pageRepository.getTape(notebookId));
      fonts = await _pageRepository.getFonts(notebookId);
    } catch (error, stackTrace) {
      _report(error, stackTrace);
      _hasError = true;
    }
    _pdfs.addAll(pdfs.values.nonNulls);
    if (_disposed) {
      for (final page in pages) {
        page.dispose();
      }
      _closePdfs();
      return;
    }
    _pages = pages;
    for (final page in pages.skip(math.max(0, (_openAt ?? 0) - 1)).take(3)) {
      await _load(page);
      if (_disposed) return;
    }
    _readLinksNear(_currentPage);
    _fillPlanner();
    await _loadUndo();
    _readyFonts([?_text.font, ...fonts]);
    _pagesLoaded = true;
    if (!_hasError && pages.isNotEmpty) _acceptDrops(true);
    notifyListeners();
    unawaited(_loadPagesNeeded());
  }

  /// Lets images from other apps be dropped on the pages while [accept].
  void _acceptDrops(bool accept) {
    if (_acceptingDrops == accept) return;
    _acceptingDrops = accept;
    unawaited(_imageRepository.acceptDrops(accept).catchError(_report));
  }

  /// Starts recording audio into the notebook, if the user lets the app
  /// use the microphone. Returns whether they do. Recording goes on in
  /// the background, until it's stopped or the notebook closes. Not while
  /// it [recordsElsewhere].
  Future<bool> startRecording() async {
    if (_recording != null || _startingRecording) return true;
    _startingRecording = true;
    try {
      await closePlayer();
      if (!await _recordingRepository.requestMicrophone() || _disposed) {
        return false;
      }
      final recording = await _recordingRepository.startRecording(notebookId);
      if (_disposed) {
        _stopWithoutWaiting(recording);
      } else {
        _recording = recording;
        _recordedBefore = Duration.zero;
        _recordingSince = _clock();
        _startSoundChecks(recording);
        notifyListeners();
      }
      return true;
    } finally {
      _startingRecording = false;
    }
  }

  /// Whether a notebook open beside this one is being recorded into. There's
  /// one microphone, so this one can't be until that stops, and nothing plays
  /// that would be in the recording.
  bool get recordsElsewhere {
    final into = _recordingRepository.recordingInto;
    return into != null && into != notebookId;
  }

  /// Opens the device's settings where the user can let the app use the
  /// microphone, after they said no.
  Future<void> openPermissionSettings() =>
      _recordingRepository.openPermissionSettings();

  /// Stops recording, and returns the saved recording, or null if nothing
  /// was recorded.
  Future<Recording?> stopRecording() async {
    final recording = _recording;
    if (recording == null) return null;
    _recording = null;
    _recordedBefore = Duration.zero;
    _recordingSince = null;
    _stopSoundChecks();
    notifyListeners();
    return recording.stop();
  }

  /// Pauses recording until [resumeRecording]. The time paused isn't in
  /// the recording.
  Future<void> pauseRecording() async {
    final recording = _recording;
    if (recording == null || recording.isPaused || _changingPause) return;
    final pausedAt = _clock();
    _changingPause = true;
    try {
      await recording.pause();
    } finally {
      _changingPause = false;
    }
    // Stopped meanwhile.
    if (_recording != recording) return;
    if (_recordingSince case final since?) {
      _recordedBefore += pausedAt.difference(since);
    }
    _recordingSince = null;
    _stopSoundChecks();
    notifyListeners();
  }

  /// Goes on recording after a pause. If it fails, recording stays
  /// paused.
  Future<void> resumeRecording() async {
    final recording = _recording;
    if (recording == null || !recording.isPaused || _changingPause) return;
    _changingPause = true;
    try {
      await recording.resume();
    } finally {
      _changingPause = false;
    }
    if (_recording != recording) return;
    _recordingSince = _clock();
    _startSoundChecks(recording);
    notifyListeners();
  }

  void _startSoundChecks(ActiveRecording recording) => _soundChecks =
      Timer.periodic(soundCheckInterval, (_) => _checkSound(recording));

  void _stopSoundChecks() {
    _soundChecks?.cancel();
    _soundChecks = null;
    _silentChecks = 0;
    _noSound = null;
  }

  /// Notices when [recording] gets no sound, and when it does again.
  Future<void> _checkSound(ActiveRecording recording) async {
    final NoSoundReason? reason;
    try {
      reason = await recording.whyNoSound();
    } catch (error, stackTrace) {
      // Recording goes on; only the checks end.
      _soundChecks?.cancel();
      _report(error, stackTrace);
      return;
    }
    // Paused or stopped meanwhile.
    if (_soundChecks == null || _recording != recording) return;
    _silentChecks = reason == null ? 0 : _silentChecks + 1;
    final noSound = _silentChecks > silentChecksAllowed ? reason : null;
    if (noSound == _noSound) return;
    if (_noSound == null && noSound != null) _soundLost.add(noSound);
    _noSound = noSound;
    notifyListeners();
  }

  /// Opens [recording] in the player and plays it, from where it was left
  /// if it played before. Not while recording.
  Future<void> listen(Recording recording) async {
    if (_disposed || _recording != null || _startingRecording) return;
    final change = ++_playerChanges;
    // What's playing stops at once, but stays in the player until the
    // next recording is ready, so the player doesn't flash in between.
    if (_playback case final previous?) {
      unawaited(previous.pause().catchError(_report));
    }
    final playback = await _recordingRepository.open(recording.id);
    if (_disposed || change != _playerChanges) {
      await _recordingRepository.close(playback);
      return;
    }
    unawaited(_releasePlayback());
    _playback = playback;
    _listeningTo = recording;
    _playbackPosition.value = Duration.zero;
    _positionSubscription = playback.positions.listen(
      (position) => _playbackPosition.value = position,
      onError: _report,
    );
    _playingSubscription = playback.playing.listen((playing) {
      if (playing == _isPlaying) return;
      _isPlaying = playing;
      notifyListeners();
    }, onError: _report);
    notifyListeners();
    if (_playbackSpeed != 1) await playback.setSpeed(_playbackSpeed);
    if (_resumeAt[recording.id] case final position?) {
      await playback.seek(position);
    }
    await _recordingRepository.play(playback);
  }

  /// Plays the recording in the player if it's paused, or pauses it.
  void togglePlaying() {
    final playback = _playback;
    if (playback == null) return;
    // Shown at once; the player confirms it.
    _isPlaying = !_isPlaying;
    notifyListeners();
    unawaited(
      (_isPlaying ? _recordingRepository.play(playback) : playback.pause())
          .catchError(_report),
    );
  }

  /// Moves the recording in the player to [position].
  void seekPlayback(Duration position) {
    final playback = _playback;
    if (playback == null) return;
    final clamped = position < Duration.zero
        ? Duration.zero
        : position > playback.duration
        ? playback.duration
        : position;
    _playbackPosition.value = clamped;
    unawaited(playback.seek(clamped).catchError(_report));
  }

  /// Moves the recording in the player [by] forward, or back if it's
  /// negative.
  void skipPlayback(Duration by) => seekPlayback(_playbackPosition.value + by);

  /// Plays recordings at [speed], from now on.
  void setPlaybackSpeed(double speed) {
    _playbackSpeed = speed;
    notifyListeners();
    if (_playback case final playback?) {
      unawaited(playback.setSpeed(speed).catchError(_report));
    }
  }

  /// Closes the player, remembering where the recording was, and goes
  /// back to writing.
  Future<void> closePlayer() async {
    // Also stops a recording still opening from showing.
    _playerChanges++;
    if (!isListening) return;
    final closing = _releasePlayback();
    _playbackPosition.value = Duration.zero;
    notifyListeners();
    await closing;
  }

  /// Takes the recording out of the player, remembering where it was,
  /// and closes it. The returned future completes once it's closed.
  Future<void> _releasePlayback() {
    final playback = _playback;
    final recording = _listeningTo;
    if (playback == null || recording == null) return Future.value();
    // Played to the end, it starts over next time.
    final position = _playbackPosition.value;
    if (position < playback.duration - const Duration(seconds: 1)) {
      _resumeAt[recording.id] = position;
    } else {
      _resumeAt.remove(recording.id);
    }
    _playback = null;
    _listeningTo = null;
    _isPlaying = false;
    _stopFollowingPlayback();
    return _recordingRepository.close(playback).catchError(_report);
  }

  void _stopFollowingPlayback() {
    _positionSubscription?.cancel();
    _positionSubscription = null;
    _playingSubscription?.cancel();
    _playingSubscription = null;
  }

  /// Deletes [recording] and its audio. Ink written during it stays.
  Future<void> deleteRecording(Recording recording) async {
    if (_listeningTo?.id == recording.id) await closePlayer();
    _resumeAt.remove(recording.id);
    await _recordingRepository.deleteRecording(recording.id);
  }

  /// Stops [recording] without waiting, reporting any error.
  void _stopWithoutWaiting(ActiveRecording recording) =>
      unawaited(recording.stop().then<void>((_) {}, onError: _report));

  /// Writes the notebook as a PDF, as it looks now, and returns the file's
  /// path. Pages from PDFs are copied as they are, so their text stays
  /// selectable.
  Future<String> exportPdf() => _exporting(() async {
    final pages = <PageExport>[];
    final fonts = <String?, Uint8List>{};
    for (final page in [..._pages]) {
      pages.add(await _exportOf(page, fonts));
      // Lets the screen redraw between the pages of a long notebook.
      await Future<void>.delayed(Duration.zero);
    }
    return _pdfRepository.exportPdf(
      pages,
      title: _notebook?.title ?? Notebook.defaultTitle,
    );
  });

  /// Writes the notebook, as it is now, to a file to go on writing in with
  /// this app, and returns the file's path. A recording that's still going
  /// isn't in it.
  Future<String> exportNotebook() => _exporting(() async {
    final files = _notebookFileRepository;
    if (files == null) throw StateError('No notebook files here');
    await saved;
    return files.exportNotebook(notebookId);
  });

  /// Writes the page being viewed as a PNG image, as it looks now, and
  /// returns the file's path.
  Future<String> exportPageImage() => _exporting(
    () async => _pdfRepository.exportPageImage(
      await _exportOf(_pages[_currentPage], {}),
      title: _notebook?.title ?? Notebook.defaultTitle,
      pageNumber: _currentPage + 1,
    ),
  );

  /// Makes a file to share with [make], and tells the screen meanwhile.
  Future<String> _exporting(Future<String> Function() make) async {
    _isExporting = true;
    notifyListeners();
    try {
      return await make();
    } finally {
      _isExporting = false;
      if (!_disposed) notifyListeners();
    }
  }

  /// [page] as it looks now, to export. [fonts] holds the fonts' files read
  /// so far, by key, so pages share them.
  Future<PageExport> _exportOf(
    PageInk page,
    Map<String?, Uint8List> fonts,
  ) async {
    final content = await contentOf(page);
    final onDark = page.pdf == null && isDarkPaper(page.paper.color);
    final ink = [
      for (final stroke in content.strokes)
        // Tape that shows what's under it would hide it.
        if (!page.shownThrough.value.contains(stroke.id))
          ...strokeShapes(stroke, onDark: onDark),
    ];
    final files = await _imageRepository.filesOf({
      for (final image in content.images) image.fileId,
    });
    final texts = <TextExport>[];
    // Text the PDF can't show goes in as pictures.
    final drawnTexts = <ImageExport>[];
    final textLines = <PdfShape>[];
    final pageSize = Size(page.width, page.height);
    final planner = switch (page.paper.template) {
      final template? => [
        ...plannerPrint(template, pageSize).labels,
        ...plannerEntries(
          template,
          pageSize,
          plannerFill.value.items,
          plannerFill.value.focusLog,
          subjectLog: plannerFill.value.subjectLog,
          subjects: plannerFill.value.subjects,
        ),
      ],
      null => const <PageText>[],
    };
    // A planner's printing lies under what's typed on it.
    for (final text in [...planner, ...content.texts]) {
      final font = fonts[text.font] ??= await _fontRepository.bytesOf(
        text.font,
      );
      textLines.addAll(tableShapes(text));
      for (final plain in plainTextsOf(text)) {
        if (textExports(plain, font) case final exports?) {
          texts.addAll(exports);
        } else {
          drawnTexts.add(await drawText(plain));
        }
      }
    }
    return PageExport(
      width: page.width,
      height: page.height,
      pdf: page.pdf,
      paper: paperShapes(
        page.paper,
        Size(page.width, page.height),
        // It would cover the PDF's page.
        filled: page.pdf == null,
      ),
      images: [
        for (final image in content.images)
          if (files[image.fileId] case final file?)
            ImageExport(
              path: file.path,
              format: file.format,
              x: image.x,
              y: image.y,
              width: image.width,
              height: image.height,
              crop: image.crop,
              rotation: image.rotation,
            ),
        ...drawnTexts,
      ],
      texts: texts,
      ink: [...textLines, ...ink],
    );
  }

  /// The page of the PDF [ref] points to, opening its file into [open] if
  /// it isn't yet.
  Future<OpenPdfPage?> _pdfPage(
    PdfPageRef? ref,
    Map<String, OpenPdf?> open,
  ) async {
    if (ref == null) return null;
    if (!open.containsKey(ref.fileId)) {
      try {
        open[ref.fileId] = await _pdfRepository.open(ref.fileId);
      } on PdfLeftOutException {
        _leftOutPdfs.add(ref.fileId);
        open[ref.fileId] = null;
      } catch (error, stackTrace) {
        // The pages still open, without their PDF.
        _report(error, stackTrace);
        open[ref.fileId] = null;
      }
    }
    return open[ref.fileId]?.pages.elementAtOrNull(ref.index);
  }

  /// Whether a PDF of the notebook is left out, so its pages are blank: the
  /// app closed while it read that PDF. See [showLeftOutPdfs].
  bool get leavesOutPdf => _leftOutPdfs.isNotEmpty;

  /// Shows the PDFs left out after all.
  Future<void> showLeftOutPdfs() async {
    final leftOut = {..._leftOutPdfs};
    _leftOutPdfs.clear();
    for (final fileId in leftOut) {
      await _pdfRepository.showAgain(fileId);
    }
    final open = <String, OpenPdf?>{};
    for (final page in _pages) {
      if (page.pdf case final pdf? when leftOut.contains(pdf.fileId)) {
        page.pdfPage = await _pdfPage(pdf, open);
      }
    }
    _pdfs.addAll(open.values.nonNulls);
    if (_disposed) return _closePdfs();
    notifyListeners();
    _readLinksNear(_currentPage);
  }

  void _closePdfs() {
    for (final pdf in _pdfs) {
      unawaited(pdf.close().catchError(_report));
    }
    _pdfs.clear();
  }

  void _onNotebook(Notebook? notebook) {
    _notebook = notebook;
    _notebookLoaded = true;
    notifyListeners();
  }

  void _onNotebookError(Object error, StackTrace stackTrace) {
    _report(error, stackTrace);
    _hasError = true;
    _notebookLoaded = true;
    notifyListeners();
  }

  void _report(Object error, StackTrace stackTrace) {
    FlutterError.reportError(
      FlutterErrorDetails(
        exception: error,
        stack: stackTrace,
        library: 'editor',
      ),
    );
  }

  /// Saves a version, if it changed, and the undo steps when the app goes
  /// to the background, where Android may close it.
  /// The app went into the background: saves, and lets go of the phone's
  /// sound until it's back.
  void appPaused() {
    _openWritingSound(false);
    saveNow();
  }

  void appResumed() {
    _openWritingSound(_tools.writingSound);
    unawaited(refreshPhoneCalendar());
  }

  /// Saves the undo steps now, and a version if it changed and the last is
  /// old enough.
  void saveNow() {
    _saveUndoNow();
    unawaited(_saveVersion());
  }

  /// Puts back the undo steps saved when the notebook was last open.
  Future<void> _loadUndo() async {
    final repository = _undoRepository;
    if (repository == null || _hasError) return;
    try {
      final saved = await repository.load(notebookId);
      if (saved == null || _disposed) return;
      _history.restore(undoable: saved.undoable, redoable: saved.redoable);
    } catch (error, stackTrace) {
      // Undo starts empty instead.
      _report(error, stackTrace);
    }
  }

  void _saveUndoSoon() {
    if (_undoRepository == null) return;
    _undoSaveTimer?.cancel();
    _undoSaveTimer = Timer(undoSaveDelay, _saveUndoNow);
  }

  /// Saves the undo steps after the changes waiting to be saved, so they
  /// match the pages.
  void _saveUndoNow() {
    final repository = _undoRepository;
    final timer = _undoSaveTimer;
    if (repository == null || timer == null) return;
    timer.cancel();
    _undoSaveTimer = null;
    final undoable = _history.undoable;
    final redoable = _history.redoable;
    _enqueue(
      () => repository.save(notebookId, undoable: undoable, redoable: redoable),
    );
  }

  Future<void> _saveVersion() async {
    try {
      await _versionRepository?.saveIfChanged(notebookId);
    } catch (error, stackTrace) {
      // The next check tries again.
      _report(error, stackTrace);
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _clipRepository?.removeListener(notifyListeners);
    _openWritingSound(false);
    unawaited(_designsSubscription?.cancel());
    unawaited(_planSubscription?.cancel());
    unawaited(_phoneSettingsSubscription?.cancel());
    unawaited(_studySubscription?.cancel());
    unawaited(_subjectsSubscription?.cancel());
    unawaited(_pagesToShow.close());
    unawaited(_entriesToAdd.close());
    unawaited(_webLinks.close());
    unawaited(_linksToFollow.close());
    unawaited(_notesToOpen.close());
    unawaited(_pagesChanged.close());
    plannerFill.dispose();
    drawnAlong.dispose();
    _versionTimer?.cancel();
    _saveUndoNow();
    // What was written last is in the history next time it opens, if not
    // now.
    unawaited(_saveVersion());
    _acceptDrops(false);
    _openedFileRepository?.closeNotebook(notebookId, this);
    _imagesOverSubscription.cancel();
    _writingChangesSubscription.cancel();
    _notebookSubscription.cancel();
    _penFirstUsed.close();
    _textWanted.close();
    _stopSoundChecks();
    _laserTimer?.cancel();
    _holdTimer?.cancel();
    _readTimer?.cancel();
    _languageMissing.close();
    _soundLost.close();
    // Closing the notebook ends its recording.
    if (_recording case final recording?) _stopWithoutWaiting(recording);
    _recordingsSubscription.cancel();
    unawaited(_releasePlayback());
    _playbackPosition.dispose();
    for (final page in _pages) {
      page.dispose();
    }
    _closePdfs();
    pictures.dispose();
    super.dispose();
  }
}

/// A touch on tape, which is a tap if it lifts soon and stays in place.
/// A page for the screen to go to: from its top, or in place of the page
/// at [inPlaceOf], where that one is on screen, keeping the view as it is.
/// [inPlaceOf] is that page's index as the screen shows it, before any
/// page just added; [index] counts the pages added.
typedef PageJump = ({int index, int? inPlaceOf});

class _TapeTap {
  const _TapeTap({
    required this.page,
    this.check,
    this.note,
    this.tapeId,
    this.link,
    this.tick,
    this.pdfLink,
    this.textLink,
    required this.pointer,
    required this.at,
    required this.time,
  });

  final PageInk page;

  /// The line of a text whose checkbox was tapped.
  final ({String textId, int line})? check;

  /// The sticky note tapped.
  final PageText? note;

  /// The tape tapped, or where on a planner page the tap goes.
  final String? tapeId;
  final PlannerLink? link;

  /// The to-do whose box on a planner page was tapped, to tick off.
  final PlanItem? tick;

  /// The PDF's link tapped.
  final PdfPageLink? pdfLink;

  /// Where the text tapped leads.
  final PageLink? textLink;
  final int pointer;
  final Offset at;
  final Duration time;
}

/// What one pointer is doing on a page, from down to up.
sealed class _Gesture {
  _Gesture({required this.page, required this.pointer, required this.isPen});

  final PageInk page;
  final int pointer;
  final bool isPen;
}

/// The stroke being drawn.
class _StrokeDraft extends _Gesture {
  _StrokeDraft({
    required super.page,
    required super.pointer,
    required super.isPen,
    required this.tool,
    required this.color,
    required this.width,
    required this.id,
    required this.startedAt,
    required this.startTime,
    this.pattern,
    this.roundEnds = 0,
    this.steady,
  });

  /// Smooths the shakes out of the line, if its tool is set to; [points]
  /// stay as drawn.
  final SteadyInk? steady;

  /// Whether it's making the sound of writing, and where and when the
  /// pointer was last, to tell how fast it moves.
  bool sounds = false;
  Offset? soundFrom;
  Duration? soundAt;

  /// For tape, the pattern printed on it.
  final String? pattern;

  /// For tape, how round its ends are.
  final double roundEnds;

  // Captured when the stroke starts, so changing the tool's color or size
  // mid-stroke can't change it.
  final StrokeTool tool;
  final int color;
  final double width;
  final String id;
  final DateTime startedAt;

  /// The first event's timestamp; point times count from here.
  final Duration startTime;
  final points = <StrokePoint>[];

  /// Where the pointer is holding still.
  Offset? holdingAt;

  /// The neat shape it became once the pointer held still, if it did: now,
  /// and as it was at first, when the pointer was at [neatAt].
  NeatShape? neat;
  NeatShape? neatAsDrawn;
  Offset? neatAt;

  /// Whether the pointer went on since, changing the shape.
  bool draggingNeat = false;
}

/// A shape being dragged out from where the pointer went down.
class _ShapeDraft extends _Gesture {
  _ShapeDraft({
    required super.page,
    required super.pointer,
    required super.isPen,
    required this.kind,
    required this.levels,
    required this.tool,
    required this.color,
    required this.width,
    required this.id,
    required this.startedAt,
    required this.from,
    this.pattern,
    this.roundEnds = 0,
  }) : to = from;

  /// For tape, the pattern printed on it.
  final String? pattern;

  /// For tape, how round its ends are.
  final double roundEnds;

  final ShapeKind kind;
  final bool levels;
  final StrokeTool tool;
  final int color;
  final double width;
  final String id;
  final DateTime startedAt;
  final Offset from;
  Offset to;

  void dragTo(Offset at) => to = levels ? levelled(from, at) : at;
}

/// A touch with the text tool, which is a tap if it stays in place.
class _TextTap extends _Gesture {
  _TextTap({
    required super.page,
    required super.pointer,
    required super.isPen,
    required this.at,
  });

  final Offset at;
}

/// A lasso being drawn around ink to select it.
class _LassoDraft extends _Gesture {
  _LassoDraft({
    required super.page,
    required super.pointer,
    required super.isPen,
  });

  final points = <Offset>[];
}

/// A line of the laser pointer.
class _LaserDraft extends _Gesture {
  _LaserDraft({
    required super.page,
    required super.pointer,
    required super.isPen,
  });
}

enum _DragKind { move, resize, turn }

/// Selected ink being moved, or resized or turned by its handles.
class _SelectionDrag extends _Gesture {
  _SelectionDrag({
    required super.page,
    required super.pointer,
    required super.isPen,
    required this.start,
    required this.kind,
    required this.handle,
    required this.box,
    required this.tilt,
    required this.turned,
  });

  final Offset start;
  final _DragKind kind;

  /// The handle that resizes it, when [kind] is [_DragKind.resize].
  final SelectionHandle? handle;

  /// What the selection's frame went around when the drag started, and how
  /// far it was tilted.
  final Rect box;
  final double tilt;

  /// How far its images were turned when the drag started, if alike.
  final double turned;
}

/// An eraser moving over the page.
class _Erase extends _Gesture {
  _Erase({
    required super.page,
    required super.pointer,
    required super.isPen,
    required this.wholeStrokes,
    required this.radius,
    required this.last,
  });

  final bool wholeStrokes;
  final double radius;

  /// Where the eraser was at the last event.
  Offset last;

  /// Strokes saved before this gesture that it erased, by id.
  final _removed = <String, Stroke>{};

  /// Pieces this gesture cut that are still on the page, by id.
  final _added = <String, Stroke>{};

  /// Everything this gesture changed, as one undoable change.
  PageChange get change => PageChange(
    addedStrokes: _added.values.toList(),
    removedStrokes: _removed.values.toList(),
  );

  void track({required List<Stroke> removed, required List<Stroke> added}) {
    for (final stroke in removed) {
      // A piece cut earlier in this gesture was never saved, so erasing it
      // again only drops it.
      if (_added.remove(stroke.id) == null) _removed[stroke.id] = stroke;
    }
    for (final stroke in added) {
      _added[stroke.id] = stroke;
    }
  }
}

/// A planner entry to add from a planner page: on [day], at [hour] if
/// given, and a to-do if [todo].
typedef PlanAdd = ({DateTime day, int? hour, bool todo});

/// What a planner notebook prints on its pages that changes: the planner's
/// entries and the seconds studied each day, also by subject.
class PlannerFill {
  const PlannerFill({
    this.items = const [],
    this.focusLog = const {},
    this.subjectLog = const {},
    this.subjects = const [],
  });

  final List<PlanItem> items;
  final Map<String, int> focusLog;
  final Map<String, Map<String, int>> subjectLog;
  final List<Subject> subjects;

  PlannerFill copyWith({
    List<PlanItem>? items,
    Map<String, int>? focusLog,
    Map<String, Map<String, int>>? subjectLog,
    List<Subject>? subjects,
  }) => PlannerFill(
    items: items ?? this.items,
    focusLog: focusLog ?? this.focusLog,
    subjectLog: subjectLog ?? this.subjectLog,
    subjects: subjects ?? this.subjects,
  );
}
