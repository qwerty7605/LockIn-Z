import 'page_image.dart';
import 'stroke.dart';

/// A sticker in the user's collection: ink and pictures saved to put on
/// pages again, like a stamp. Stickers belong to the app, not to one
/// notebook. Positions are in page points from the sticker's top left.
class Sticker {
  const Sticker({
    required this.id,
    required this.width,
    required this.height,
    this.ink = const [],
    this.images = const [],
    required this.createdAt,
  });

  final String id;
  final double width;
  final double height;

  /// Its ink, in drawing order, over its pictures.
  final List<StickerInk> ink;

  /// Its pictures, bottom first.
  final List<StickerImage> images;
  final DateTime createdAt;
}

/// A stroke of ink in a sticker.
class StickerInk {
  const StickerInk({
    required this.tool,
    required this.color,
    required this.width,
    required this.points,
  });

  final StrokeTool tool;

  /// 32-bit ARGB.
  final int color;
  final double width;
  final List<StrokePoint> points;
}

/// A picture in a sticker, from a file the app keeps for stickers.
class StickerImage {
  const StickerImage({
    required this.fileId,
    required this.name,
    required this.format,
    required this.x,
    required this.y,
    required this.width,
    required this.height,
    this.crop = ImageCrop.whole,
    this.rotation = 0,
  });

  final String fileId;

  /// What the picture's file was called, like `Screenshot.png`.
  final String name;
  final ImageFormat format;

  /// Where the part of the picture it shows is, before it's turned by
  /// [rotation].
  final double x;
  final double y;
  final double width;
  final double height;
  final ImageCrop crop;

  /// How far it's turned clockwise about its middle, in radians.
  final double rotation;
}
