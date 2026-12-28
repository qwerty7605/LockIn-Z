import 'package:flutter/painting.dart';

import '../../../domain/models/page_text.dart';
import '../../../domain/models/placed_words.dart';
import '../../../domain/models/text_font.dart';
import 'page_image_frame.dart';
import 'table_layout.dart';

/// How far apart lines are, as a share of the font size, in every font.
const textLineHeight = 1.3;

/// [text] laid out in its frame's width, in page points. Dispose of it.
TextPainter layOutText(PageText text) {
  final rightToLeft = readsFromRight(text.content);
  return TextPainter(
    text: TextSpan(
      text: text.content,
      style: TextStyle(
        fontFamily: text.font ?? TextFont.appName,
        // For characters the font hasn't, or while it isn't here.
        fontFamilyFallback: const [TextFont.appName],
        fontSize: text.fontSize,
        height: textLineHeight,
        color: Color(text.color),
        decoration: text.link == null ? null : TextDecoration.underline,
        decorationColor: Color(text.color),
      ),
    ),
    strutStyle: StrutStyle(
      fontFamily: TextFont.appName,
      fontSize: text.fontSize,
      height: textLineHeight,
      forceStrutHeight: true,
    ),
    textDirection: rightToLeft ? TextDirection.rtl : TextDirection.ltr,
  )..layout(
    minWidth: rightToLeft && text.width.isFinite ? text.width : 0,
    maxWidth: text.width,
  );
}

/// How wide the longest line of [text] is when no line wraps.
double unwrappedWidth(PageText text) {
  final painter = layOutText(text.copyWith(width: double.infinity));
  final width = painter.maxIntrinsicWidth;
  painter.dispose();
  return width;
}

/// As many of [text]'s lines as fit in [height], at least one, in a frame as
/// high as they are, and the rest: empty if they all fit.
({PageText text, String rest}) firstLines(PageText text, double height) {
  final painter = layOutText(text);
  if (painter.height <= height) {
    painter.dispose();
    return (text: fitted(text), rest: '');
  }
  // The line that goes past [height] is the first that doesn't fit.
  final line = painter.getLineBoundary(
    painter.getPositionForOffset(Offset(0, height)),
  );
  painter.dispose();
  final cut = line.start > 0 ? line.start : line.end;
  return (
    text: fitted(
      text.copyWith(content: text.content.substring(0, cut).trimRight()),
    ),
    rest: text.content.substring(cut).replaceFirst(_blankLines, '').trimRight(),
  );
}

final _blankLines = RegExp(r'^\s*\n');

/// [text] with its frame as high as its lines, or a table's rows, its first
/// line staying where it is.
PageText fitted(PageText text) {
  final double height;
  if (text.table != null) {
    height = TableLayout(text).height;
  } else {
    final painter = layOutText(text);
    height = painter.height;
    painter.dispose();
  }
  if ((height - text.height).abs() < 0.01) return text;
  final middle =
      text.frame.center +
      turnedAbout(
        Offset.zero,
        Offset(0, (height - text.height) / 2),
        text.rotation,
      );
  return text.copyWith(
    x: middle.dx - text.width / 2,
    y: middle.dy - height / 2,
    height: height,
  );
}
