import 'dart:ui';

import '../../../domain/models/page_image.dart';
import '../../../domain/models/page_item.dart';
import '../../../domain/models/page_text.dart';
import '../../../domain/models/stroke.dart';
import 'page_image_frame.dart';

/// The ids of the [strokes] that a lasso through [lasso] encloses: those
/// with at least half their points inside it. The lasso closes itself from
/// its last point back to its first.
Set<String> strokesInLasso(Iterable<Stroke> strokes, List<Offset> lasso) {
  if (lasso.length < 3) return const {};
  final area = _boundsOf(lasso);
  return {
    for (final stroke in strokes)
      if (_enclosed(stroke, lasso, area)) stroke.id,
  };
}

/// The ids of the [images] that a lasso through [lasso] encloses: those
/// with at least half of their area inside it, judged by spots spread
/// evenly over each.
Set<String> imagesInLasso(Iterable<PageImage> images, List<Offset> lasso) {
  if (lasso.length < 3) return const {};
  final area = _boundsOf(lasso);
  return {
    for (final image in images)
      if (_itemEnclosed(image, lasso, area)) image.id,
  };
}

/// The ids of the [texts] that a lasso through [lasso] encloses, judged
/// like images.
Set<String> textsInLasso(Iterable<PageText> texts, List<Offset> lasso) {
  if (lasso.length < 3) return const {};
  final area = _boundsOf(lasso);
  return {
    for (final text in texts)
      if (_itemEnclosed(text, lasso, area)) text.id,
  };
}

/// Spots across an item's width and down its height, to judge how much
/// of it a lasso encloses.
const _itemSpots = 5;

bool _itemEnclosed(PageItem item, List<Offset> lasso, Rect area) {
  var inside = 0;
  for (var row = 0; row < _itemSpots; row++) {
    for (var column = 0; column < _itemSpots; column++) {
      final spot = item.pointAt(
        (column + 0.5) / _itemSpots,
        (row + 0.5) / _itemSpots,
      );
      if (area.contains(spot) && _contains(lasso, spot)) inside++;
    }
  }
  return inside * 2 >= _itemSpots * _itemSpots;
}

bool _enclosed(Stroke stroke, List<Offset> lasso, Rect area) {
  final points = stroke.points;
  if (points.isEmpty) return false;
  var inside = 0;
  for (final point in points) {
    final offset = Offset(point.x, point.y);
    if (area.contains(offset) && _contains(lasso, offset)) inside++;
  }
  return inside * 2 >= points.length;
}

/// Whether [point] is inside [polygon], by the even-odd rule.
bool _contains(List<Offset> polygon, Offset point) {
  var inside = false;
  for (var i = 0, j = polygon.length - 1; i < polygon.length; j = i++) {
    final a = polygon[i];
    final b = polygon[j];
    if ((a.dy > point.dy) != (b.dy > point.dy) &&
        point.dx < (b.dx - a.dx) * (point.dy - a.dy) / (b.dy - a.dy) + a.dx) {
      inside = !inside;
    }
  }
  return inside;
}

Rect _boundsOf(List<Offset> points) {
  var left = points.first.dx, right = left;
  var top = points.first.dy, bottom = top;
  for (final point in points.skip(1)) {
    if (point.dx < left) left = point.dx;
    if (point.dx > right) right = point.dx;
    if (point.dy < top) top = point.dy;
    if (point.dy > bottom) bottom = point.dy;
  }
  return Rect.fromLTRB(left, top, right, bottom);
}
