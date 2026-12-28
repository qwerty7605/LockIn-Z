import 'dart:math' as math;
import 'dart:ui';

import '../../../domain/models/page_export.dart';
import '../../../domain/models/page_table.dart';
import '../../../domain/models/page_text.dart';
import 'page_image_frame.dart';
import 'text_layout.dart';

/// A table's cell with something in it, as text of its own where it is on
/// the page, and where in the table's text what it says starts.
typedef TableCell = ({PageText text, int start});

/// Where the parts of a table are, from the top left of its frame, before
/// it's turned.
class TableLayout {
  TableLayout._(this._text, this._table, this.across, this.down, this._cells);

  factory TableLayout(PageText text) {
    final table = text.table!;
    final padding = text.fontSize * _padding;
    final across = <double>[0];
    for (final column in table.columns) {
      across.add(across.last + column * text.width);
    }
    final down = <double>[0];
    final cells = <({PageText text, int start})>[];
    var start = 0;
    final lines = text.content.split('\n').take(PageTable.mostRows).toList();
    for (final line in lines) {
      var height = math.max(
        table.rowHeight,
        text.fontSize * textLineHeight + padding,
      );
      var at = start;
      for (final (i, said) in line.split('\t').indexed) {
        if (i < table.columns.length && said.trim().isNotEmpty) {
          final cell = fitted(
            PageText(
              id: text.id,
              pageId: text.pageId,
              content: said,
              font: text.font,
              fontSize: text.fontSize,
              color: text.color,
              x: across[i] + padding,
              y: down.last + padding / 2,
              width: math.max(
                across[i + 1] - across[i] - 2 * padding,
                text.fontSize / 2,
              ),
              height: text.fontSize * textLineHeight,
              addedAt: text.addedAt,
            ),
          );
          height = math.max(height, cell.height + padding);
          cells.add((text: cell, start: at));
        }
        at += said.length + 1;
      }
      start += line.length + 1;
      down.add(down.last + height);
    }
    return TableLayout._(text, table, across, down, cells);
  }

  /// The space around a cell's words, as a share of the letters' size.
  static const _padding = 0.4;

  final PageText _text;
  final PageTable _table;

  /// Where its lines are: those down the page, and those across it.
  final List<double> across;
  final List<double> down;
  final List<TableCell> _cells;

  double get height => down.last;

  double get lineWidth => math.max(0.5, _text.fontSize / 16);

  int get lineColor => _faded(0xA0);

  int get _headerColor => _faded(0x24);

  /// The text's color, [alpha] as strong as it is.
  int _faded(int alpha) =>
      (_text.color & 0xFFFFFF) | ((_text.color >>> 24) * alpha ~/ 255) << 24;

  /// The cells that say something, on the page.
  List<TableCell> get cells => [
    for (final (:text, :start) in _cells)
      (
        text: text.copyWith(
          x: _onPage(text.frame.center).dx - text.width / 2,
          y: _onPage(text.frame.center).dy - text.height / 2,
          rotation: _text.rotation,
        ),
        start: start,
      ),
  ];

  Offset _onPage(Offset point) => turnedAbout(
    _text.frame.center,
    _text.frame.topLeft + point,
    _text.rotation,
  );

  /// Its lines and its first row's color, on the page, bottom first.
  List<PdfShape> get shapes {
    final lines = PdfPathBuilder();
    void line(double x1, double y1, double x2, double y2) {
      final from = _onPage(Offset(x1, y1));
      final to = _onPage(Offset(x2, y2));
      lines
        ..moveTo(from.dx, from.dy)
        ..lineTo(to.dx, to.dy);
    }

    for (final x in across) {
      line(x, 0, x, height);
    }
    for (final y in down) {
      line(0, y, across.last, y);
    }
    final header = PdfPathBuilder();
    if (_table.hasHeader) {
      final corners = [
        for (final corner in [
          Offset.zero,
          Offset(across.last, 0),
          Offset(across.last, down[1]),
          Offset(0, down[1]),
        ])
          _onPage(corner),
      ];
      header.moveTo(corners.first.dx, corners.first.dy);
      for (final corner in corners.skip(1)) {
        header.lineTo(corner.dx, corner.dy);
      }
      header.closePath();
    }
    return [
      if (!header.isEmpty) PdfShape.fill(header.build(), color: _headerColor),
      PdfShape.lines(
        lines.build(),
        color: lineColor,
        lineWidth: lineWidth,
        roundEnds: true,
      ),
    ];
  }

  /// Paints all of it but the words, on a page's canvas.
  void paint(Canvas canvas) {
    canvas
      ..save()
      ..translate(_text.frame.center.dx, _text.frame.center.dy)
      ..rotate(_text.rotation)
      ..translate(-_text.width / 2, -_text.height / 2);
    if (_table.hasHeader) {
      canvas.drawRect(
        Rect.fromLTRB(0, 0, across.last, down[1]),
        Paint()..color = Color(_headerColor),
      );
    }
    final lines = Path();
    for (final x in across) {
      lines
        ..moveTo(x, 0)
        ..lineTo(x, height);
    }
    for (final y in down) {
      lines
        ..moveTo(0, y)
        ..lineTo(across.last, y);
    }
    canvas
      ..drawPath(
        lines,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = lineWidth
          ..color = Color(lineColor),
      )
      ..restore();
  }
}

/// [text] as texts without a table: itself, or a table's cells.
List<PageText> plainTextsOf(PageText text) => text.table == null
    ? [text]
    : [for (final cell in TableLayout(text).cells) cell.text];

/// What of [text] a PDF draws besides its words: a table's lines, and the
/// line under a link.
List<PdfShape> textShapes(PageText text) {
  if (text.table != null) return TableLayout(text).shapes;
  if (text.link == null) return const [];
  final painter = layOutText(text);
  final path = PdfPathBuilder();
  for (final line in painter.computeLineMetrics()) {
    final y = line.baseline + text.fontSize * 0.12;
    final from = _placeOn(text, Offset(line.left, y));
    final to = _placeOn(text, Offset(line.left + line.width, y));
    path
      ..moveTo(from.dx, from.dy)
      ..lineTo(to.dx, to.dy);
  }
  painter.dispose();
  return [
    PdfShape.lines(
      path.build(),
      color: text.color,
      lineWidth: math.max(0.5, text.fontSize / 16),
    ),
  ];
}

Offset _placeOn(PageText text, Offset point) =>
    turnedAbout(text.frame.center, text.frame.topLeft + point, text.rotation);
