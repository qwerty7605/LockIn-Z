import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../data/repositories/settings_repository.dart';
import '../../../domain/models/notebook_page.dart';
import '../../../domain/models/zoom_box.dart';
import '../widgets/paper_ruling.dart';
import 'page_ink.dart';

/// The zoom box, which shows a small part of a page bigger to write in: which
/// part it is, and where it goes as the user writes.
class ZoomBoxViewModel extends ChangeNotifier {
  ZoomBoxViewModel({
    required this._settingsRepository,
    required this._pages,
    required this._settings,
  });

  final SettingsRepository _settingsRepository;

  /// The notebook's pages now.
  final List<PageInk> Function() _pages;

  ZoomBoxSettings _settings;
  Size _box = Size.zero;
  String? _pageId;
  ZoomFrame? _frame;

  /// The part of its page that was in view when it opened, to open there.
  Rect? _inView;

  /// Where it's gliding from and to.
  Offset _from = Offset.zero;
  ZoomFrame? _goal;
  int _glides = 0;
  final _moves = StreamController<void>.broadcast(sync: true);

  /// How far right the user has written since the box last moved.
  double _reached = 0;

  /// Whether the user put the box where it is, and hasn't written there
  /// yet: a line starts there.
  bool _isPlaced = true;
  Timer? _movingOn;
  bool _isInView = true;
  bool _isDisposed = false;

  ZoomBoxSettings get settings => _settings;

  /// How high the box is when it shares [room] with the pages. Both get
  /// enough to be of use, the box first; less than [least] is too little
  /// for it.
  double heightIn(double room) {
    // A phone held sideways has little room, and a line needs its height.
    final share = _settings.height ?? (room < 320 ? 0.55 : 0.38);
    return (room * share).clamp(least, math.max(least, room - _leastPages));
  }

  /// The lowest the box gets, and the least that's left of the pages.
  static const least = 112.0;
  static const _leastPages = 88.0;

  /// The page the box is on. The first if its own is gone.
  PageInk? get page {
    final pages = _pages();
    return pages.where((page) => page.pageId == _pageId).firstOrNull ??
        pages.firstOrNull;
  }

  int get pageIndex => switch (page) {
    null => 0,
    final page => _pages().indexOf(page),
  };

  /// The part of [page] it shows; null until the box is laid out.
  ZoomFrame? get frame => page?.pageId == _pageId ? _frame : null;

  /// How many logical pixels a point of the page takes in the box.
  double get scale => switch (_frame) {
    final frame? when frame.size.width > 0 => _box.width / frame.size.width,
    _ => 1,
  };

  /// How often it set off for somewhere: each time takes calls of [glide]
  /// while [isGliding].
  int get glides => _glides;
  bool get isGliding => _goal != null;

  /// Tells when the box moved, so the pages scroll along.
  Stream<void> get moves => _moves.stream;

  /// Whether the user holds its frame on the page, to drag it. The pages
  /// don't scroll along then: the frame would move on with them, away from
  /// the finger.
  bool isHeld = false;

  /// The user let go of the frame, so the pages can show all of it again.
  void letGo() {
    isHeld = false;
    _tellMoved();
  }

  /// Whether the part it shows is in view on the pages.
  bool get isInView => _isInView;

  void setInView(bool value) {
    if (value == _isInView || _isDisposed) return;
    _isInView = value;
    notifyListeners();
  }

  /// Puts the box on [page]: under what's written there, if that's within
  /// [inView], in points, or at the top of what is.
  void openOn(PageInk page, {Rect? inView}) {
    _stopMoving();
    _pageId = page.pageId;
    _inView = inView;
    _frame = null;
    _isPlaced = true;
    _fit();
    _tellMoved();
  }

  /// Says how big the box is. Called while it's being built, so it tells
  /// about it after.
  void layOut(Size box) {
    if (box.isEmpty) return;
    _box = box;
    final before = (_pageId, _frame?.rect);
    _fit();
    if ((_pageId, _frame?.rect) == before) return;
    WidgetsBinding.instance.addPostFrameCallback((_) => _tellMoved());
  }

  /// Fits what it shows to the box, the zoom and the page.
  void _fit({Offset? anchor}) {
    final page = this.page;
    if (page == null || _box.isEmpty) return;
    if (page.pageId != _pageId) {
      // Its page was deleted.
      _stopMoving();
      _pageId = page.pageId;
      _inView = null;
      _frame = null;
      _isPlaced = true;
    }
    final size = _sizeOn(page);
    ZoomFrame resized(ZoomFrame frame) => frame.size == size
        ? frame
        : anchor == null
        ? frame.resize(size)
        : frame.resize(size, anchor: anchor);
    final frame = _frame;
    _frame = frame == null || frame.page != _sizeOf(page)
        ? _startOn(page, size)
        : resized(frame);
    if (_goal case final goal?) _goal = resized(goal);
  }

  static Size _sizeOf(PageInk page) => Size(page.width, page.height);

  Size _sizeOn(PageInk page) =>
      ZoomFrame.sizeIn(_box, _sizeOf(page), _settings.zoom);

  /// Where to begin on [page]: on the line under what's written there, or at
  /// the top of what's in view when that's elsewhere.
  ZoomFrame _startOn(PageInk page, Size size) {
    final frame = ZoomFrame(page: _sizeOf(page), size: size);
    final inView = _inView ?? Offset.zero & frame.page;
    final start = writingStartOn(page.paper, frame.page);
    final written = _writtenOn(page);
    final line = _lineOn(page);
    final first = _firstLineOn(start, size);
    final double under;
    final double topInView;
    if (start.line case final ruled?) {
      // The line after the one the last writing is nearest to.
      final lines = written == null
          ? 0
          : math.max(0, ((written - ruled) / line).round() + 1);
      under = first + lines * line;
      topInView =
          first + math.max(0, ((inView.top - first) / line).ceil()) * line;
    } else {
      under = written == null ? first : written + line * 0.2;
      topInView = math.max(first, inView.top);
    }
    final fits =
        under >= inView.top - line &&
        under + size.height <= inView.bottom + line;
    // A line starts just right of the margin.
    final x = math.max(0.0, start.left - size.width * 0.06);
    return frame.moveTo(Offset(x, fits ? under : topInView), lineStart: x);
  }

  /// Where a frame of [size] is from the top for a page's first line: with
  /// the line where it's written on, or as far from the top as from the
  /// side.
  static double _firstLineOn(({double left, double? line}) start, Size size) =>
      switch (start.line) {
        null => start.left,
        final line => line - size.height * ZoomFrame.line,
      };

  /// How far down [page] is written on, in points; null if it's empty.
  static double? _writtenOn(PageInk page) {
    final ends = [
      for (final stroke in page.strokes.value) stroke.bounds.bottom,
      for (final text in page.texts.value) text.y + text.height,
      for (final image in page.images.value) image.y + image.height,
    ];
    return ends.isEmpty ? null : ends.reduce(math.max);
  }

  double _lineOn(PageInk page) =>
      writingLineOn(page.paper, usual: _settings.lineMm * pointsPerMm);

  /// A step along the line; at its end, on to the next one.
  void right() => _step((frame, line) => frame.right(line));

  /// A step back along the line, or to the end of the one above.
  void left() => _step((frame, line) => frame.left(line), isBack: true);

  /// To the start of the next line, on the next page after the last one.
  void nextLine() => _step((frame, line) => frame.nextLine(line));

  /// Whether [right], [left] and [nextLine] still go somewhere.
  bool get canGoRight => canStartLine || !(_going?.isAtRight ?? true);
  bool get canGoLeft => switch (_going) {
    null => false,
    final frame => !frame.isAtLeft || !frame.isAtTop,
  };
  bool get canStartLine => switch (_going) {
    null => false,
    final frame => !frame.isAtBottom || _nextPage != null,
  };

  /// Where it's going, or else where it is.
  ZoomFrame? get _going => _goal ?? frame;

  PageInk? get _nextPage {
    final pages = _pages();
    final next = pageIndex + 1;
    return next < pages.length ? pages[next] : null;
  }

  void _step(
    ZoomFrame Function(ZoomFrame frame, double line) move, {
    bool isBack = false,
  }) {
    final (page, frame) = (this.page, _going);
    if (page == null || frame == null) return;
    final next = move(frame, _lineOn(page));
    _stopMoving();
    // At the page's bottom there's no next line but on the next page.
    if (!isBack && next.at.dy == frame.at.dy && next.at.dx <= frame.at.dx) {
      if (_nextPage case final below? when frame.isAtBottom) {
        _pageId = below.pageId;
        _frame = _topOf(below, frame);
      } else {
        _frame = frame;
      }
      _tellMoved();
      return;
    }
    _from = _frame!.at;
    _goal = next;
    _glides++;
    notifyListeners();
  }

  /// The first line of [page], coming from [frame] on the one before.
  ZoomFrame _topOf(PageInk page, ZoomFrame frame) {
    final size = _sizeOn(page);
    final start = writingStartOn(page.paper, _sizeOf(page));
    final x = frame.lineStart * page.width / frame.page.width;
    return ZoomFrame(
      page: _sizeOf(page),
      size: size,
    ).moveTo(Offset(x, _firstLineOn(start, size)), lineStart: x);
  }

  /// Goes to [t] of the way to where it's going, from 0 to 1.
  void glide(double t) {
    final goal = _goal;
    if (goal == null) return;
    _frame = t >= 1 ? goal : goal.moveTo(Offset.lerp(_from, goal.at, t)!);
    if (t >= 1) _goal = null;
    _tellMoved();
  }

  /// Puts it at [at] on [page], as the user drags it there.
  void place(PageInk page, Offset at) {
    _stopMoving();
    if (page.pageId != _pageId) {
      _pageId = page.pageId;
      _inView = null;
      _frame = null;
      _fit();
    }
    _frame = _frame?.moveTo(at);
    _isPlaced = true;
    _tellMoved();
  }

  /// Moves what it shows along with fingers that went from [from] to [to]
  /// in the box, in its pixels, and spread it to [zoom].
  void drag(Offset from, Offset to, {double? zoom}) {
    final (page, frame) = (this.page, this.frame);
    if (page == null || frame == null) return;
    // What was under the fingers stays there.
    final spot = frame.at + from / scale;
    if (zoom != null && zoom != _settings.zoom) {
      _settings = _settings.copyWith(zoom: zoom);
      _fit();
    }
    place(page, spot - to / scale);
  }

  /// The user touched the box to write: it stays where it is, so the page
  /// doesn't move away under the pen, and shows on the pages.
  void penDown() {
    _movingOn?.cancel();
    _goal = null;
    if (!_settings.isKnown) _save(_settings.copyWith(isKnown: true));
    _tellMoved();
  }

  /// The user wrote at [x], in points across the page.
  void wroteAt(double x) => _reached = math.max(_reached, x);

  /// The user lifted the pen, having written if [wrote]. Near the end, it
  /// moves on in a moment, unless they go on.
  void penUp({required bool wrote}) {
    final frame = this.frame;
    if (frame == null) return;
    if (wrote && _isPlaced) {
      _isPlaced = false;
      _frame = frame.moveTo(frame.at, lineStart: frame.at.dx);
    }
    _movingOn?.cancel();
    if (!_settings.movesOn || !frame.movesOnAt(_reached)) return;
    _movingOn = Timer(_settings.pause, right);
  }

  /// Makes what it shows bigger or smaller, by one step.
  void zoomIn() => _setZoom(math.max(_settings.zoom, _leastZoom) * _zoomStep);
  void zoomOut() => _setZoom(math.max(_settings.zoom / _zoomStep, _leastZoom));

  static const _zoomStep = 1.2;

  bool get canZoomIn => _settings.zoom < ZoomBoxSettings.maxZoom;
  bool get canZoomOut => _settings.zoom > _leastZoom;

  /// The zoom at which the page is as wide as the box.
  double get _leastZoom =>
      math.max(ZoomBoxSettings.minZoom, _box.width / NotebookPage.a4Width);

  void _setZoom(double value) {
    if (_goal case final goal?) {
      _frame = goal;
      _goal = null;
    }
    _settings = _settings.copyWith(zoom: value);
    _fit();
    _save(_settings);
    _moves.add(null);
  }

  /// Makes the box [height] high, sharing [room] with the pages.
  void setHeight(double height, {required double room}) {
    if (room <= 0) return;
    _settings = _settings.copyWith(height: height / room);
    notifyListeners();
  }

  void setMovesOn(bool value) => _save(_settings.copyWith(movesOn: value));

  /// Called with each step of a slider; [save] keeps the last.
  void setPause(Duration value) {
    _settings = _settings.copyWith(pause: value);
    notifyListeners();
  }

  void setLineMm(double value) {
    _settings = _settings.copyWith(lineMm: value);
    notifyListeners();
  }

  /// Keeps the settings as they are now, after a drag.
  void save() => _save(_settings);

  void _save(ZoomBoxSettings value) {
    _settings = value;
    if (!value.movesOn) _movingOn?.cancel();
    unawaited(_settingsRepository.setZoomBox(value));
    notifyListeners();
  }

  void _stopMoving() {
    _movingOn?.cancel();
    _goal = null;
    _reached = 0;
  }

  void _tellMoved() {
    if (_isDisposed) return;
    notifyListeners();
    _moves.add(null);
  }

  @override
  void dispose() {
    _isDisposed = true;
    _movingOn?.cancel();
    unawaited(_moves.close());
    super.dispose();
  }
}
