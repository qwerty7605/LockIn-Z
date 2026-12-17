import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../domain/models/page_image.dart';
import '../view_models/crop_view_model.dart';

/// Opens the crop screen on the picture [loadPicture] gives, for an image
/// showing [crop] of it, and returns the crop picked; null if the user
/// cancels.
Future<ImageCrop?> showCropScreen(
  BuildContext context, {
  required ImageCrop crop,
  required Future<ui.Image> Function() loadPicture,
}) => Navigator.of(context).push(
  MaterialPageRoute<ImageCrop>(
    fullscreenDialog: true,
    builder: (_) => ChangeNotifierProvider(
      // Loaded only now, so a failure has the screen to show it.
      create: (_) => CropViewModel(crop: crop, picture: loadPicture()),
      child: const CropScreen(),
    ),
  ),
);

/// The whole picture with a frame around the part to keep. Dragging a
/// corner or side of the frame changes it, and dragging inside moves it;
/// what's outside it is dimmed.
class CropScreen extends StatelessWidget {
  const CropScreen({super.key});

  /// Room around the picture, so its corners and sides can be taken.
  static const _margin = 24.0;

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<CropViewModel>();
    final picture = viewModel.picture;
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Cancel',
          icon: const Icon(LucideIcons.x),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text('Crop'),
        actions: [
          TextButton(
            onPressed: viewModel.crop.isWhole ? null : viewModel.reset,
            child: const Text('Reset'),
          ),
          TextButton(
            onPressed: picture == null
                ? null
                : () => Navigator.pop(context, viewModel.crop),
            child: const Text('Done'),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: picture == null
          ? Center(
              child: viewModel.failed
                  ? const Text("Couldn't open the picture.")
                  : const CircularProgressIndicator(),
            )
          : LayoutBuilder(
              builder: (context, constraints) {
                final room = Size(
                  math.max(0, constraints.maxWidth - 2 * _margin),
                  math.max(0, constraints.maxHeight - 2 * _margin),
                );
                final fitted = applyBoxFit(
                  BoxFit.contain,
                  Size(picture.width.toDouble(), picture.height.toDouble()),
                  room,
                ).destination;
                final shown = Alignment.center.inscribe(
                  fitted,
                  const Offset(_margin, _margin) & room,
                );
                return GestureDetector(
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
                  child: CustomPaint(
                    size: constraints.biggest,
                    painter: CropPainter(
                      picture: picture,
                      crop: viewModel.crop,
                      shown: shown,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                  ),
                );
              },
            ),
    );
  }
}

/// Paints [picture] in [shown], dimmed outside [crop], with the frame
/// around the part kept and its corners and sides marked to drag.
class CropPainter extends CustomPainter {
  CropPainter({
    required this.picture,
    required this.crop,
    required this.shown,
    required this.color,
  });

  final ui.Image picture;
  final ImageCrop crop;
  final Rect shown;

  /// The frame's color.
  final Color color;

  static final _picturePaint = Paint()..filterQuality = FilterQuality.medium;
  static final _dim = Paint()..color = const Color(0x99000000);
  static final _handleEdge = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2
    ..color = const Color(0xFFFFFFFF);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawImageRect(
      picture,
      Rect.fromLTWH(0, 0, picture.width.toDouble(), picture.height.toDouble()),
      shown,
      _picturePaint,
    );
    final kept = Rect.fromLTRB(
      shown.left + crop.left * shown.width,
      shown.top + crop.top * shown.height,
      shown.left + crop.right * shown.width,
      shown.top + crop.bottom * shown.height,
    );
    canvas
      ..drawPath(
        Path()
          ..fillType = PathFillType.evenOdd
          ..addRect(shown)
          ..addRect(kept),
        _dim,
      )
      ..drawRect(
        kept,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = color,
      );
    final fill = Paint()..color = color;
    for (final corner in [
      kept.topLeft,
      kept.topRight,
      kept.bottomRight,
      kept.bottomLeft,
    ]) {
      canvas
        ..drawCircle(corner, 8, fill)
        ..drawCircle(corner, 8, _handleEdge);
    }
    for (final side in [
      Rect.fromCenter(center: kept.topCenter, width: 24, height: 6),
      Rect.fromCenter(center: kept.bottomCenter, width: 24, height: 6),
      Rect.fromCenter(center: kept.centerLeft, width: 6, height: 24),
      Rect.fromCenter(center: kept.centerRight, width: 6, height: 24),
    ]) {
      final rounded = RRect.fromRectAndRadius(side, const Radius.circular(3));
      canvas
        ..drawRRect(rounded, fill)
        ..drawRRect(rounded, _handleEdge);
    }
  }

  @override
  bool shouldRepaint(CropPainter oldDelegate) =>
      oldDelegate.picture != picture ||
      oldDelegate.crop != crop ||
      oldDelegate.shown != shown ||
      oldDelegate.color != color;
}
