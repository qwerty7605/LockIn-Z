import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';

import '../../../domain/models/page_text.dart';
import 'page_image_frame.dart';
import 'selection_painter.dart';
import 'table_layout.dart';
import 'text_layout.dart';

/// Paints a page's typed text, bottom first, with selected text where a
/// drag in progress puts it.
class TextLayerPainter extends CustomPainter {
  TextLayerPainter({
    required this.texts,
    required this.selection,
    required this.pageWidth,
  }) : super(
         repaint: Listenable.merge([
           texts,
           selection,
           // Fonts that finish loading.
           PaintingBinding.instance.systemFonts,
         ]),
       );

  final ValueListenable<List<PageText>> texts;
  final ValueListenable<InkSelection?> selection;

  /// The page's width in page coordinates.
  final double pageWidth;

  @override
  void paint(Canvas canvas, Size size) {
    if (texts.value.isEmpty) return;
    final selected = selection.value;
    final transform = selected?.transform;
    final moving = {
      if (transform != null)
        for (final text in selected!.texts) text.id,
    };
    canvas
      ..save()
      ..scale(size.width / pageWidth);
    for (final text in texts.value) {
      paintText(
        canvas,
        moving.contains(text.id) ? transform!.applyToText(text) : text,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(TextLayerPainter oldDelegate) =>
      oldDelegate.texts != texts ||
      oldDelegate.selection != selection ||
      oldDelegate.pageWidth != pageWidth;
}

/// Paints [text] where it is on its page, in page points.
void paintText(Canvas canvas, PageText text) {
  if (text.table != null) {
    final table = TableLayout(text)..paint(canvas);
    for (final cell in table.cells) {
      paintText(canvas, cell.text);
    }
    return;
  }
  final middle = text.frame.center;
  if (text.isNote) {
    canvas
      ..save()
      ..translate(middle.dx, middle.dy)
      ..rotate(text.rotation);
    paintNote(canvas, text.frame.shift(-middle), Color(text.color));
    canvas.restore();
    return;
  }
  final laidOut = LaidOutText(text);
  canvas
    ..save()
    ..translate(middle.dx, middle.dy)
    ..rotate(text.rotation);
  final look = text.look;
  if (look != null && look.hasBox) {
    final box = RRect.fromRectAndRadius(
      boxAround(text).shift(-middle),
      Radius.circular(text.fontSize * boxRoundness),
    );
    if (look.fill case final fill?) {
      canvas.drawRRect(box, Paint()..color = Color(fill));
    }
    if (look.border case final border?) {
      canvas.drawRRect(
        box,
        Paint()
          ..color = Color(border)
          ..style = PaintingStyle.stroke
          ..strokeWidth = text.fontSize * boxLine,
      );
    }
  }
  laidOut.paint(canvas, Offset(-text.width / 2, -text.height / 2));
  canvas.restore();
  laidOut.dispose();
}
