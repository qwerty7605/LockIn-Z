import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';

import '../../../domain/models/page_image.dart';
import '../view_models/page_pictures.dart';
import 'page_image_frame.dart';
import 'selection_painter.dart';

/// Paints a page's images, bottom first, with selected ones where a drag in
/// progress puts them. An image still loading, or whose file can't be read,
/// shows as a grey box.
class ImageLayerPainter extends CustomPainter {
  ImageLayerPainter({
    required this.images,
    required this.selection,
    required this.pictures,
    required this.pageWidth,
  }) : super(repaint: Listenable.merge([images, selection, pictures]));

  final ValueListenable<List<PageImage>> images;
  final ValueListenable<InkSelection?> selection;
  final PagePictures pictures;

  /// The page's width in page coordinates.
  final double pageWidth;

  static final _picturePaint = Paint()..filterQuality = FilterQuality.medium;
  static final _placeholderFill = Paint()..color = const Color(0x14000000);
  static final _placeholderEdge = Paint()
    ..color = const Color(0x33000000)
    ..style = PaintingStyle.stroke;

  @override
  void paint(Canvas canvas, Size size) {
    final current = images.value;
    if (current.isEmpty) return;
    final selected = selection.value;
    final transform = selected?.transform;
    final moving = transform == null
        ? const <String>{}
        : {for (final image in selected!.images) image.id};
    final scale = size.width / pageWidth;
    canvas
      ..save()
      ..scale(scale);
    _placeholderEdge.strokeWidth = 1 / scale;
    for (final image in current) {
      final shown = moving.contains(image.id)
          ? transform!.applyToImage(image)
          : image;
      final frame = shown.frame;
      final turned = shown.rotation != 0;
      if (turned) {
        final middle = frame.center;
        canvas
          ..save()
          ..translate(middle.dx, middle.dy)
          ..rotate(shown.rotation)
          ..translate(-middle.dx, -middle.dy);
      }
      final picture = pictures[image.fileId];
      if (picture == null) {
        canvas
          ..drawRect(frame, _placeholderFill)
          ..drawRect(frame, _placeholderEdge);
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
    canvas.restore();
  }

  @override
  bool shouldRepaint(ImageLayerPainter oldDelegate) =>
      oldDelegate.images != images ||
      oldDelegate.selection != selection ||
      oldDelegate.pictures != pictures ||
      oldDelegate.pageWidth != pageWidth;
}
