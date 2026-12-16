import 'dart:async';
import 'dart:ui' show Rect, Size;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:uuid/uuid.dart';

import '../../../data/repositories/notebook_repository.dart';
import '../../../data/repositories/page_repository.dart';
import '../../../data/repositories/pdf_repository.dart';
import '../../../data/repositories/recording_repository.dart';
import '../../../data/repositories/settings_repository.dart';
import '../../../data/services/pdf_reader.dart';
import '../../../data/services/voice_player.dart';
import '../../../domain/models/color_preferences.dart';
import '../../../domain/models/notebook.dart';
import '../../../domain/models/notebook_page.dart';
import '../../../domain/models/page_export.dart';
import '../../../domain/models/recording.dart';
import '../../../domain/models/stroke.dart';
import '../../../domain/models/stroke_change.dart';
import '../../../domain/models/tool_preferences.dart';
import '../ink/eraser_cursor.dart';
import '../ink/erasing.dart';
import '../ink/ink_pointer.dart';
import '../ink/lasso.dart';
import '../ink/pdf_shapes.dart';
import '../ink/rendered_stroke.dart';
import '../ink/selection_transform.dart';
import '../ink/shapes.dart';
import 'page_ink.dart';
import 'undo_history.dart';

/// State and actions for the editor: the open notebook, its pages and ink,
/// and turning pointer input into strokes or erasing.
///
/// Palm rejection: pens and mice always draw. Fingers draw only while
/// [drawWithFinger] is on, never during a pen stroke, and a second finger
/// cancels a finger stroke, because two fingers mean a gesture. A pen landing
/// during a finger stroke cancels that stroke too: the "finger" was most
/// likely the side of the hand. The first time a pen is used, finger drawing
/// turns off by itself. Erasing follows the same rules.
class EditorViewModel extends ChangeNotifier {
  EditorViewModel({
    required NotebookRepository notebookRepository,
    required this._pageRepository,
    required this._pdfRepository,
    required this._recordingRepository,
    required SettingsRepository settingsRepository,
    required this.notebookId,
    this._uuid = const Uuid(),
    DateTime Function()? clock,
  }) : _settings = settingsRepository,
       _clock = clock ?? (() => DateTime.now().toUtc()) {
    _notebookSubscription = notebookRepository
        .watchNotebook(notebookId)
        .listen(_onNotebook, onError: _onNotebookError);
    ready = _loadPages();
    _playbackPosition.addListener(_fadeUnplayedInk);
    _recordingsSubscription = _recordingRepository
        .watchRecordings(notebookId)
        .listen((recordings) {
          _recordings = recordings;
          notifyListeners();
        }, onError: _report);
    // Recordings cut off when the app was killed, finished while the
    // notebook opens.
    unawaited(
      _recordingRepository.finishCutOff(notebookId).catchError(_report),
    );
  }

  final String notebookId;
  final PageRepository _pageRepository;
  final PdfRepository _pdfRepository;
  final RecordingRepository _recordingRepository;
  final SettingsRepository _settings;
  final Uuid _uuid;
  final DateTime Function() _clock;
  late final StreamSubscription<Notebook?> _notebookSubscription;
  final _penFirstUsed = StreamController<void>.broadcast();
  final _history = UndoHistory();

  /// Completes once the pages, their ink and the settings are loaded.
  late final Future<void> ready;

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

  /// A pen or finger that touched a page while listening. Lifted near
  /// where it touched, it's a tap, which plays from when the ink under
  /// it was written.
  ({PageInk page, InkPointer down})? _replayTap;

  /// How much earlier than the tapped ink was written playback starts,
  /// since what's written usually follows what's said.
  static const replayLeadIn = Duration(seconds: 2);

  /// The notebook's recordings, oldest first.
  List<Recording> get recordings => _recordings;

  /// The recording open in the player, if any. While one is, pens and
  /// fingers don't write, and the player replaces the tools.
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

  /// Whether audio is being recorded into the notebook.
  bool get isRecording => _recording != null;

  /// When the recording in progress started.
  DateTime? get recordingStartedAt => _recording?.recording.startedAt;

  /// The PDFs the pages show, open while the editor is.
  final _pdfs = <OpenPdf>[];
  List<PageInk> _pages = const [];
  bool _drawWithFinger = true;
  bool _penDetected = false;
  Future<void> _saving = Future.value();
  _Gesture? _gesture;

  /// The page with selected ink, if any.
  PageInk? _selectionPage;

  /// Index of the page being viewed.
  int _currentPage = 0;

  ToolPreferences _tools = const ToolPreferences();
  bool _toolsSaveQueued = false;
  ColorPreferences _colors = const ColorPreferences();
  bool _colorsSaveQueued = false;
  bool _pickingColor = false;

  /// Null while loading, or when the notebook doesn't exist.
  Notebook? get notebook => _notebook;
  bool get isLoading => !_notebookLoaded || !_pagesLoaded;
  bool get hasError => _hasError;
  List<PageInk> get pages => _pages;
  bool get drawWithFinger => _drawWithFinger;
  bool get canUndo => _history.canUndo;
  bool get canRedo => _history.canRedo;

  /// Index of the page being viewed. Page actions, like changing the paper,
  /// act on it.
  int get currentPage => _currentPage;

  /// The ruling of the page being viewed.
  PaperStyle get paper =>
      _pages.isEmpty ? PaperStyle.blank : _pages[_currentPage].paper;

  /// Whether the lasso has selected some ink.
  bool get hasSelection => _selectionPage != null;

  /// The color of the selected ink, or of its first stroke if it has
  /// several. Null if nothing is selected.
  int? get selectionColor =>
      _selectionPage?.selection.value?.strokes.firstOrNull?.stroke.color;

  EditorTool get tool => _tools.tool;

  /// The picked tool's size, in page points.
  double get toolSize => _tools.sizeOf(tool);

  /// The picked tool's color as 32-bit ARGB, or null if it has none.
  int? get toolColor => _tools.colorOf(tool);

  /// Whether the next touch on a page picks the color of the ink there.
  bool get pickingColor => _pickingColor;

  /// Colors used lately, most recent first, as 32-bit ARGB.
  List<int> get recentColors => _colors.recents;

  /// Colors the user keeps, in the order they were added.
  List<int> get favoriteColors => _colors.favorites;

  /// The shape the shapes tool draws.
  ShapeKind get shape => _tools.shape;

  /// Whether the eraser removes whole strokes rather than parts of them.
  bool get eraseWholeStrokes => _tools.eraseWholeStrokes;

  /// Fires when a pen is used for the first time and finger drawing turns
  /// off, so the screen can explain why fingers stopped drawing.
  Stream<void> get onPenFirstUsed => _penFirstUsed.stream;

  /// Completes when every change made so far is saved.
  Future<void> get saved => _saving;

  Future<void> setDrawWithFinger(bool value) {
    _drawWithFinger = value;
    notifyListeners();
    return _enqueue(() => _settings.setDrawWithFinger(value));
  }

  /// Picks the tool for the next stroke. A stroke being drawn keeps the
  /// tool, color and size it started with, so a palm brushing the tool bar
  /// can't spoil it.
  void setTool(EditorTool tool) {
    if (tool == _tools.tool) return;
    _deselect();
    _pickingColor = false;
    _tools = _tools.withTool(tool);
    notifyListeners();
    _saveTools();
  }

  /// Sets the picked tool's size, kept within the tool's range.
  /// Gives the picked tool [color], as 32-bit ARGB, if it has a color.
  void setToolColor(int color) {
    if (toolColor == null) return;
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

  void setToolSize(double size) {
    _tools = _tools.withSize(tool, size);
    notifyListeners();
    _saveTools();
  }

  void setShape(ShapeKind shape) {
    _tools = _tools.withShape(shape);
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
    final hit = _inkAt(page, pointer);
    if (hit == null) return;
    _pickingColor = false;
    if (hasSelection) {
      recolorSelection(hit.stroke.color);
    } else {
      setToolColor(hit.stroke.color);
    }
    notifyListeners();
  }

  /// The topmost ink on [page] under [pointer], if any.
  RenderedStroke? _inkAt(PageInk page, InkPointer pointer) {
    final at = Offset(pointer.x, pointer.y);
    final sweep = EraserSweep(at, at, pointer.hitRadius);
    final selected = page.selection.value?.strokes ?? const [];
    // Selected ink shows above the rest, and later strokes above earlier.
    final ink = [...page.strokes.value, ...selected].reversed;
    return ink
        .where(
          (rendered) =>
              rendered.bounds.overlaps(sweep.bounds) &&
              touchesStroke(rendered.stroke, sweep),
        )
        .firstOrNull;
  }

  /// Puts [color] first among the recent colors.
  void _useColor(int color) {
    _colors = _colors.withRecent(color);
    _saveColors();
  }

  void _saveColors() {
    if (_colorsSaveQueued) return;
    _colorsSaveQueued = true;
    _enqueue(() {
      _colorsSaveQueued = false;
      return _settings.setColorPreferences(_colors);
    });
  }

  void _saveTools() {
    if (_toolsSaveQueued) return;
    _toolsSaveQueued = true;
    _enqueue(() {
      _toolsSaveQueued = false;
      return _settings.setToolPreferences(_tools);
    });
  }

  /// Notes which page is being viewed.
  void setCurrentPage(int index) {
    if (index == _currentPage || index < 0 || index >= _pages.length) return;
    _currentPage = index;
    notifyListeners();
  }

  /// Adds a page after the one being viewed, with the same paper and size,
  /// makes it
  /// the page being viewed, and returns its index.
  int addPage() {
    final current = _pages.isEmpty ? null : _pages[_currentPage];
    final index = current == null ? 0 : _currentPage + 1;
    final page = NotebookPage(
      id: _uuid.v7(),
      notebookId: notebookId,
      position: index,
      paper: paper,
      width: current?.width ?? NotebookPage.a4Width,
      height: current?.height ?? NotebookPage.a4Height,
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
    _enqueue(() => _pageRepository.insertPage(page));
    return index;
  }

  /// Deletes [page] and its ink, which can't be undone. A notebook keeps at
  /// least one page.
  void deletePage(PageInk page) {
    final index = _pages.indexOf(page);
    if (index < 0 || _pages.length < 2) return;
    if (_gesture?.page == page) _cancelGesture();
    if (_selectionPage == page) _deselect();
    _history.forgetPage(page.pageId);
    _pages = [..._pages]..removeAt(index);
    if (index < _currentPage || _currentPage == _pages.length) {
      _currentPage--;
    }
    notifyListeners();
    _enqueue(() => _pageRepository.deletePage(page.pageId));
    // Its painters stop listening when the screen rebuilds, which is allowed
    // after disposal.
    page.dispose();
  }

  /// Rules the page being viewed with [paper].
  void setPaper(PaperStyle paper) {
    if (_pages.isEmpty) return;
    final page = _pages[_currentPage];
    if (page.paper == paper) return;
    page.paper = paper;
    notifyListeners();
    _enqueue(() => _pageRepository.setPaper(page.pageId, paper));
  }

  /// Deletes the selected ink.
  void deleteSelection() {
    _cancelGesture();
    final page = _selectionPage;
    final selected = page?.selection.value;
    if (page == null || selected == null) return;
    _selectionPage = null;
    page.selection.value = null;
    _commit(
      StrokeChange(
        removed: [for (final rendered in selected.strokes) rendered.stroke],
      ),
    );
    notifyListeners();
  }

  /// Changes the selected ink to [color], as 32-bit ARGB.
  void recolorSelection(int color) {
    _cancelGesture();
    final page = _selectionPage;
    final selected = page?.selection.value;
    if (page == null || selected == null) return;
    final before = [for (final rendered in selected.strokes) rendered.stroke];
    final after = [for (final stroke in before) stroke.copyWith(color: color)];
    page.replaceSelection(after);
    _commit(StrokeChange(added: after, removed: before));
    _useColor(color);
    notifyListeners();
  }

  /// Lets go of the selected ink.
  void clearSelection() => _deselect();

  void undo() {
    _cancelGesture();
    _deselect();
    final change = _history.undo();
    if (change == null) return;
    _show(change);
    _save(change);
    notifyListeners();
  }

  void redo() {
    _cancelGesture();
    _deselect();
    final change = _history.redo();
    if (change == null) return;
    _show(change);
    _save(change);
    notifyListeners();
  }

  /// A pointer touched [page].
  void pointerDown(PageInk page, InkPointer pointer) {
    if (isListening) {
      final tap = _replayTap;
      // A pen taps even with a palm on the page.
      if (tap == null || (pointer.isPen && !tap.down.isPen)) {
        _replayTap = (page: page, down: pointer);
      } else if (!pointer.isPen && !tap.down.isPen) {
        // Two fingers pan and zoom; they don't tap.
        _replayTap = null;
      }
      return;
    }
    if (_pickingColor) {
      if (pointer.isPen) _notePenUsed();
      _pickColorAt(page, pointer);
      return;
    }
    final gesture = _gesture;
    if (pointer.isPen) {
      _notePenUsed();
      if (gesture != null) {
        if (gesture.isPen) return;
        _cancelGesture();
      }
      _startGesture(page, pointer);
      return;
    }
    if (gesture != null) {
      if (!gesture.isPen) _cancelGesture();
      return;
    }
    if (pointer.kind == PointerDeviceKind.touch && !_drawWithFinger) return;
    _startGesture(page, pointer);
  }

  void pointerMove(InkPointer pointer) {
    if (_replayTap case final tap? when tap.down.pointer == pointer.pointer) {
      final moved =
          Offset(pointer.x, pointer.y) - Offset(tap.down.x, tap.down.y);
      // Too far for a tap: a finger panning, or a pen sliding.
      if (moved.distance > tap.down.hitRadius) _replayTap = null;
      return;
    }
    final gesture = _gesture;
    if (gesture == null || gesture.pointer != pointer.pointer) return;
    switch (gesture) {
      case _StrokeDraft():
        if (_addPoint(gesture, pointer)) _showDraft(gesture);
      case _ShapeDraft():
        gesture.to = Offset(pointer.x, pointer.y);
        _showShape(gesture);
      case _Erase():
        _eraseTo(gesture, pointer);
      case _LassoDraft():
        final at = Offset(pointer.x, pointer.y);
        if ((at - gesture.points.last).distance < _minStep) return;
        gesture.points.add(at);
        gesture.page.lasso.value = List.unmodifiable(gesture.points);
      case _SelectionDrag():
        gesture.page.transformSelection(_dragTransform(gesture, pointer));
    }
  }

  void pointerUp(InkPointer pointer) {
    if (_replayTap case final tap? when tap.down.pointer == pointer.pointer) {
      _replayTap = null;
      if (isListening) _replayInkAt(tap.page, tap.down);
      return;
    }
    final gesture = _gesture;
    if (gesture == null || gesture.pointer != pointer.pointer) return;
    _gesture = null;
    switch (gesture) {
      case _StrokeDraft():
        // Lift-off often reports zero pressure, so keep the last pressure.
        _addPoint(gesture, pointer, keepPressure: true);
        gesture.page.active.value = const [];
        final change = StrokeChange(added: [_strokeFrom(gesture)]);
        _show(change);
        _commit(change);
      case _ShapeDraft():
        gesture.to = Offset(pointer.x, pointer.y);
        gesture.page.active.value = const [];
        // A tap isn't a shape.
        if ((gesture.to - gesture.from).distance < _minShapeSize) return;
        final change = StrokeChange(added: [_shapeFrom(gesture)]);
        _show(change);
        _commit(change);
      case _Erase():
        _eraseTo(gesture, pointer);
        gesture.page.eraser.value = null;
        final change = gesture.change;
        // The page already shows the erasing.
        if (!change.isEmpty) _commit(change);
      case _LassoDraft():
        gesture.page.lasso.value = const [];
        final ids = strokesInLasso([
          for (final rendered in gesture.page.strokes.value) rendered.stroke,
        ], gesture.points);
        if (ids.isEmpty) return;
        gesture.page.select(ids);
        _selectionPage = gesture.page;
        notifyListeners();
      case _SelectionDrag():
        final transform = _dragTransform(gesture, pointer);
        final selected = gesture.page.selection.value;
        if (transform.isIdentity || selected == null) {
          gesture.page.transformSelection(null);
          return;
        }
        final before = [
          for (final rendered in selected.strokes) rendered.stroke,
        ];
        final after = [
          for (final stroke in before) transform.applyToStroke(stroke),
        ];
        gesture.page.replaceSelection(after);
        _commit(StrokeChange(added: after, removed: before));
    }
  }

  void pointerCancel(int pointer) {
    if (_replayTap?.down.pointer == pointer) _replayTap = null;
    if (_gesture?.pointer == pointer) _cancelGesture();
  }

  /// Makes [change], already shown on the page, undoable and saves it.
  void _commit(StrokeChange change) {
    final before = (canUndo, canRedo);
    _history.record(change);
    _save(change);
    // Rebuild only when the undo and redo buttons change.
    if ((canUndo, canRedo) != before) notifyListeners();
  }

  void _show(StrokeChange change) {
    for (final page in _pages) {
      page.apply(change);
    }
    if (isListening) _fadeUnplayedInk();
  }

  void _save(StrokeChange change) =>
      _enqueue(() => _pageRepository.applyStrokeChange(change));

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
    _enqueue(_settings.setPenDetected);
    if (_drawWithFinger) {
      setDrawWithFinger(false);
      _penFirstUsed.add(null);
    }
  }

  void _startGesture(PageInk page, InkPointer pointer) {
    // The pen's eraser end or side button erases whatever tool is picked.
    if (tool == EditorTool.eraser || pointer.wantsEraser) {
      _deselect();
      _startErase(page, pointer);
    } else if (tool == EditorTool.lasso) {
      _startLasso(page, pointer);
    } else if (tool == EditorTool.shapes) {
      _startShape(page, pointer);
    } else {
      _startDraft(page, pointer);
    }
  }

  void _cancelGesture() {
    final gesture = _gesture;
    _gesture = null;
    switch (gesture) {
      case null:
        return;
      case _StrokeDraft() || _ShapeDraft():
        gesture.page.active.value = const [];
      case _Erase():
        gesture.page.eraser.value = null;
        gesture.page.apply(gesture.change.inverse);
      case _LassoDraft():
        gesture.page.lasso.value = const [];
      case _SelectionDrag():
        gesture.page.transformSelection(null);
    }
  }

  void _startDraft(PageInk page, InkPointer pointer) {
    final strokeTool = tool.strokeTool;
    if (strokeTool == null) return;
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
    );
    _gesture = draft;
    _addPoint(draft, pointer);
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

  Stroke _strokeFrom(_StrokeDraft draft) => Stroke(
    id: draft.id,
    pageId: draft.page.pageId,
    tool: draft.tool,
    color: draft.color,
    width: draft.width,
    points: List.unmodifiable(draft.points),
    startedAt: draft.startedAt,
  );

  /// Starts dragging the selection if the pointer is on it or its resize
  /// handle, and otherwise a new lasso.
  void _startLasso(PageInk page, InkPointer pointer) {
    final at = Offset(pointer.x, pointer.y);
    final selected = page.selection.value;
    if (selected != null) {
      final frame = selected.frame;
      final onHandle = (at - frame.bottomRight).distance <= pointer.hitRadius;
      if (onHandle || frame.contains(at)) {
        _gesture = _SelectionDrag(
          page: page,
          pointer: pointer.pointer,
          isPen: pointer.isPen,
          start: at,
          resize: onHandle,
          bounds: selected.bounds,
        );
        return;
      }
    }
    _deselect();
    final lasso = _LassoDraft(
      page: page,
      pointer: pointer.pointer,
      isPen: pointer.isPen,
    )..points.add(at);
    _gesture = lasso;
    page.lasso.value = List.unmodifiable(lasso.points);
  }

  SelectionTransform _dragTransform(_SelectionDrag drag, InkPointer pointer) {
    final delta = Offset(pointer.x, pointer.y) - drag.start;
    return drag.resize
        ? SelectionTransform.resize(drag.bounds, delta)
        : SelectionTransform.move(drag.bounds, delta);
  }

  /// Puts selected ink back among the page's strokes.
  void _deselect() {
    final page = _selectionPage;
    if (page == null) return;
    _selectionPage = null;
    page.deselect();
    notifyListeners();
  }

  void _startShape(PageInk page, InkPointer pointer) {
    final at = Offset(pointer.x, pointer.y);
    final draft = _ShapeDraft(
      page: page,
      pointer: pointer.pointer,
      isPen: pointer.isPen,
      kind: _tools.shape,
      color: toolColor!,
      width: toolSize,
      id: _uuid.v7(),
      startedAt: _clock(),
      from: at,
    );
    _gesture = draft;
    _showShape(draft);
  }

  /// Shapes smaller than this, in page points, are taps.
  static const _minShapeSize = 1.0;

  void _showShape(_ShapeDraft draft) {
    draft.page.active.value = [RenderedStroke(_shapeFrom(draft))];
  }

  Stroke _shapeFrom(_ShapeDraft draft) => Stroke(
    id: draft.id,
    pageId: draft.page.pageId,
    tool: StrokeTool.line,
    color: draft.color,
    width: draft.width,
    points: List.unmodifiable(
      shapePoints(draft.kind, draft.from, draft.to, width: draft.width),
    ),
    startedAt: draft.startedAt,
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
    erase.page.apply(StrokeChange(added: added, removed: removed));
    erase.track(removed: removed, added: added);
  }

  Future<void> _loadPages() async {
    final pages = <PageInk>[];
    final pdfs = <String, OpenPdf?>{};
    try {
      _drawWithFinger = await _settings.drawWithFinger();
      _penDetected = await _settings.penDetected();
      _tools = await _settings.toolPreferences();
      _colors = await _settings.colorPreferences();
      for (final page in await _pageRepository.getPages(notebookId)) {
        pages.add(
          PageInk(
            page.id,
            await _pageRepository.getStrokes(page.id),
            paper: page.paper,
            width: page.width,
            height: page.height,
            pdf: page.pdf,
            pdfPage: await _pdfPage(page.pdf, pdfs),
          ),
        );
      }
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
    _pagesLoaded = true;
    notifyListeners();
  }

  /// Starts recording audio into the notebook, if the user lets the app
  /// use the microphone. Returns whether they do. Recording goes on in
  /// the background, until it's stopped or the notebook closes.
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
        notifyListeners();
      }
      return true;
    } finally {
      _startingRecording = false;
    }
  }

  /// Stops recording, and returns the saved recording, or null if nothing
  /// was recorded.
  Future<Recording?> stopRecording() async {
    final recording = _recording;
    if (recording == null) return null;
    _recording = null;
    notifyListeners();
    return recording.stop();
  }

  /// Opens [recording] in the player and plays it: from [from] if given,
  /// or else from where it was left if it played before. Not while
  /// recording.
  Future<void> listen(Recording recording, {Duration? from}) async {
    if (_disposed || _recording != null || _startingRecording) return;
    final change = ++_playerChanges;
    // What's playing stops at once, but stays in the player until the
    // next recording is ready, so the tools don't flash in between.
    if (_playback case final previous?) {
      unawaited(previous.pause().catchError(_report));
    }
    final playback = await _recordingRepository.open(recording.id);
    if (_disposed || change != _playerChanges) {
      await playback.close();
      return;
    }
    unawaited(_releasePlayback());
    // Writing stops while listening.
    _cancelGesture();
    _deselect();
    _pickingColor = false;
    _playback = playback;
    _listeningTo = recording;
    final start = switch (from ?? _resumeAt[recording.id]) {
      final start? => _clampToPlayback(start, playback),
      null => null,
    };
    _playbackPosition.value = start ?? Duration.zero;
    _fadeUnplayedInk();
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
    if (start != null) await playback.seek(start);
    await playback.play();
  }

  /// Plays from a little before the ink under [pointer] was written, if
  /// it was written during one of the notebook's recordings.
  void _replayInkAt(PageInk page, InkPointer pointer) {
    final writtenAt = _inkAt(page, pointer)?.stroke.startedAt;
    if (writtenAt == null) return;
    final recording = _recordings.reversed.where((recording) {
      final duration = recording.duration;
      return duration != null &&
          !writtenAt.isBefore(recording.startedAt) &&
          writtenAt.isBefore(recording.startedAt.add(duration));
    }).firstOrNull;
    if (recording == null) return;
    final from = writtenAt.difference(recording.startedAt) - replayLeadIn;
    if (recording.id != _listeningTo?.id) {
      unawaited(listen(recording, from: from).catchError(_report));
      return;
    }
    seekPlayback(from);
    if (!_isPlaying) togglePlaying();
  }

  /// Fades the ink the recording in the player hasn't reached yet, on
  /// every page. With the player closed, nothing is faded.
  void _fadeUnplayedInk() {
    final recording = _listeningTo;
    final playback = _playback;
    if (recording == null || playback == null) {
      for (final page in _pages) {
        page.fade.value = null;
      }
      return;
    }
    final playedTo = recording.startedAt.add(_playbackPosition.value);
    final end = recording.startedAt.add(playback.duration);
    for (final page in _pages) {
      page.fadeUnplayed(playedTo, end);
    }
  }

  static Duration _clampToPlayback(Duration position, AudioPlayback playback) =>
      position < Duration.zero
      ? Duration.zero
      : position > playback.duration
      ? playback.duration
      : position;

  /// Plays the recording in the player if it's paused, or pauses it.
  void togglePlaying() {
    final playback = _playback;
    if (playback == null) return;
    // Shown at once; the player confirms it.
    _isPlaying = !_isPlaying;
    notifyListeners();
    unawaited(
      (_isPlaying ? playback.play() : playback.pause()).catchError(_report),
    );
  }

  /// Moves the recording in the player to [position].
  void seekPlayback(Duration position) {
    final playback = _playback;
    if (playback == null) return;
    final clamped = _clampToPlayback(position, playback);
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
    _fadeUnplayedInk();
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
    _replayTap = null;
    _stopFollowingPlayback();
    return playback.close().catchError(_report);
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
  Future<String> exportPdf() async {
    _isExporting = true;
    notifyListeners();
    try {
      final pages = <PageExport>[];
      for (final page in [..._pages]) {
        pages.add(_exportOf(page));
        // Lets the screen redraw between the pages of a long notebook.
        await Future<void>.delayed(Duration.zero);
      }
      return await _pdfRepository.exportPdf(
        pages,
        title: _notebook?.title ?? Notebook.defaultTitle,
      );
    } finally {
      _isExporting = false;
      if (!_disposed) notifyListeners();
    }
  }

  PageExport _exportOf(PageInk page) => PageExport(
    width: page.width,
    height: page.height,
    pdf: page.pdf,
    shapes: [
      ...paperShapes(page.paper, Size(page.width, page.height)),
      for (final rendered in page.strokes.value) ?strokeShape(rendered.stroke),
    ],
  );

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
      } catch (error, stackTrace) {
        // The pages still open, without their PDF.
        _report(error, stackTrace);
        open[ref.fileId] = null;
      }
    }
    return open[ref.fileId]?.pages.elementAtOrNull(ref.index);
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

  @override
  void dispose() {
    _disposed = true;
    _notebookSubscription.cancel();
    _penFirstUsed.close();
    // Closing the notebook ends its recording.
    if (_recording case final recording?) _stopWithoutWaiting(recording);
    _recordingsSubscription.cancel();
    unawaited(_releasePlayback());
    _playbackPosition.dispose();
    for (final page in _pages) {
      page.dispose();
    }
    _closePdfs();
    super.dispose();
  }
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
  });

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
}

/// A shape being dragged out from where the pointer went down.
class _ShapeDraft extends _Gesture {
  _ShapeDraft({
    required super.page,
    required super.pointer,
    required super.isPen,
    required this.kind,
    required this.color,
    required this.width,
    required this.id,
    required this.startedAt,
    required this.from,
  }) : to = from;

  final ShapeKind kind;
  final int color;
  final double width;
  final String id;
  final DateTime startedAt;
  final Offset from;
  Offset to;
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

/// Selected ink being moved, or resized by its handle.
class _SelectionDrag extends _Gesture {
  _SelectionDrag({
    required super.page,
    required super.pointer,
    required super.isPen,
    required this.start,
    required this.resize,
    required this.bounds,
  });

  final Offset start;
  final bool resize;

  /// The selection's bounds when the drag started.
  final Rect bounds;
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
  StrokeChange get change => StrokeChange(
    added: _added.values.toList(),
    removed: _removed.values.toList(),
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
