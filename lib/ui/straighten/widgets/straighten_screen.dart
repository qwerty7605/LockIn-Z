import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../domain/models/photo_corners.dart';
import '../../core/screen_title.dart';
import '../view_models/straighten_view_model.dart';

/// Opens the straighten screen on the photo [loadPhoto] gives, and returns
/// a picture of the page or board in it seen straight on, as a JPEG file;
/// null if the user cancels. It starts with [corners] picked, or else looks
/// for the page.
///
/// Unless [wholeToo], the whole photo as it is isn't an answer, for a
/// picture that's already on a page.
Future<Uint8List?> showStraightenScreen(
  BuildContext context, {
  required Future<ui.Image> Function() loadPhoto,
  PhotoCorners? corners,
  bool wholeToo = true,
}) => Navigator.of(context).push(
  MaterialPageRoute<Uint8List>(
    fullscreenDialog: true,
    builder: (_) => ChangeNotifierProvider(
      // Loaded only now, so a failure has the screen to show it.
      create: (context) => StraightenViewModel(
        context.read(),
        photo: loadPhoto(),
        corners: corners,
      ),
      child: StraightenScreen(wholeToo: wholeToo),
    ),
  ),
);

/// A photo with a corner to drag onto each corner of the page or board in
/// it. While one is dragged, a circle shows what's under the finger, larger.
class StraightenScreen extends StatelessWidget {
  const StraightenScreen({super.key, this.wholeToo = true});

  /// Whether the whole photo as it is can be picked too.
  final bool wholeToo;

  /// Room around the photo, so its corners can be taken.
  static const _margin = 24.0;

  /// Below this height, such as on a phone on its side, the hint makes room
  /// for the photo and the buttons go to the top.
  static const _shortHeight = 480.0;

  Future<void> _finish(BuildContext context) async {
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final straight = await context.read<StraightenViewModel>().straighten();
    if (!context.mounted) return;
    if (straight != null) {
      navigator.pop(straight);
      return;
    }
    messenger.showSnackBar(
      const SnackBar(content: Text("Couldn't straighten the photo.")),
    );
  }

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<StraightenViewModel>();
    final photo = viewModel.photo;
    final busy = photo == null || viewModel.working;
    final changed = !viewModel.corners.isWhole || viewModel.turns != 0;
    final isShort = MediaQuery.sizeOf(context).height < _shortHeight;
    final buttons = [
      TextButton.icon(
        onPressed: busy ? null : viewModel.turn,
        icon: const Icon(LucideIcons.rotateCwSquare),
        label: const Text('Turn right'),
      ),
      if (viewModel.corners.isWhole && viewModel.otherFound != null)
        TextButton.icon(
          onPressed: busy ? null : viewModel.pickFound,
          icon: const Icon(LucideIcons.scan),
          label: const Text('Find the page'),
        )
      else
        TextButton.icon(
          onPressed: busy || viewModel.corners.isWhole
              ? null
              : viewModel.pickWhole,
          icon: const Icon(LucideIcons.maximize),
          label: const Text('Whole photo'),
        ),
    ];
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Cancel',
          icon: const Icon(LucideIcons.x),
          onPressed: () => Navigator.pop(context),
        ),
        title: const ScreenTitle('Straighten'),
        actions: [
          if (isShort) ...buttons,
          if (viewModel.working)
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 20),
              child: SizedBox.square(
                dimension: 24,
                child: CircularProgressIndicator(strokeWidth: 3),
              ),
            )
          else
            TextButton(
              onPressed: busy || !(wholeToo || changed)
                  ? null
                  : () => _finish(context),
              child: const Text('Done'),
            ),
          const SizedBox(width: 8),
        ],
      ),
      body: photo == null
          ? Center(
              child: viewModel.failed
                  ? const Text("Couldn't open the photo.")
                  : const CircularProgressIndicator(),
            )
          : SafeArea(
              top: false,
              child: Column(
                children: [
                  Expanded(
                    child: _Photo(viewModel: viewModel, photo: photo),
                  ),
                  if (!isShort) ...[
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Text(
                        viewModel.looking
                            ? 'Looking for the page…'
                            : 'Drag the circles to the corners of the page or '
                                  'board.',
                        textAlign: TextAlign.center,
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
                      child: Wrap(
                        alignment: WrapAlignment.center,
                        spacing: 8,
                        children: buttons,
                      ),
                    ),
                  ],
                ],
              ),
            ),
    );
  }
}

/// The photo, as big as fits, with its corners to drag.
class _Photo extends StatelessWidget {
  const _Photo({required this.viewModel, required this.photo});

  final StraightenViewModel viewModel;
  final ui.Image photo;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      const margin = StraightenScreen._margin;
      final room = Size(
        math.max(0, constraints.maxWidth - 2 * margin),
        math.max(0, constraints.maxHeight - 2 * margin),
      );
      final fitted = applyBoxFit(
        BoxFit.contain,
        Size(viewModel.shape, 1),
        room,
      ).destination;
      final shown = Alignment.center.inscribe(
        fitted,
        const Offset(margin, margin) & room,
      );
      return Semantics(
        label: 'Photo, with four corners to drag',
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          dragStartBehavior: DragStartBehavior.down,
          onPanStart: (details) => viewModel.startDrag(
            details.localPosition - shown.topLeft,
            shown.size,
          ),
          onPanUpdate: (details) => viewModel.dragTo(
            details.localPosition - shown.topLeft,
            shown.size,
          ),
          onPanEnd: (_) => viewModel.endDrag(),
          onPanCancel: viewModel.endDrag,
          child: ClipRect(
            child: CustomPaint(
              size: constraints.biggest,
              painter: StraightenPainter(
                photo: photo,
                turns: viewModel.turns,
                corners: viewModel.corners,
                dragging: viewModel.dragging,
                shown: shown,
                color: Theme.of(context).colorScheme.primary,
              ),
            ),
          ),
        ),
      );
    },
  );
}

/// Paints [photo], turned by [turns], in [shown], dimmed outside [corners],
/// with a ring on each corner. While [dragging] one, a circle away from the
/// finger shows the photo around it larger.
class StraightenPainter extends CustomPainter {
  StraightenPainter({
    required this.photo,
    required this.turns,
    required this.corners,
    required this.dragging,
    required this.shown,
    required this.color,
  });

  final ui.Image photo;
  final int turns;
  final PhotoCorners corners;
  final int? dragging;
  final Rect shown;

  /// The lines' and rings' color.
  final Color color;

  /// How big the circle is, and how much larger it shows the photo.
  static const _circle = 60.0;
  static const _larger = 2.5;

  static final _photoPaint = Paint()..filterQuality = FilterQuality.medium;
  static final _dim = Paint()..color = const Color(0x80000000);

  List<Offset> get _points => [
    for (final corner in corners.all)
      Offset(
        shown.left + corner.x * shown.width,
        shown.top + corner.y * shown.height,
      ),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final points = _points;
    _paintPhoto(canvas);
    canvas.drawPath(
      Path()
        ..fillType = PathFillType.evenOdd
        ..addRect(shown)
        ..addPolygon(points, true),
      _dim,
    );
    _paintSides(canvas, points, 1);
    for (final point in points) {
      canvas
        ..drawCircle(point, 12, _stroke(const Color(0xFFFFFFFF), 6))
        ..drawCircle(point, 12, _stroke(color, 3));
    }
    if (dragging case final corner?) {
      _paintCircle(canvas, size, points, points[corner]);
    }
  }

  static Paint _stroke(Color color, double width) => Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..color = color;

  void _paintPhoto(Canvas canvas) {
    final upright = turns.isEven ? shown.size : shown.size.flipped;
    canvas
      ..save()
      ..translate(shown.center.dx, shown.center.dy)
      ..rotate(turns * math.pi / 2)
      ..drawImageRect(
        photo,
        Rect.fromLTWH(0, 0, photo.width.toDouble(), photo.height.toDouble()),
        Rect.fromCenter(
          center: Offset.zero,
          width: upright.width,
          height: upright.height,
        ),
        _photoPaint,
      )
      ..restore();
  }

  /// The lines between [points], light around so they show on any photo, in
  /// a view [scale] times larger.
  void _paintSides(Canvas canvas, List<Offset> points, double scale) {
    final sides = Path()..addPolygon(points, true);
    canvas
      ..drawPath(sides, _stroke(const Color(0xB3FFFFFF), 4 / scale))
      ..drawPath(sides, _stroke(color, 2 / scale));
  }

  /// The photo around [corner], larger, in a circle at the top of the
  /// photo, on the side away from it.
  void _paintCircle(
    Canvas canvas,
    Size size,
    List<Offset> points,
    Offset corner,
  ) {
    const room = _circle + 12;
    final center = Offset(
      corner.dx < shown.center.dx
          ? math.min(size.width - room, shown.right)
          : math.max(room, shown.left),
      math.max(room, shown.top),
    );
    final circle = Rect.fromCircle(center: center, radius: _circle);
    canvas
      ..save()
      ..clipPath(Path()..addOval(circle))
      ..drawRect(circle, Paint()..color = const Color(0xFF000000))
      ..translate(center.dx, center.dy)
      ..scale(_larger)
      ..translate(-corner.dx, -corner.dy);
    _paintPhoto(canvas);
    _paintSides(canvas, points, _larger);
    canvas
      ..restore()
      ..drawCircle(center, _circle, _stroke(const Color(0xFFFFFFFF), 5))
      ..drawCircle(center, _circle, _stroke(color, 2));
  }

  @override
  bool shouldRepaint(StraightenPainter oldDelegate) =>
      oldDelegate.photo != photo ||
      oldDelegate.turns != turns ||
      oldDelegate.corners != corners ||
      oldDelegate.dragging != dragging ||
      oldDelegate.shown != shown ||
      oldDelegate.color != color;
}
