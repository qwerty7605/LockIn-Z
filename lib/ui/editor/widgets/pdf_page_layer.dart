import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../../data/services/pdf_reader.dart';

/// Shows a PDF page filling the space it's given, sharp at any zoom.
///
/// It draws the whole page at up to [maxWholePixels]. When the page is shown
/// larger than that, it also draws the part in view at full resolution once
/// scrolling and zooming pause.
class PdfPageLayer extends StatefulWidget {
  const PdfPageLayer({super.key, required this.page});

  final OpenPdfPage page;

  /// The most pixels to draw the whole page with: 16 MB of memory.
  static const maxWholePixels = 4000000;

  /// The most pixels to draw the part in view with, around it included.
  static const maxDetailPixels = 8000000;

  /// How long the view must stay still before the page is drawn again.
  static const settleDelay = Duration(milliseconds: 200);

  @override
  State<PdfPageLayer> createState() => _PdfPageLayerState();
}

/// What the page shows: the part of it on screen, in points, and how many
/// screen pixels each point takes.
typedef _View = ({Rect visible, double scale});

/// A finished drawing of [area] of the page, in points.
typedef _Drawn = ({Rect area, double scale, ui.Image image});

class _PdfPageLayerState extends State<PdfPageLayer> {
  _Drawn? _whole;
  _Drawn? _detail;
  PdfDrawing? _drawingWhole;
  PdfDrawing? _drawingDetail;
  bool _failed = false;
  _View? _lastView;
  Timer? _settleTimer;

  /// The screen, as of the last build.
  Size _screenSize = Size.zero;
  double _pixelRatio = 1;

  @override
  void didUpdateWidget(PdfPageLayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.page != widget.page) _reset();
  }

  @override
  void dispose() {
    _reset();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _screenSize = MediaQuery.sizeOf(context);
    _pixelRatio = MediaQuery.devicePixelRatioOf(context);
    // The page scroller rebuilds its pages whenever it scrolls or zooms, so
    // checking after every build keeps up with the view.
    WidgetsBinding.instance.addPostFrameCallback((_) => _checkView());
    if (_failed && _whole == null) return const _CantBeShown();
    return RepaintBoundary(
      child: CustomPaint(
        size: Size.infinite,
        painter: _PdfPagePainter(
          pageSize: widget.page.size,
          whole: _whole,
          detail: _detail,
        ),
      ),
    );
  }

  void _checkView() {
    if (!mounted || _failed) return;
    final view = _currentView();
    if (view == null) return;
    if (_whole == null && _drawingWhole == null) _drawWhole(view);
    if (view == _lastView) return;
    _lastView = view;
    _settleTimer?.cancel();
    _settleTimer = Timer(PdfPageLayer.settleDelay, _onSettled);
  }

  void _onSettled() {
    if (!mounted || _failed) return;
    final view = _currentView();
    if (view == null) return;
    final wholeScale = _drawingWhole?.scale ?? _whole?.scale;
    if (wholeScale != _wholeScale(view)) _drawWhole(view);
    _updateDetail(view);
  }

  _View? _currentView() {
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.hasSize || box.size.isEmpty) return null;
    final pageSize = widget.page.size;
    // Damaged PDFs can have pages without a size.
    if (pageSize.isEmpty || !pageSize.isFinite) return null;
    final topLeft = box.localToGlobal(Offset.zero);
    final onScreen = (topLeft & box.size).intersect(Offset.zero & _screenSize);
    if (onScreen.width <= 0 || onScreen.height <= 0) return null;
    final pointsPerPixel = pageSize.width / box.size.width;
    return (
      visible: Rect.fromLTRB(
        (onScreen.left - topLeft.dx) * pointsPerPixel,
        (onScreen.top - topLeft.dy) * pointsPerPixel,
        (onScreen.right - topLeft.dx) * pointsPerPixel,
        (onScreen.bottom - topLeft.dy) * pointsPerPixel,
      ),
      scale: _pixelRatio / pointsPerPixel,
    );
  }

  /// The scale to draw the whole page at: a step at or above the view's, so
  /// zooming redraws only now and then, and small enough to fit
  /// [PdfPageLayer.maxWholePixels].
  double _wholeScale(_View view) {
    final pageSize = widget.page.size;
    final step = math.pow(2, (_log2(view.scale) * 4).ceil() / 4).toDouble();
    final limit = math.sqrt(
      PdfPageLayer.maxWholePixels / (pageSize.width * pageSize.height),
    );
    return math.min(step, limit);
  }

  void _drawWhole(_View view) {
    _drawingWhole?.cancel();
    final drawing = _drawingWhole = widget.page.draw(
      Offset.zero & widget.page.size,
      _wholeScale(view),
    );
    _finish(drawing, () => _drawingWhole, (drawn) {
      _drawingWhole = null;
      _whole?.image.dispose();
      _whole = drawn;
    });
  }

  void _updateDetail(_View view) {
    final wholeScale = _drawingWhole?.scale ?? _whole?.scale ?? 0;
    if (view.scale <= wholeScale * 1.05) {
      // The whole page is sharp enough by itself.
      _drawingDetail?.cancel();
      _drawingDetail = null;
      if (_detail case final detail?) {
        setState(() => _detail = null);
        detail.image.dispose();
      }
      return;
    }
    // The drawing under way, or else the one shown, may already do.
    final latest = switch ((_drawingDetail, _detail)) {
      (final drawing?, _) => (area: drawing.area, scale: drawing.scale),
      (null, final shown?) => (area: shown.area, scale: shown.scale),
      _ => null,
    };
    if (latest != null &&
        latest.scale == view.scale &&
        _contains(latest.area, view.visible)) {
      return;
    }
    _drawingDetail?.cancel();
    final next = _drawingDetail = widget.page.draw(
      _detailArea(view),
      view.scale,
    );
    _finish(next, () => _drawingDetail, (drawn) {
      _drawingDetail = null;
      _detail?.image.dispose();
      _detail = drawn;
    });
  }

  /// The part in view and some of what's around it, so a small scroll
  /// doesn't show the blurrier whole page at the edges.
  Rect _detailArea(_View view) {
    final visible = view.visible;
    final around = visible
        .inflate(math.max(visible.width, visible.height) / 4)
        .intersect(Offset.zero & widget.page.size);
    final pixels = around.width * around.height * view.scale * view.scale;
    return pixels <= PdfPageLayer.maxDetailPixels ? around : visible;
  }

  /// Shows [drawing] when it's done, if it's still [current] then.
  void _finish(
    PdfDrawing drawing,
    PdfDrawing? Function() current,
    void Function(_Drawn drawn) show,
  ) {
    drawing.image.then(
      (image) {
        if (!mounted || current() != drawing) {
          image?.dispose();
        } else if (image == null) {
          // Only replaced drawings are cancelled, so this one failed.
          setState(() => _failed = true);
        } else {
          setState(
            () =>
                show((area: drawing.area, scale: drawing.scale, image: image)),
          );
        }
      },
      onError: (Object error, StackTrace stackTrace) {
        if (mounted && current() == drawing) setState(() => _failed = true);
        FlutterError.reportError(
          FlutterErrorDetails(
            exception: error,
            stack: stackTrace,
            library: 'editor',
            context: ErrorDescription('while drawing a PDF page'),
          ),
        );
      },
    );
  }

  void _reset() {
    _settleTimer?.cancel();
    _drawingWhole?.cancel();
    _drawingDetail?.cancel();
    _drawingWhole = _drawingDetail = null;
    _whole?.image.dispose();
    _detail?.image.dispose();
    _whole = _detail = null;
    _lastView = null;
    _failed = false;
  }

  static double _log2(double x) => math.log(x) / math.ln2;

  /// Whether [outer] holds all of [inner], give or take rounding.
  static bool _contains(Rect outer, Rect inner) {
    const slack = 0.01;
    return outer.left <= inner.left + slack &&
        outer.top <= inner.top + slack &&
        outer.right >= inner.right - slack &&
        outer.bottom >= inner.bottom - slack;
  }
}

/// Says why the page is blank.
class _CantBeShown extends StatelessWidget {
  const _CantBeShown();

  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.all(8),
    child: Center(
      // Smaller in the small pictures of the pages.
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          "This page of the PDF can't be shown.",
          // PDF pages are white paper, in dark mode too.
          style: TextStyle(color: Color(0xFF5F6368), fontSize: 16),
        ),
      ),
    ),
  );
}

class _PdfPagePainter extends CustomPainter {
  _PdfPagePainter({required this.pageSize, this.whole, this.detail});

  final Size pageSize;
  final _Drawn? whole;
  final _Drawn? detail;

  @override
  void paint(Canvas canvas, Size size) {
    final pixelsPerPoint = size.width / pageSize.width;
    // Medium quality smooths drawings shown smaller than they were drawn.
    final paint = Paint()..filterQuality = FilterQuality.medium;
    for (final drawn in [whole, detail]) {
      if (drawn == null) continue;
      final image = drawn.image;
      canvas.drawImageRect(
        image,
        Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
        Rect.fromLTRB(
          drawn.area.left * pixelsPerPoint,
          drawn.area.top * pixelsPerPoint,
          drawn.area.right * pixelsPerPoint,
          drawn.area.bottom * pixelsPerPoint,
        ),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_PdfPagePainter oldDelegate) =>
      oldDelegate.pageSize != pageSize ||
      oldDelegate.whole != whole ||
      oldDelegate.detail != detail;
}
