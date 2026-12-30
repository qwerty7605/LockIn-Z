import 'package:material_ui/material_ui.dart';

import '../../core/edge_scroller.dart';
import '../view_models/page_ink.dart';
import '../view_models/zoom_box_view_model.dart';

/// The frame around the part of the page that the zoom box shows. Dragging
/// it moves the box, also onto another page: near the top or bottom of the
/// view, the pages scroll.
class ZoomFrameOnPage extends StatefulWidget {
  const ZoomFrameOnPage({
    super.key,
    required this.zoomBox,
    required this.view,
    required this.pageRect,
    required this.pageAt,
    required this.scrollBy,
  });

  final ZoomBoxViewModel zoomBox;

  /// How big the view of the pages is.
  final Size view;

  /// Where the page at an index is in the view, if it's laid out.
  final Rect? Function(int index) pageRect;

  /// The page under a place on the screen, or else the one the box is on,
  /// and where on it that is, in points.
  final (PageInk, Offset)? Function(Offset globalPosition) pageAt;

  /// Scrolls the pages down by a distance, or up when it's less than 0.
  final ValueChanged<double> scrollBy;

  @override
  State<ZoomFrameOnPage> createState() => _ZoomFrameOnPageState();
}

class _ZoomFrameOnPageState extends State<ZoomFrameOnPage>
    with SingleTickerProviderStateMixin {
  /// How far around the frame a touch still holds it.
  static const _reach = 14.0;

  late final _scroller = EdgeScroller(this);

  int? _pointer;

  /// Where on the frame it's held, in points from its corner, and where on
  /// the screen the finger that holds it is.
  Offset _held = Offset.zero;
  Offset _finger = Offset.zero;

  void _onPointerDown(PointerDownEvent event) {
    final (at, frame) = (widget.pageAt(event.position), widget.zoomBox.frame);
    if (_pointer != null || at == null || frame == null) return;
    _pointer = event.pointer;
    _held = at.$2 - frame.at;
    widget.zoomBox.isHeld = true;
  }

  void _onPointerMove(PointerMoveEvent event) {
    if (event.pointer != _pointer) return;
    _finger = event.position;
    _follow();
    if (context.findRenderObject() case final RenderBox view) {
      _scroller.followIn(view, _finger, (by) {
        widget.scrollBy(by);
        _follow();
      });
    }
  }

  /// Puts the frame where the finger is, or at the edge of the view when
  /// it's past that.
  void _follow() {
    final view = context.findRenderObject();
    if (view is! RenderBox || !view.hasSize) return;
    final finger = view.globalToLocal(_finger);
    final inView = Offset(finger.dx, finger.dy.clamp(0, view.size.height));
    if (widget.pageAt(view.localToGlobal(inView))
        case (final page, final at)?) {
      widget.zoomBox.place(page, at - _held);
    }
  }

  void _onPointerGone(PointerEvent event) {
    if (event.pointer != _pointer) return;
    _pointer = null;
    _scroller.stop();
    widget.zoomBox.letGo();
  }

  @override
  void dispose() {
    _scroller.dispose();
    widget.zoomBox.isHeld = false;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return ListenableBuilder(
      listenable: widget.zoomBox,
      builder: (context, _) {
        final zoomBox = widget.zoomBox;
        final frame = zoomBox.frame;
        final page = widget.pageRect(zoomBox.pageIndex);
        if (frame == null || page == null) return const SizedBox.shrink();
        final share = frame.share;
        final rect = Rect.fromLTWH(
          page.left + share.left * page.width,
          page.top + share.top * page.height,
          share.width * page.width,
          share.height * page.height,
        );
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            zoomBox.setInView(
              (Offset.zero & widget.view).contains(rect.center),
            );
          }
        });
        return Stack(
          children: [
            Positioned.fromRect(
              rect: rect.inflate(_reach),
              child: Listener(
                behavior: HitTestBehavior.opaque,
                onPointerDown: _onPointerDown,
                onPointerMove: _onPointerMove,
                onPointerUp: _onPointerGone,
                onPointerCancel: _onPointerGone,
                child: Semantics(
                  label: 'What the zoom window shows. Drag to move it.',
                  child: Padding(
                    padding: const EdgeInsets.all(_reach - 3),
                    // A light line around it shows on dark paper too.
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        border: Border.all(color: const Color(0xCCFFFFFF)),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(1),
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: colors.primary.withValues(alpha: 0.06),
                            border: Border.all(color: colors.primary, width: 2),
                            borderRadius: BorderRadius.circular(3),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
