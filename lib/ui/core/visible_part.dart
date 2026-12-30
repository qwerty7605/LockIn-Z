import 'package:flutter/rendering.dart';

/// The part of [box] that's on screen, in its own coordinates: what neither
/// the screen nor anything around it cuts off, such as a panel beside the
/// pages. Empty when it's all out of view.
Rect visiblePartOf(RenderBox box) {
  // On the way up, where the box is in what's around it, and what's still
  // in view there.
  final toHere = Matrix4.identity();
  var visible = Offset.zero & box.size;
  RenderObject child = box;
  for (var parent = child.parent; parent != null; parent = child.parent) {
    if (parent is RenderView) {
      visible = visible.intersect(Offset.zero & parent.size);
      break;
    }
    final step = Matrix4.identity();
    parent.applyPaintTransform(child, step);
    visible = MatrixUtils.transformRect(step, visible);
    toHere.setFrom(step.multiplied(toHere));
    if (parent.describeApproximatePaintClip(child) case final clip?) {
      visible = visible.intersect(clip);
    }
    child = parent;
  }
  final back = Matrix4.tryInvert(toHere);
  if (back == null || visible.width <= 0 || visible.height <= 0) {
    return Rect.zero;
  }
  return MatrixUtils.transformRect(back, visible);
}
