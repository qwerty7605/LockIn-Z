import 'page_image.dart';
import 'page_link.dart';
import 'page_table.dart';
import 'text_look.dart';
import 'page_text.dart';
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
    this.texts = const [],
    required this.createdAt,
  });

  final String id;
  final double width;
  final double height;

  /// Its ink, in drawing order, over its pictures.
  final List<StickerInk> ink;

  /// Its pictures, bottom first.
  final List<StickerImage> images;

  /// Its typed text, over its pictures and under its ink, bottom first.
  final List<StickerText> texts;
  final DateTime createdAt;
}

/// A stroke of ink in a sticker.
class StickerInk {
  const StickerInk({
    required this.tool,
    required this.color,
    required this.width,
    required this.points,
    this.pattern,
    this.roundEnds = 0,
  });

  final StrokeTool tool;

  /// For tape, its pattern's name; null for plain.
  final String? pattern;

  /// For tape, how round its ends are, from 0 to 1.
  final double roundEnds;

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

/// Typed text in a sticker.
class StickerText {
  const StickerText({
    required this.content,
    this.font,
    required this.fontSize,
    required this.color,
    required this.x,
    required this.y,
    required this.width,
    required this.height,
    this.rotation = 0,
    this.link,
    this.table,
    this.look,
  });

  final String content;

  /// The key of the font it's in, or null for the app's own font.
  final String? font;
  final double fontSize;

  /// 32-bit ARGB.
  final int color;

  /// Its frame, before it's turned by [rotation].
  final double x;
  final double y;
  final double width;
  final double height;

  /// How far it's turned clockwise about its middle, in radians.
  final double rotation;

  /// Where a tap on it goes, as `PageText.link`.
  final PageLink? link;

  /// How it looks as a table, if it is one.
  final PageTable? table;

  /// How its letters and lines look, if not all of it is plain.
  final TextLook? look;

  /// This text on page [pageId], as [id], where it is in the sticker.
  PageText onPage({
    required String id,
    required String pageId,
    required DateTime addedAt,
  }) => PageText(
    id: id,
    pageId: pageId,
    content: content,
    font: font,
    fontSize: fontSize,
    color: color,
    x: x,
    y: y,
    width: width,
    height: height,
    rotation: rotation,
    link: link,
    table: table,
    look: look,
    addedAt: addedAt,
  );

  /// [text] as a sticker's.
  factory StickerText.of(PageText text) => StickerText(
    content: text.content,
    font: text.font,
    fontSize: text.fontSize,
    color: text.color,
    x: text.x,
    y: text.y,
    width: text.width,
    height: text.height,
    rotation: text.rotation,
    link: text.link,
    table: text.table,
    look: text.look,
  );
}
