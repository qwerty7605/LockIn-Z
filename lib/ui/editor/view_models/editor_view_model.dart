import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:uuid/uuid.dart';

import '../../../data/repositories/notebook_repository.dart';
import '../../../data/repositories/page_repository.dart';
import '../../../data/repositories/settings_repository.dart';
import '../../../domain/models/notebook.dart';
import '../../../domain/models/stroke.dart';
import '../../../domain/models/stroke_change.dart';
import '../ink/ink_pointer.dart';
import '../ink/rendered_stroke.dart';
import 'page_ink.dart';
import 'undo_history.dart';

/// State and actions for the editor: the open notebook, its pages and ink,
/// and turning pointer input into saved strokes.
///
/// Palm rejection: pens and mice always draw. Fingers draw only while
/// [drawWithFinger] is on, never during a pen stroke, and a second finger
/// cancels a finger stroke, because two fingers mean a gesture. A pen landing
/// during a finger stroke cancels that stroke too: the "finger" was most
/// likely the side of the hand. The first time a pen is used, finger drawing
/// turns off by itself.
class EditorViewModel extends ChangeNotifier {
  EditorViewModel({
    required NotebookRepository notebookRepository,
    required this._pageRepository,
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
  }

  final String notebookId;
  final PageRepository _pageRepository;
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
  List<PageInk> _pages = const [];
  bool _drawWithFinger = true;
  bool _penDetected = false;
  Future<void> _saving = Future.value();
  _StrokeDraft? _draft;

  /// The pen's color and base width. Later steps add tools, sizes and colors.
  int penColor = 0xFF1B1B1F;
  double penWidth = 2;

  /// Null while loading, or when the notebook doesn't exist.
  Notebook? get notebook => _notebook;
  bool get isLoading => !_notebookLoaded || !_pagesLoaded;
  bool get hasError => _hasError;
  List<PageInk> get pages => _pages;
  bool get drawWithFinger => _drawWithFinger;
  bool get canUndo => _history.canUndo;
  bool get canRedo => _history.canRedo;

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

  void undo() {
    _cancelDraft();
    final change = _history.undo();
    if (change == null) return;
    _apply(change);
    notifyListeners();
  }

  void redo() {
    _cancelDraft();
    final change = _history.redo();
    if (change == null) return;
    _apply(change);
    notifyListeners();
  }

  /// A pointer touched [page].
  void pointerDown(PageInk page, InkPointer pointer) {
    final draft = _draft;
    if (pointer.isPen) {
      _notePenUsed();
      if (draft != null) {
        if (draft.isPen) return;
        _cancelDraft();
      }
      _startDraft(page, pointer);
      return;
    }
    if (draft != null) {
      if (!draft.isPen) _cancelDraft();
      return;
    }
    if (pointer.kind == PointerDeviceKind.touch && !_drawWithFinger) return;
    _startDraft(page, pointer);
  }

  void pointerMove(InkPointer pointer) {
    final draft = _draft;
    if (draft == null || draft.pointer != pointer.pointer) return;
    if (_addPoint(draft, pointer)) _showDraft(draft);
  }

  void pointerUp(InkPointer pointer) {
    final draft = _draft;
    if (draft == null || draft.pointer != pointer.pointer) return;
    // Lift-off often reports zero pressure, so keep the last pressure.
    _addPoint(draft, pointer, keepPressure: true);
    _draft = null;
    draft.page.active.value = const [];
    _record(StrokeChange(added: [_strokeFrom(draft)]));
  }

  void pointerCancel(int pointer) {
    if (_draft?.pointer == pointer) _cancelDraft();
  }

  /// Applies a new user action and makes it undoable.
  void _record(StrokeChange change) {
    final before = (canUndo, canRedo);
    _history.record(change);
    _apply(change);
    // Rebuild only when the undo and redo buttons change.
    if ((canUndo, canRedo) != before) notifyListeners();
  }

  void _apply(StrokeChange change) {
    for (final page in _pages) {
      page.apply(change);
    }
    _enqueue(() => _pageRepository.applyStrokeChange(change));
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
    _enqueue(_settings.setPenDetected);
    if (_drawWithFinger) {
      setDrawWithFinger(false);
      _penFirstUsed.add(null);
    }
  }

  void _startDraft(PageInk page, InkPointer pointer) {
    final draft = _draft = _StrokeDraft(
      id: _uuid.v7(),
      page: page,
      pointer: pointer.pointer,
      isPen: pointer.isPen,
      startedAt: _clock(),
      startTime: pointer.timeStamp,
    );
    _addPoint(draft, pointer);
    _showDraft(draft);
  }

  void _cancelDraft() {
    _draft?.page.active.value = const [];
    _draft = null;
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
    tool: StrokeTool.pen,
    color: penColor,
    width: penWidth,
    points: List.unmodifiable(draft.points),
    startedAt: draft.startedAt,
  );

  Future<void> _loadPages() async {
    final pages = <PageInk>[];
    try {
      _drawWithFinger = await _settings.drawWithFinger();
      _penDetected = await _settings.penDetected();
      for (final page in await _pageRepository.getPages(notebookId)) {
        pages.add(PageInk(page.id, await _pageRepository.getStrokes(page.id)));
      }
    } catch (error, stackTrace) {
      _report(error, stackTrace);
      _hasError = true;
    }
    if (_disposed) {
      for (final page in pages) {
        page.dispose();
      }
      return;
    }
    _pages = pages;
    _pagesLoaded = true;
    notifyListeners();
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
    for (final page in _pages) {
      page.dispose();
    }
    super.dispose();
  }
}

/// The stroke being drawn.
class _StrokeDraft {
  _StrokeDraft({
    required this.id,
    required this.page,
    required this.pointer,
    required this.isPen,
    required this.startedAt,
    required this.startTime,
  });

  final String id;
  final PageInk page;
  final int pointer;
  final bool isPen;
  final DateTime startedAt;

  /// The first event's timestamp; point times count from here.
  final Duration startTime;
  final points = <StrokePoint>[];
}
