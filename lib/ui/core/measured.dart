import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Tells [onSize] how big [child] is, once it's laid out and whenever that
/// changes, after the frame it changes in.
class Measured extends SingleChildRenderObjectWidget {
  const Measured({super.key, required this.onSize, required super.child});

  final ValueChanged<Size> onSize;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderMeasured(onSize);

  @override
  void updateRenderObject(
    BuildContext context,
    covariant RenderObject renderObject,
  ) => (renderObject as _RenderMeasured).onSize = onSize;
}

class _RenderMeasured extends RenderProxyBox {
  _RenderMeasured(this.onSize);

  ValueChanged<Size> onSize;
  Size? _told;

  @override
  void performLayout() {
    super.performLayout();
    if (size == _told) return;
    final measured = _told = size;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (attached && measured == _told) onSize(measured);
    });
  }
}
