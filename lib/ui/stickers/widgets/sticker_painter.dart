import 'dart:math' as math;

import 'package:flutter/foundation.dart' show Listenable;
import 'package:flutter/rendering.dart';

import '../../../domain/models/sticker.dart';
import '../../editor/ink/rendered_stroke.dart';
import '../../editor/ink/text_layer_painter.dart';
import '../../editor/view_models/page_pictures.dart';

/// Paints a sticker as large as fits, in the middle: its pictures, its
/// text over them, then its [ink]. A picture still loading, or whose file
/// can't be read, shows as a grey box.
class StickerPainter extends CustomPainter {
  StickerPainter({
    required this.sticker,
    required this.ink,
    required this.pictures,
    this.onDark = false,
  }) : super(
         repaint: Listenable.merge([
           pictures,
           // Fonts that finish loading.
           PaintingBinding.instance.systemFonts,
         ]),
       );

  final Sticker sticker;
  final List<RenderedStroke> ink;
  final PagePictures pictures;

  /// Whether what's behind it is dark.
  final bool onDark;

  static final _picturePaint = Paint()..filterQuality = FilterQuality.medium;
  static final _placeholder = Paint()..color = const Color(0x14000000);

  @override
  void paint(Canvas canvas, Size size) {
    if (sticker.width <= 0 || sticker.height <= 0) return;
    final scale = math.min(
      size.width / sticker.width,
      size.height / sticker.height,
    );
    canvas
      ..save()
      ..translate(
        (size.width - sticker.width * scale) / 2,
        (size.height - sticker.height * scale) / 2,
      )
      ..scale(scale);
    for (final image in sticker.images) {
      final frame = Rect.fromLTWH(image.x, image.y, image.width, image.height);
      final turned = image.rotation != 0;
      if (turned) {
        final middle = frame.center;
        canvas
          ..save()
          ..translate(middle.dx, middle.dy)
          ..rotate(image.rotation)
          ..translate(-middle.dx, -middle.dy);
      }
      final picture = pictures[image.fileId];
      if (picture == null) {
        canvas.drawRect(frame, _placeholder);
      } else {
        final crop = image.crop;
        final width = picture.width.toDouble();
        final height = picture.height.toDouble();
        canvas.drawImageRect(
          picture,
          Rect.fromLTRB(
            crop.left * width,
            crop.top * height,
            crop.right * width,
            crop.bottom * height,
          ),
          frame,
          _picturePaint,
        );
      }
      if (turned) canvas.restore();
    }
    for (final (i, text) in sticker.texts.indexed) {
      paintText(
        canvas,
        text.onPage(id: '$i', pageId: sticker.id, addedAt: sticker.createdAt),
      );
    }
    for (final stroke in ink) {
      stroke.paintOn(canvas, onDark ? stroke.onDarkPaint : stroke.paint);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(StickerPainter oldDelegate) =>
      oldDelegate.sticker != sticker ||
      oldDelegate.ink != ink ||
      oldDelegate.pictures != pictures ||
      oldDelegate.onDark != onDark;
}
