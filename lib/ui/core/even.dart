import 'dart:math' as math;

import 'package:flutter/foundation.dart' show precisionErrorTolerance;
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Children side by side from edge to edge, each as wide as the others, such
/// as two buttons or fields. When the widest one doesn't fit in its share, as
/// with big words on a narrow phone, they go under each other instead, each
/// from edge to edge.
class EvenRow extends MultiChildRenderObjectWidget {
  const EvenRow({super.key, required super.children})
    : spacing = 8,
      runSpacing = 8;

  /// Fields of a form. Their names stand on their upper edges, so under each
  /// other they're as far apart as the form's other fields.
  const EvenRow.fields({super.key, required super.children})
    : spacing = 12,
      runSpacing = 16;

  /// Between the children, side by side.
  final double spacing;

  /// Between them when they're under each other.
  final double runSpacing;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderEvenRow(spacing, runSpacing, Directionality.of(context));

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) =>
      (renderObject as _RenderEvenRow)
        ..spacing = spacing
        ..runSpacing = runSpacing
        ..textDirection = Directionality.of(context);
}

/// Children of one size, such as colors to pick from, in as few rows as they
/// need. The rows are spread from edge to edge, so the room left over is
/// between them and not all at one side, and hold as many as each other:
/// seven that don't fit in a row are four and three. The last row keeps to
/// the columns above it. One that asks for the room beside it, such as a
/// `RoomToTap`, gets half of what's between it and the next.
class EvenWrap extends MultiChildRenderObjectWidget {
  const EvenWrap({
    super.key,
    this.spacing = 8,
    this.runSpacing = 8,
    this.fullRows = false,
    required super.children,
  });

  /// The least room between two in a row.
  final double spacing;

  /// The room between rows.
  final double runSpacing;

  /// Whether each row takes as many as fit. Then the columns are the same for
  /// any number of children, and line up with others above and below them.
  final bool fullRows;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderEvenWrap(
    spacing,
    runSpacing,
    Directionality.of(context),
    fullRows: fullRows,
  );

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) =>
      (renderObject as _RenderEvenWrap)
        ..spacing = spacing
        ..runSpacing = runSpacing
        ..fullRows = fullRows
        ..textDirection = Directionality.of(context);
}

class _EvenParentData extends ContainerBoxParentData<RenderBox> {}

/// How children go in a width: how many [across], how wide [each] is meant to
/// be, whether it has to be that wide, and the [gap] between two.
typedef _Plan = ({int across, double each, bool fills, double gap});

abstract class _RenderEven extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _EvenParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _EvenParentData> {
  _RenderEven(this._spacing, this._runSpacing, this._textDirection);

  double _spacing;
  double get spacing => _spacing;
  set spacing(double value) {
    if (value == _spacing) return;
    _spacing = value;
    markNeedsLayout();
  }

  double _runSpacing;
  double get runSpacing => _runSpacing;
  set runSpacing(double value) {
    if (value == _runSpacing) return;
    _runSpacing = value;
    markNeedsLayout();
  }

  TextDirection _textDirection;
  set textDirection(TextDirection value) {
    if (value == _textDirection) return;
    _textDirection = value;
    markNeedsLayout();
  }

  /// How the children go in [width].
  _Plan _planFor(double width);

  /// Whether children of a row all begin at its top, however high they are.
  /// Otherwise lower ones are in its middle.
  bool get _fromTop;

  double _widest(double Function(RenderBox child) widthOf) {
    var widest = 0.0;
    for (var child = firstChild; child != null; child = childAfter(child)) {
      widest = math.max(widest, widthOf(child));
    }
    return widest;
  }

  /// As wide as the widest child's words on one line.
  double get _widestChild =>
      _widest((child) => child.getMaxIntrinsicWidth(double.infinity));

  /// All of them in one row, as wide as each other.
  double get _inOneRow =>
      _widestChild * childCount + spacing * math.max(0, childCount - 1);

  @override
  void setupParentData(RenderObject child) {
    if (child.parentData is! _EvenParentData) {
      child.parentData = _EvenParentData();
    }
  }

  @override
  double computeMinIntrinsicWidth(double height) =>
      _widest((child) => child.getMinIntrinsicWidth(double.infinity));

  @override
  double computeMaxIntrinsicWidth(double height) => _inOneRow;

  @override
  double computeMinIntrinsicHeight(double width) =>
      computeMaxIntrinsicHeight(width);

  @override
  double computeMaxIntrinsicHeight(double width) => _layOut(
    BoxConstraints(maxWidth: width),
    (child, constraints) => Size(
      constraints.maxWidth,
      child.getMaxIntrinsicHeight(constraints.maxWidth),
    ),
  ).height;

  @override
  Size computeDryLayout(BoxConstraints constraints) =>
      _layOut(constraints, ChildLayoutHelper.dryLayoutChild);

  @override
  void performLayout() => size = _layOut(
    constraints,
    ChildLayoutHelper.layoutChild,
    place: (child, offset) =>
        (child.parentData! as _EvenParentData).offset = offset,
  );

  Size _layOut(
    BoxConstraints constraints,
    ChildLayouter layoutChild, {
    void Function(RenderBox child, Offset offset)? place,
  }) {
    if (firstChild == null) return constraints.smallest;
    final width = constraints.hasBoundedWidth
        ? constraints.maxWidth
        : _inOneRow;
    final (:across, :each, :fills, :gap) = _planFor(width);
    final childConstraints = BoxConstraints(
      minWidth: fills ? each : 0,
      maxWidth: fills ? each : each + gap,
    );
    var top = 0.0;
    var row = <(RenderBox, Size)>[];
    void endRow() {
      final height = row.fold(0.0, (most, it) => math.max(most, it.$2.height));
      for (final (index, (child, size)) in row.indexed) {
        // In the middle of its place, when it's smaller.
        final start =
            index * (each + gap) + (across == 1 ? 0 : (each - size.width) / 2);
        place?.call(
          child,
          Offset(
            _textDirection == TextDirection.ltr
                ? start
                : width - start - size.width,
            _fromTop ? top : top + (height - size.height) / 2,
          ),
        );
      }
      top += height;
      row = [];
    }

    for (var child = firstChild; child != null; child = childAfter(child)) {
      row.add((child, layoutChild(child, childConstraints)));
      final isLast = childAfter(child) == null;
      if (row.length < across && !isLast) continue;
      endRow();
      if (!isLast) top += runSpacing;
    }
    return constraints.constrain(Size(width, top));
  }

  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}

class _RenderEvenRow extends _RenderEven {
  _RenderEvenRow(super._spacing, super._runSpacing, super._textDirection);

  /// A field with something under it stays beside the others.
  @override
  bool get _fromTop => true;

  @override
  _Plan _planFor(double width) {
    final share = (width - spacing * (childCount - 1)) / childCount;
    return _widestChild <= share + precisionErrorTolerance
        ? (across: childCount, each: share, fills: true, gap: spacing)
        : (across: 1, each: width, fills: true, gap: 0);
  }
}

class _RenderEvenWrap extends _RenderEven {
  _RenderEvenWrap(
    super._spacing,
    super._runSpacing,
    super._textDirection, {
    required this._fullRows,
  });

  bool _fullRows;
  set fullRows(bool value) {
    if (value == _fullRows) return;
    _fullRows = value;
    markNeedsLayout();
  }

  @override
  bool get _fromTop => false;

  @override
  _Plan _planFor(double width) {
    final each = math.min(_widestChild, width);
    final most = math.max(
      1,
      ((width + spacing + precisionErrorTolerance) / (each + spacing)).floor(),
    );
    final rows = (childCount / most).ceil();
    final across = _fullRows ? most : (childCount / rows).ceil();
    final spread = across == 1 ? 0.0 : (width - each * across) / (across - 1);
    return (
      across: across,
      each: each,
      fills: false,
      // A few on a wide screen stay together instead of far apart.
      gap: rows == 1 && !_fullRows && spread > each ? spacing : spread,
    );
  }
}
