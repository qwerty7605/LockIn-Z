import 'dart:math' as math;
import 'dart:ui';

import '../../../domain/models/page_image.dart';
import '../../../domain/models/page_text.dart';
import '../../../domain/models/stroke.dart';
import 'page_image_frame.dart';
import 'text_layout.dart';

/// Moves, resizes, stretches and turns selected ink and images: points
/// scale by [scaleX] and [scaleY] along [axis], and turn clockwise by
/// [rotation], about [origin], then move by [offset]. Resizing scales line
/// widths too, so ink keeps its look; stretching leaves them.
class SelectionTransform {
  const SelectionTransform({
    required this.origin,
    this.offset = Offset.zero,
    double scale = 1,
    this.rotation = 0,
  }) : scaleX = scale,
       scaleY = scale,
       axis = 0;

  const SelectionTransform._stretch({
    required this.origin,
    required this.scaleX,
    required this.scaleY,
    required this.axis,
  }) : offset = Offset.zero,
       rotation = 0;

  /// Moves [bounds] by [delta].
  factory SelectionTransform.move(Rect bounds, Offset delta) =>
      SelectionTransform(origin: bounds.topLeft, offset: delta);

  /// Resizes [box] as if [handle] on its edge were dragged by [delta],
  /// keeping the opposite corner or side where it is. A corner keeps the
  /// box's proportions; a side stretches it. It can't shrink below [minSize]
  /// page points across, or grow past [maxScale] times its size. The box is
  /// turned clockwise by [axis] about its middle.
  factory SelectionTransform.resize(
    Rect box,
    Offset delta, {
    SelectionHandle handle = SelectionHandle.bottomRight,
    double axis = 0,
    double minSize = 4,
    double maxScale = 20,
  }) {
    final side = handle.side;
    final origin = turnedAbout(
      box.center,
      SelectionHandle.on(box, -side),
      axis,
    );
    final pull = turnedAbout(Offset.zero, delta, -axis);
    double limited(double scale, double length) =>
        scale.clamp(math.min(1.0, minSize / length), maxScale);
    if (handle.isCorner) {
      final diagonal = Offset(side.dx * box.width, side.dy * box.height);
      final lengthSquared = diagonal.distanceSquared;
      if (lengthSquared == 0) return SelectionTransform(origin: origin);
      // How far along the diagonal the dragged corner is now.
      final corner = diagonal + pull;
      return SelectionTransform(
        origin: origin,
        scale: limited(
          (corner.dx * diagonal.dx + corner.dy * diagonal.dy) / lengthSquared,
          box.longestSide,
        ),
      );
    }
    double stretch(double length, double pull) =>
        length == 0 ? 1 : limited((length + pull) / length, length);
    return SelectionTransform._stretch(
      origin: origin,
      scaleX: side.dx == 0 ? 1 : stretch(box.width, side.dx * pull.dx),
      scaleY: side.dy == 0 ? 1 : stretch(box.height, side.dy * pull.dy),
      axis: axis,
    );
  }

  /// Turns [bounds] about its middle as far as a handle dragged from [from]
  /// to [to] goes around it. A selection already [turned] that far ends up
  /// turned a whole number of quarter turns when it's within [snap]
  /// radians of one, so pictures are easy to stand straight.
  factory SelectionTransform.rotate(
    Rect bounds,
    Offset from,
    Offset to, {
    double turned = 0,
    double snap = 0.07,
  }) {
    final center = bounds.center;
    if (from == center || to == center) {
      return SelectionTransform(origin: center);
    }
    final angle = (to - center).direction - (from - center).direction;
    const quarter = math.pi / 2;
    final total = turned + angle;
    final nearest = (total / quarter).roundToDouble() * quarter;
    return SelectionTransform(
      origin: center,
      rotation: (total - nearest).abs() <= snap ? nearest - turned : angle,
    );
  }

  final Offset origin;
  final Offset offset;
  final double scaleX;
  final double scaleY;

  /// How far the directions it scales along are turned clockwise, in
  /// radians.
  final double axis;

  /// How far it turns clockwise, in radians.
  final double rotation;

  /// Whether it changes the proportions.
  bool get stretches => scaleX != scaleY;

  bool get isIdentity =>
      offset == Offset.zero &&
      scaleX == 1 &&
      scaleY == 1 &&
      rotation % (2 * math.pi) == 0;

  Offset apply(Offset point) {
    var from = point - origin;
    if (stretches) {
      final along = turnedAbout(Offset.zero, from, -axis);
      from = turnedAbout(
        Offset.zero,
        Offset(along.dx * scaleX, along.dy * scaleY),
        axis,
      );
    } else {
      from *= scaleX;
    }
    return origin + turnedAbout(Offset.zero, from, rotation) + offset;
  }

  /// [rect] moved and resized. For transforms that don't turn.
  Rect applyToRect(Rect rect) =>
      Rect.fromPoints(apply(rect.topLeft), apply(rect.bottomRight));

  Stroke applyToStroke(Stroke stroke) => stroke.copyWith(
    width: stretches ? stroke.width : stroke.width * scaleX,
    points: List.unmodifiable([
      for (final point in stroke.points)
        if (apply(Offset(point.x, point.y)) case final moved)
          StrokePoint(
            x: moved.dx,
            y: moved.dy,
            pressure: point.pressure,
            tilt: point.tilt,
            orientation: point.orientation,
            time: point.time,
          ),
    ]),
  );

  /// [image] moved, resized and turned: its middle goes where the
  /// transform takes it, and it turns with the rest. Images stay
  /// rectangles, so one at an angle to a stretch gets as much wider and
  /// taller as its sides do.
  PageImage applyToImage(PageImage image) {
    final middle = apply(image.frame.center);
    final slant = image.rotation - axis;
    final cos = math.cos(slant);
    final sin = math.sin(slant);
    final width =
        image.width *
        (stretches ? Offset(scaleX * cos, scaleY * sin).distance : scaleX);
    final height =
        image.height *
        (stretches ? Offset(scaleX * sin, scaleY * cos).distance : scaleX);
    return image.copyWith(
      x: middle.dx - width / 2,
      y: middle.dy - height / 2,
      width: width,
      height: height,
      rotation: rotation == 0
          ? image.rotation
          : normalizedTurn(image.rotation + rotation),
    );
  }

  /// [text] moved, resized and turned like an image, but a stretch leaves
  /// its letters as big: it makes the lines longer or shorter, so they
  /// wrap elsewhere.
  PageText applyToText(PageText text) {
    final middle = apply(text.frame.center);
    final slant = text.rotation - axis;
    final width = math.max(
      text.width *
          (stretches
              ? Offset(
                  scaleX * math.cos(slant),
                  scaleY * math.sin(slant),
                ).distance
              : scaleX),
      text.fontSize,
    );
    final table = text.table;
    // A table has room to grow: its rows.
    final down = !stretches
        ? scaleX
        : table == null
        ? 1.0
        : Offset(scaleX * math.sin(slant), scaleY * math.cos(slant)).distance;
    final height = text.height * down;
    return fitted(
      text.copyWith(
        x: middle.dx - width / 2,
        y: middle.dy - height / 2,
        width: width,
        height: height,
        fontSize: stretches ? text.fontSize : text.fontSize * scaleX,
        rotation: rotation == 0
            ? text.rotation
            : normalizedTurn(text.rotation + rotation),
        table: table?.copyWith(rowHeight: table.rowHeight * down),
      ),
    );
  }
}

/// Where a selection's frame can be dragged to resize it: a corner, which
/// keeps its proportions, or the middle of a side, which stretches it.
enum SelectionHandle {
  topLeft(Offset(-1, -1)),
  top(Offset(0, -1)),
  topRight(Offset(1, -1)),
  right(Offset(1, 0)),
  bottomRight(Offset(1, 1)),
  bottom(Offset(0, 1)),
  bottomLeft(Offset(-1, 1)),
  left(Offset(-1, 0));

  const SelectionHandle(this.side);

  /// Which way it is from the middle: -1, 0 or 1 across and down.
  final Offset side;

  bool get isCorner => side.dx != 0 && side.dy != 0;

  /// Where a handle to [side] is on [box].
  static Offset on(Rect box, Offset side) =>
      box.center + Offset(side.dx * box.width / 2, side.dy * box.height / 2);
}
