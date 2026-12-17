import 'package:flutter/painting.dart';

import '../../domain/models/page_text.dart';
import '../../domain/models/shape_kind.dart';
import '../../domain/models/sticker.dart';
import '../../domain/models/stroke.dart';
import '../editor/ink/shapes.dart';
import '../editor/ink/text_layout.dart';

/// A sticker that comes with the app, and what it's called.
typedef PackSticker = ({String name, Sticker sticker});

/// Stickers that come with the app, by theme. They're drawn here from ink
/// and text, so they need no files, and can't be deleted.
class StickerPack {
  const StickerPack(this.name, this.stickers);

  final String name;
  final List<PackSticker> stickers;

  /// The packs, made on first use: text needs the app's font to measure.
  static List<StickerPack> get all => _all ??= [_labels(), _marks()];
  static List<StickerPack>? _all;
}

final _made = DateTime.utc(2026, 12, 18);

const _ink = 0xFF1B1B1F;

/// Words to mark notes with, on a band of color like a highlighter's.
StickerPack _labels() {
  const fontSize = 16.0;
  const height = 34.0;
  const band = height - 4;
  // The band's round ends take this much at each side.
  const padding = band / 2;
  const lineHeight = fontSize * textLineHeight;
  const labels = [
    ('Important', 0xFFFF8A80),
    ('Review', 0xFFFFE135),
    ('Exam', 0xFFFF80AB),
    ('Homework', 0xFF80D8FF),
    ('To do', 0xFFFFD180),
    ('Done', 0xFFB9F6CA),
    ('Remember', 0xFFEA80FC),
    ('Key idea', 0xFFFFE135),
    ('Definition', 0xFF84FFFF),
    ('Example', 0xFFCCFF90),
    ('Formula', 0xFFB388FF),
    ('Summary', 0xFF80D8FF),
    ('Question?', 0xFFFFD180),
    ('Due', 0xFFFF8A80),
  ];
  return StickerPack('Labels', [
    for (final (i, (words, color)) in labels.indexed)
      () {
        final measured = PageText(
          id: '',
          pageId: '',
          content: words,
          fontSize: fontSize,
          color: _ink,
          x: 0,
          y: 0,
          width: double.infinity,
          height: lineHeight,
          addedAt: _made,
        );
        final textWidth = unwrappedWidth(measured) + 1;
        final width = textWidth + 2 * padding;
        return (
          name: words,
          sticker: Sticker(
            id: 'pack:labels:$i',
            width: width,
            height: height,
            texts: [
              StickerText(
                content: words,
                fontSize: fontSize,
                color: _ink,
                x: padding,
                y: (height - lineHeight) / 2,
                width: textWidth,
                height: lineHeight,
              ),
            ],
            ink: [
              StickerInk(
                tool: StrokeTool.highlighterLine,
                color: color,
                width: band,
                points: [
                  StrokePoint(x: band / 2, y: height / 2),
                  StrokePoint(x: width - band / 2, y: height / 2),
                ],
              ),
            ],
            createdAt: _made,
          ),
        );
      }(),
  ]);
}

/// Colorful marks drawn from shapes.
StickerPack _marks() {
  const size = 64.0;
  const inset = 6.0;
  const marks = [
    ('Star', ShapeKind.star, 0xFFF9A825),
    ('Heart', ShapeKind.heart, 0xFFE53935),
    ('Check mark', ShapeKind.checkMark, 0xFF2E7D32),
    ('Sparkle', ShapeKind.fourPointStar, 0xFF8E24AA),
    ('Burst', ShapeKind.burst, 0xFFF4511E),
    ('Lightning', ShapeKind.lightning, 0xFFFFB300),
    ('Speech bubble', ShapeKind.speechBubble, 0xFF1E88E5),
    ('Cloud', ShapeKind.cloud, 0xFF4FC3F7),
    ('Drop', ShapeKind.drop, 0xFF039BE5),
    ('Moon', ShapeKind.crescent, 0xFF5E35B1),
    ('Arrow', ShapeKind.arrow, 0xFFD81B60),
    ('Curved arrow', ShapeKind.curvedArrow, 0xFF00897B),
    ('Plus', ShapeKind.plus, 0xFF43A047),
    ('Flask', ShapeKind.flask, 0xFF00ACC1),
    ('Atom', ShapeKind.atom, 0xFF3949AB),
    ('Gear', ShapeKind.gear, 0xFF546E7A),
    ('Note', ShapeKind.note, 0xFFFB8C00),
    ('Infinity', ShapeKind.infinity, 0xFF6D4C41),
  ];
  return StickerPack('Marks', [
    for (final (i, (name, kind, color)) in marks.indexed)
      (
        name: name,
        sticker: Sticker(
          id: 'pack:marks:$i',
          width: size,
          height: size,
          ink: [
            StickerInk(
              tool: StrokeTool.line,
              color: color,
              width: 3,
              points: kind.group == ShapeGroup.lines
                  ? shapePoints(
                      kind,
                      const Offset(inset, size / 2),
                      const Offset(size - inset, size / 2),
                      width: 3,
                    )
                  : shapePoints(
                      kind,
                      const Offset(inset, inset),
                      const Offset(size - inset, size - inset),
                      width: 3,
                    ),
            ),
          ],
          createdAt: _made,
        ),
      ),
  ]);
}
