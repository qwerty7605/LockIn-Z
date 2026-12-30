import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../domain/models/quick_touches.dart';
import '../../core/floating_window.dart';
import 'pen_watch.dart';
import 'quick_touch_detector.dart';

/// The notebook's pages in a column that scrolls and zooms. At normal zoom
/// every page is as wide as the view, so pages of other shapes are just
/// taller or shorter. Only pages in view are built.
///
/// Pens never move the view, so writing can't scroll the page. Two fingers
/// always pan and pinch to zoom, and so does a trackpad; one finger pans too
/// when [panWithOneFinger] is on, which is when fingers don't draw. Once a
/// pen touches the screen, also elsewhere, fingers stop panning until they
/// lift, so a palm resting on the screen while writing can't drag the page.
/// Fingers the pages hold, such as one dragging a selection, don't pan
/// either. A mouse wheel scrolls, and zooms with Ctrl held.
class PageScroller extends StatefulWidget {
  const PageScroller({
    super.key,
    required this.pageAspectRatios,
    required this.pageKey,
    required this.pageBuilder,
    required this.panWithOneFinger,
    this.pageColumns,
    this.margin = 16,
    this.onCurrentPageChanged,
    this.holdsFingers,
    this.quickTouches = const {},
    this.onQuickTouch,
    this.pens,
    this.overlayBuilder,
    this.coveredTop = 0,
    this.cornerRoom = 0,
    this.end,
  });

  /// Each page's width over its height.
  final List<double> pageAspectRatios;

  /// To show pages two side by side, like an open book: each page's place
  /// in its row, 0 on the left or 1 on the right. A page starts a new row
  /// unless it's further right than the one before. At normal zoom the
  /// rows are as tall as the view at most. Null for one page per row.
  final List<int>? pageColumns;

  /// Identifies the page at an index, so a page keeps its widgets when pages
  /// before it are added or removed.
  final Key Function(int index) pageKey;
  final IndexedWidgetBuilder pageBuilder;
  final bool panWithOneFinger;

  /// Space around the pages at normal zoom, in logical pixels.
  final double margin;

  /// Called with the index of the page being viewed whenever that changes:
  /// the page that fills most of the view, or the one [showPage] showed.
  final ValueChanged<int>? onCurrentPageChanged;

  /// Whether the pages hold the fingers on them now, such as one dragging a
  /// selection, so they mustn't pan the view.
  final ValueGetter<bool>? holdsFingers;

  /// The quick touches that do something, such as a two-finger tap. While
  /// three-finger swipes do, three fingers don't move the view.
  final Set<QuickTouch> quickTouches;
  final ValueChanged<QuickTouch>? onQuickTouch;

  /// Where pens are, when there are more places to write than the pages.
  final PenWatch? pens;

  /// Builds what lies over the pages and moves along with them, such as a
  /// frame around a part of one. Gets the size of the view, and where the
  /// page at an index is in it now, if there is one.
  final Widget Function(
    BuildContext context,
    Size view,
    Rect? Function(int index) pageRect,
  )?
  overlayBuilder;

  /// How much of the view's top something lies over, such as the find bar.
  /// The first page can be scrolled down below it.
  final double coveredTop;

  /// How much further the first page can be pulled down and the last one up,
  /// to get their corners out from under what floats in one of the view's.
  final double cornerRoom;

  /// What comes after the last page, such as a button to add one: in the
  /// middle of the view, [PageScrollerState.endHeight] high at any zoom.
  final Widget? end;

  @override
  State<PageScroller> createState() => PageScrollerState();
}

/// A point on one of the pages, as the scroller shows them now.
class PagePoint {
  const PagePoint({
    required this.index,
    required this.offset,
    required this.pageSize,
  });

  /// The page's index.
  final int index;

  /// Where the point is on the page, in logical pixels from its top-left
  /// corner.
  final Offset offset;

  /// The page's size on screen, in logical pixels.
  final Size pageSize;
}

class PageScrollerState extends State<PageScroller>
    with SingleTickerProviderStateMixin {
  static const minZoom = 0.5;
  static const maxZoom = 5.0;

  /// Space between pages at normal zoom, in logical pixels.
  static const gap = 8.0;

  /// How high what comes after the last page is, in logical pixels.
  static const endHeight = 64.0;

  /// The narrowest pages get, side by side, to fit a low view.
  static const _minSpreadWidth = 100.0;

  /// At zoom 1, pages are as wide as the view, less the margins.
  double _zoom = 1;

  /// The view's top-left corner, in pixels of the zoomed column of pages.
  Offset _offset = Offset.zero;
  Size _viewport = Size.zero;
  int _currentPage = 0;

  // The column at zoom 1, worked out by _layOut.
  List<double> _aspects = const [];
  double _covered = 0;
  List<int>? _columns;
  List<double> _tops = const [];
  List<double> _lefts = const [];
  double _spreadWidth = 0;
  double _columnHeight = 0;

  // The touch gesture in progress.
  double _zoomAtStart = 1;
  Offset _lastFocal = Offset.zero;
  bool _trackpad = false;
  bool _panned = false;
  bool _penTouched = false;
  late final PenWatch _pens = widget.pens ?? PenWatch();

  late final AnimationController _fling = AnimationController.unbounded(
    vsync: this,
  )..addListener(_onFlingTick);
  Offset _flingStart = Offset.zero;
  Offset _flingDirection = Offset.zero;

  /// How fast the fingers are going, measured here since the gesture
  /// reports no speed when one of two fingers lifts.
  VelocityTracker _tracker = VelocityTracker.withKind(PointerDeviceKind.touch);
  Duration? _lastMoveAt;

  /// How fast the fingers were going when one of two lifted, and when, so
  /// the page still glides once the other lifts too.
  Offset? _liftedVelocity;
  Duration _liftedAt = Duration.zero;
  final _fingersDown = <int>{};

  /// How fast the page was gliding when a finger caught it, so flicking
  /// again the same way goes faster still, as in most apps.
  Offset _caughtVelocity = Offset.zero;

  /// How quickly a glide slows down: the share of its speed left after a
  /// second. Higher glides further.
  static const flingFriction = 0.35;

  /// The fastest a glide goes, in pixels a second, after flicking again
  /// and again.
  static const maxFlingSpeed = 30000.0;

  /// How long one finger can stay after the other lifts and still let the
  /// page glide.
  static const liftGap = Duration(milliseconds: 300);

  double get zoom => _zoom;

  /// A page to show once [pageCount] pages are laid out, as when it was
  /// just added: [showPage] waits for it.
  ({int index, int? inPlaceOf, int pageCount})? _waiting;

  /// Scrolls the top of the page at [index] to the top of the view, and makes
  /// it the page being viewed. With [inPlaceOf], shows it where that page is
  /// instead, at the same zoom, so the view stays as it is and only the page
  /// changes, as when turning a paper planner's pages.
  ///
  /// With [pageCount], waits until that many pages are laid out, as they
  /// are a frame after pages are added; [inPlaceOf] is then the page's
  /// index before they were.
  void showPage(int index, {int? inPlaceOf, int? pageCount}) {
    _fling.stop();
    if (pageCount != null && pageCount != _tops.length) {
      _waiting = (index: index, inPlaceOf: inPlaceOf, pageCount: pageCount);
      return;
    }
    if (index < 0 || index >= _tops.length) return;
    setState(() => _offset = _showing(index, inPlaceOf, _tops, _lefts));
    _setCurrentPage(index);
  }

  /// Where the view goes to show the page at [index]: its top at the top of
  /// the view, or where the page at [inPlaceOf] is, as laid out at
  /// [tops] and [lefts].
  Offset _showing(
    int index,
    int? inPlaceOf,
    List<double> tops,
    List<double> lefts,
  ) {
    final from = inPlaceOf;
    return _clamp(
      from == null || from < 0 || from >= tops.length
          ? Offset(
              _offset.dx,
              (_pageTop(index) - widget.margin) * _zoom - _covered,
            )
          : _offset +
                Offset(
                      _lefts[index] - lefts[from],
                      _pageTop(index) - tops[from],
                    ) *
                    _zoom,
    );
  }

  /// Where the view goes to keep the page at [index] in place as pages get
  /// wider or narrower, or go side by side: its top-left corner was at
  /// [corner] in the view, and it was [width] wide at zoom 1.
  Offset _keeping(int index, Offset corner, double width) {
    final scale = _pageWidth / width;
    final margin = widget.margin * _zoom;
    return Offset(
      _lefts[index] * _zoom - corner.dx * scale,
      _pageTop(index) * _zoom - margin - (corner.dy - margin) * scale,
    );
  }

  /// The middle of the part of the page at [index] in view, beside what
  /// floats over it, or of the whole page when it's out of view. Null until
  /// the pages are laid out.
  PagePoint? middleOfPage(int index) {
    if (index < 0 || index >= _tops.length || _pageWidth == 0) return null;
    final page = _pageRect(index);
    final inView = page.intersect(Offset.zero & _viewport);
    final middle = inView.isEmpty ? page.center : _besideWindows(inView).center;
    return PagePoint(
      index: index,
      offset: middle - page.topLeft,
      pageSize: page.size,
    );
  }

  /// The biggest part of [area] in this view that no window floats over, or
  /// all of it if they leave too little.
  Rect _besideWindows(Rect area) {
    final box = context.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return area;
    final corner = box.localToGlobal(Offset.zero);
    var parts = [area];
    for (final window in FloatingWindow.onScreen) {
      final over = window.shift(-corner);
      parts = [
        for (final part in parts)
          if (!part.overlaps(over))
            part
          else
            for (final beside in [
              Rect.fromLTRB(part.left, part.top, part.right, over.top),
              Rect.fromLTRB(part.left, over.bottom, part.right, part.bottom),
              Rect.fromLTRB(part.left, part.top, over.left, part.bottom),
              Rect.fromLTRB(over.right, part.top, part.right, part.bottom),
            ])
              if (beside.width >= _leastBeside && beside.height >= _leastBeside)
                beside,
      ];
    }
    if (parts.isEmpty) return area;
    double room(Rect part) => part.width * part.height;
    return parts.reduce((a, b) => room(b) > room(a) ? b : a);
  }

  /// The least room beside a window that something is put in.
  static const _leastBeside = 48.0;

  /// The part of the page at [index] in view, as shares of its width and
  /// height. Null when it's out of view.
  Rect? partInView(int index) {
    if (index < 0 || index >= _tops.length || _pageWidth == 0) return null;
    final page = _pageRect(index);
    final inView = page.intersect(Offset.zero & _viewport);
    if (inView.width <= 0 || inView.height <= 0) return null;
    return Rect.fromLTRB(
      (inView.left - page.left) / page.width,
      (inView.top - page.top) / page.height,
      (inView.right - page.left) / page.width,
      (inView.bottom - page.top) / page.height,
    );
  }

  /// How much of what's around a part of a page [reveal] shows with it, in
  /// logical pixels.
  static const _around = 24.0;

  /// Scrolls as far as it takes to show [part] of the page at [index], in
  /// shares of its width and height, or its start if it's bigger than the
  /// view.
  void reveal(int index, Rect part) {
    if (index < 0 || index >= _tops.length || _viewport.isEmpty) return;
    final wanted = _partRect(index, part).inflate(_around);
    double by(double start, double end, double room) =>
        start < 0 || end - start > room ? start : math.max(0, end - room);
    final shift = Offset(
      by(wanted.left, wanted.right, _viewport.width),
      by(wanted.top, wanted.bottom, _viewport.height),
    );
    if (shift == Offset.zero || _clamp(_offset + shift) == _offset) return;
    _fling.stop();
    setState(() => _setView(_zoom, _offset + shift));
  }

  /// Shows [part] of the page at [index], in shares of its width and height,
  /// and makes it the page being viewed. The view stays where it is if that's
  /// well in it already; if not, [part] ends up a third of the way down, with
  /// what comes before and after it.
  void showPart(int index, Rect part) {
    if (index < 0 || index >= _tops.length || _viewport.isEmpty) return;
    _fling.stop();
    final wanted = _partRect(index, part);
    // From [from] to [to] in the view is where it may stay.
    double by(double start, double end, double from, double to, double middle) {
      if (start >= from && end <= to) return 0;
      return end - start > to - from
          ? start - from
          : (start + end) / 2 - middle;
    }

    final height = _viewport.height - _covered;
    final shift = Offset(
      by(
        wanted.left,
        wanted.right,
        _around,
        _viewport.width - _around,
        _viewport.width / 2,
      ),
      by(
        wanted.top,
        wanted.bottom,
        _covered + _around,
        // Bars such as the tools may lie over the lowest part.
        _viewport.height - math.max(_around, height / 5),
        _covered + height / 3,
      ),
    );
    setState(() => _setView(_zoom, _offset + shift));
    _setCurrentPage(index);
  }

  /// Where [part] of the page at [index], in shares of its width and height,
  /// is in the view.
  Rect _partRect(int index, Rect part) {
    final page = _pageRect(index);
    return Rect.fromLTRB(
      page.left + part.left * page.width,
      page.top + part.top * page.height,
      page.left + part.right * page.width,
      page.top + part.bottom * page.height,
    );
  }

  /// Scrolls down by [distance], in logical pixels, or up when it's less
  /// than 0.
  void scrollBy(double distance) {
    _fling.stop();
    setState(() => _setView(_zoom, _offset + Offset(0, distance)));
  }

  /// Where [globalPosition] is on a page, or null when it's off the pages.
  PagePoint? pointAt(Offset globalPosition) {
    final box = context.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize || _tops.isEmpty || _pageWidth == 0) {
      return null;
    }
    final local = box.globalToLocal(globalPosition);
    final y = (local.dy + _offset.dy) / _zoom;
    // The pages of the row there.
    for (
      var index = _pageAt(y);
      index < _tops.length && _tops[index] <= y;
      index++
    ) {
      final page = _pageRect(index);
      if (page.contains(local)) {
        return PagePoint(
          index: index,
          offset: local - page.topLeft,
          pageSize: page.size,
        );
      }
    }
    return null;
  }

  /// Where [globalPosition] is from the top-left corner of the page at
  /// [index], even off it. Null until the pages are laid out.
  PagePoint? pointOnPage(int index, Offset globalPosition) {
    final box = context.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize || index < 0 || index >= _tops.length) {
      return null;
    }
    final page = _pageRect(index);
    return PagePoint(
      index: index,
      offset: box.globalToLocal(globalPosition) - page.topLeft,
      pageSize: page.size,
    );
  }

  /// Where the page at [index] is in the view; null until it's laid out.
  Rect? pageRect(int index) =>
      index < 0 || index >= _tops.length || _pageWidth == 0
      ? null
      : _pageRect(index);

  /// Where the page at [index] is in the view.
  Rect _pageRect(int index) => Rect.fromLTWH(
    _lefts[index] * _zoom - _offset.dx,
    _pageTop(index) * _zoom - _offset.dy,
    _pageWidth * _zoom,
    _pageHeight(index) * _zoom,
  );

  /// Every page's width at zoom 1.
  double get _pageWidth => _columns == null
      ? math.max(0, _viewport.width - 2 * widget.margin)
      : _spreadWidth;
  double _pageHeight(int index) => _pageWidth / _aspects[index];
  double _pageTop(int index) => _tops[index];

  /// The first page of the last row that starts at or above [y], in the
  /// column at zoom 1.
  int _pageAt(double y) {
    var low = 0;
    var high = _tops.length - 1;
    while (low < high) {
      final middle = (low + high + 1) ~/ 2;
      if (_tops[middle] <= y) {
        low = middle;
      } else {
        high = middle - 1;
      }
    }
    while (low > 0 && _tops[low - 1] == _tops[low]) {
      low--;
    }
    return low;
  }

  /// Keeps the pages in view, and centers them when they're smaller than it.
  Offset _clamp(Offset offset) {
    final width = _viewport.width * _zoom;
    final height = _columnHeight * _zoom + (widget.end == null ? 0 : endHeight);
    final room = _viewport.height - _covered;
    return Offset(
      width <= _viewport.width
          ? (width - _viewport.width) / 2
          : offset.dx.clamp(0.0, width - _viewport.width),
      height <= room
          ? (height - room) / 2 - _covered
          : offset.dy.clamp(
              -math.max(_covered, widget.cornerRoom),
              height - _viewport.height + widget.cornerRoom,
            ),
    );
  }

  /// Call inside setState, never during build: it may notify the parent.
  void _setView(double zoom, Offset offset) {
    _zoom = zoom;
    _offset = _clamp(offset);
    _updateCurrentPage();
  }

  /// How much of the page at [index] is in view, in pixels of height.
  double _visibleHeight(int index) {
    if (index < 0 || index >= _tops.length) return 0;
    final top = _pageTop(index) * _zoom - _offset.dy;
    final bottom = top + _pageHeight(index) * _zoom;
    return math.max(0, math.min(bottom, _viewport.height) - math.max(top, 0));
  }

  /// Switches the page being viewed when another page fills more of the
  /// view, so pages that fit side by side in the view don't flicker.
  void _updateCurrentPage() {
    if (_tops.isEmpty || _viewport.isEmpty || _pageWidth == 0) return;
    var best = _currentPage;
    var bestHeight = _visibleHeight(best);
    for (
      var i = _pageAt(_offset.dy / _zoom);
      i < _tops.length && _pageTop(i) * _zoom - _offset.dy < _viewport.height;
      i++
    ) {
      final height = _visibleHeight(i);
      if (height > bestHeight) {
        best = i;
        bestHeight = height;
      }
    }
    _setCurrentPage(best.clamp(0, _tops.length - 1));
  }

  void _setCurrentPage(int index) {
    if (index == _currentPage) return;
    _currentPage = index;
    widget.onCurrentPageChanged?.call(index);
  }

  /// Fits the column to a new view size or new pages, during build.
  void _layOut(Size viewport) {
    final aspects = widget.pageAspectRatios;
    final columns = widget.pageColumns;
    if (viewport == _viewport &&
        widget.coveredTop == _covered &&
        listEquals(aspects, _aspects) &&
        listEquals(columns, _columns)) {
      return;
    }
    final oldWidth = _viewport.width;
    // Where the page being viewed is, to keep it there.
    final viewed = _currentPage;
    final before =
        aspects.length == _tops.length &&
            viewed < _tops.length &&
            _pageWidth > 0
        ? (corner: _pageRect(viewed).topLeft, width: _pageWidth)
        : null;
    final wasSpread = _columns != null;
    _viewport = viewport;
    _covered = widget.coveredTop;
    _aspects = List.of(aspects);
    _columns = columns == null || columns.length != aspects.length
        ? null
        : List.of(columns);
    final tops = <double>[];
    final lefts = <double>[];
    var top = widget.margin;
    final columnsOf = _columns;
    if (columnsOf == null) {
      for (var i = 0; i < _aspects.length; i++) {
        tops.add(top);
        lefts.add(widget.margin);
        top += _pageHeight(i) + gap;
      }
    } else {
      // Two pages to a row, as wide as fits, and no taller than the view so
      // a whole spread shows, unless the view is very low, such as over a
      // keyboard; the rows in the middle.
      final tallest = _aspects.isEmpty ? 1.0 : 1 / _aspects.reduce(math.min);
      _spreadWidth = math.max(
        0,
        math.min(
          (viewport.width - 2 * widget.margin - gap) / 2,
          math.max(
            _minSpreadWidth,
            (viewport.height - 2 * widget.margin) / tallest,
          ),
        ),
      );
      final start = (viewport.width - 2 * _spreadWidth - gap) / 2;
      var rowHeight = 0.0;
      for (var i = 0; i < _aspects.length; i++) {
        if (i > 0 && columnsOf[i] <= columnsOf[i - 1]) {
          top += rowHeight + gap;
          rowHeight = 0;
        }
        tops.add(top);
        lefts.add(start + columnsOf[i].clamp(0, 1) * (_spreadWidth + gap));
        rowHeight = math.max(rowHeight, _pageHeight(i));
      }
      top += rowHeight + gap;
    }
    final (oldTops, oldLefts) = (_tops, _lefts);
    _tops = tops;
    _lefts = lefts;
    _columnHeight = tops.isEmpty ? 0 : top - gap + widget.margin;
    if (before == null) {
      // The column scales with the view's width, so keep the same spot in it.
      if (oldWidth > 0) _offset = _offset * (viewport.width / oldWidth);
    } else {
      final kept = _keeping(
        viewed,
        // A spread shows whole once pages go side by side.
        !wasSpread && _columns != null && _zoom <= 1
            ? Offset(before.corner.dx, widget.margin * _zoom)
            : before.corner,
        before.width,
      );
      // A glide goes on from there.
      _flingStart += kept - _offset;
      _offset = kept;
    }
    _offset = _clamp(_offset);
    // A page just added that's waiting to be shown, in this same frame so
    // the view doesn't jump first. Any other change of pages drops it.
    final waiting = _waiting;
    _waiting = null;
    if (waiting != null && waiting.pageCount == tops.length) {
      final index = waiting.index;
      if (index >= 0 && index < tops.length) {
        _offset = _showing(index, waiting.inPlaceOf, oldTops, oldLefts);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _setCurrentPage(index);
        });
      }
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _updateCurrentPage();
    });
  }

  late final _quickTouches = QuickTouchDetector(
    pens: _pens,
    onTouch: (touch) {
      // A finger held on a selection is about to drag it.
      final held = widget.holdsFingers?.call() ?? false;
      if (touch == QuickTouch.fingerHold && held) return;
      widget.onQuickTouch?.call(touch);
    },
  );

  bool get _threeFingerSwipes => widget.quickTouches.any(
    (touch) =>
        touch == QuickTouch.threeFingerSwipeLeft ||
        touch == QuickTouch.threeFingerSwipeRight ||
        touch == QuickTouch.threeFingerSwipeUp,
  );

  void _onPointerDown(PointerDownEvent event) {
    _quickTouches
      ..touches = {
        if (widget.onQuickTouch != null)
          for (final touch in widget.quickTouches)
            // A finger that draws can't be held still to do something else.
            if (touch != QuickTouch.fingerHold || widget.panWithOneFinger)
              touch,
      }
      ..down(event);
    _fingersDown.add(event.pointer);
    if (PenWatch.isPen(event)) {
      _penTouched = true;
      _fling.stop();
    }
  }

  void _onPointerGone(PointerEvent event) {
    switch (event) {
      case PointerUpEvent():
        _quickTouches.up(event);
      case PointerCancelEvent():
        _quickTouches.cancel(event);
    }
    _fingersDown.remove(event.pointer);
    // The finger left after another lifted may never have moved, so the
    // gesture won't end for it: glide when it lifts.
    final lifted = _liftedVelocity;
    if (_fingersDown.isEmpty && lifted != null) {
      _liftedVelocity = null;
      if (event.timeStamp - _liftedAt < liftGap && !_fling.isAnimating) {
        _glide(lifted);
      }
    }
  }

  void _onScaleStart(ScaleStartDetails details) {
    final stillLifting = _liftedVelocity != null;
    if (!stillLifting) {
      // A finger landing on a gliding page stops it, and keeps how fast it
      // was going, so a quick flick after it adds to that speed.
      _caughtVelocity = _fling.isAnimating
          ? _flingDirection * _fling.velocity
          : Offset.zero;
      _panned = false;
      _penTouched = _pens.isDown;
    }
    _fling.stop();
    _zoomAtStart = _zoom;
    _lastFocal = details.localFocalPoint;
    _trackpad = details.kind == PointerDeviceKind.trackpad;
    _tracker = VelocityTracker.withKind(PointerDeviceKind.touch);
  }

  void _onScaleUpdate(ScaleUpdateDetails details) {
    final focal = details.localFocalPoint;
    final twoFingers = details.pointerCount >= 2 || _trackpad;
    final held = widget.holdsFingers?.call() ?? false;
    final swiping = _threeFingerSwipes && _quickTouches.fingers >= 3;
    if (_pens.isDown) _penTouched = true;
    if (_penTouched ||
        held ||
        swiping ||
        !(twoFingers || widget.panWithOneFinger)) {
      _lastFocal = focal;
      return;
    }
    _panned = true;
    if (details.sourceTimeStamp case final at?) {
      _tracker.addPosition(at, focal);
      _lastMoveAt = at;
    }
    final zoom = twoFingers
        ? (_zoomAtStart * details.scale).clamp(minZoom, maxZoom)
        : _zoom;
    // Keep the spot that was under the fingers under them as they move and
    // spread.
    final anchor = (_offset + _lastFocal) / _zoom;
    setState(() => _setView(zoom, anchor * zoom - focal));
    _lastFocal = focal;
  }

  void _onScaleEnd(ScaleEndDetails details) {
    // Lifting one of two fingers ends the gesture too, and starts another
    // for the finger left. Glide only once all are up, so the page doesn't
    // slide under a finger still resting on it, but remember how fast the
    // fingers went.
    final measured = _lastMoveAt == null
        ? Offset.zero
        : _tracker.getVelocity().pixelsPerSecond;
    if (details.pointerCount > 0) {
      if (_panned && !_penTouched && _lastMoveAt != null) {
        _liftedVelocity = measured;
        _liftedAt = _lastMoveAt!;
      }
      _lastMoveAt = null;
      return;
    }
    _lastMoveAt = null;
    final lifted = _liftedVelocity;
    _liftedVelocity = null;
    if (!_panned || _penTouched) return;
    var velocity = details.velocity.pixelsPerSecond;
    for (final other in [measured, ?lifted]) {
      if (other.distance > velocity.distance) velocity = other;
    }
    _glide(velocity);
  }

  /// Lets the page glide on at [velocity], the fingers' speed, slowing down
  /// as it goes. Flicking again the way it was gliding speeds it up.
  void _glide(Offset velocity) {
    if (velocity.distance < kMinFlingVelocity) return;
    final caught = _caughtVelocity;
    _caughtVelocity = Offset.zero;
    if (caught.dx * velocity.dx + caught.dy * velocity.dy > 0) {
      velocity += caught;
    }
    final speed = math.min(velocity.distance, maxFlingSpeed);
    _flingStart = _offset;
    _flingDirection = velocity / velocity.distance;
    _fling
      ..value = 0
      ..animateWith(FrictionSimulation(flingFriction, 0, speed));
  }

  void _onFlingTick() {
    final target = _flingStart - _flingDirection * _fling.value;
    setState(() => _setView(_zoom, target));
    // A way that reaches its end stops there while the other glides on: no
    // flick is quite straight, and pages that fit the width can't go
    // sideways at all. Stop once neither way can go further.
    bool stuck(double direction, double at, double wanted) =>
        direction.abs() < 1e-3 || (at - wanted).abs() > 0.5;
    if (stuck(_flingDirection.dx, _offset.dx, target.dx) &&
        stuck(_flingDirection.dy, _offset.dy, target.dy)) {
      _fling.stop();
    }
  }

  void _onPointerSignal(PointerSignalEvent event) {
    if (event is! PointerScrollEvent) return;
    GestureBinding.instance.pointerSignalResolver.register(event, (event) {
      final scroll = event as PointerScrollEvent;
      _fling.stop();
      setState(() {
        if (HardwareKeyboard.instance.isControlPressed) {
          final zoom = (_zoom * math.exp(-scroll.scrollDelta.dy / 300)).clamp(
            minZoom,
            maxZoom,
          );
          final anchor = (_offset + scroll.localPosition) / _zoom;
          _setView(zoom, anchor * zoom - scroll.localPosition);
        } else {
          _setView(_zoom, _offset + scroll.scrollDelta);
        }
      });
    });
  }

  @override
  void dispose() {
    _fling.dispose();
    _quickTouches.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        _layOut(constraints.biggest);
        final width = _pageWidth * _zoom;
        final pages = <Widget>[];
        for (
          var i = _tops.isEmpty ? 0 : _pageAt(_offset.dy / _zoom);
          i < _tops.length;
          i++
        ) {
          final top = _pageTop(i) * _zoom - _offset.dy;
          if (top >= _viewport.height) break;
          final height = _pageHeight(i) * _zoom;
          if (top + height <= 0) continue;
          pages.add(
            Positioned(
              key: widget.pageKey(i),
              left: _lefts[i] * _zoom - _offset.dx,
              top: top,
              width: width,
              height: height,
              child: widget.pageBuilder(context, i),
            ),
          );
        }
        return Listener(
          onPointerDown: _onPointerDown,
          onPointerMove: _quickTouches.move,
          onPointerUp: _onPointerGone,
          onPointerCancel: _onPointerGone,
          onPointerSignal: _onPointerSignal,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            supportedDevices: const {
              PointerDeviceKind.touch,
              PointerDeviceKind.trackpad,
            },
            onScaleStart: _onScaleStart,
            onScaleUpdate: _onScaleUpdate,
            onScaleEnd: _onScaleEnd,
            child: ClipRect(
              child: Stack(
                children: [
                  ...pages,
                  if (widget.end case final end?
                      when _tops.isNotEmpty &&
                          _columnHeight * _zoom - _offset.dy < _viewport.height)
                    Positioned(
                      left: 0,
                      right: 0,
                      top: _columnHeight * _zoom - _offset.dy,
                      height: endHeight,
                      child: Center(child: end),
                    ),
                  if (widget.overlayBuilder case final overlayBuilder?)
                    Positioned.fill(
                      child: overlayBuilder(
                        context,
                        _viewport,
                        (index) => index < 0 || index >= _tops.length
                            ? null
                            : _pageRect(index),
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
