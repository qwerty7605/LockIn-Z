import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../domain/models/tool_bar_preferences.dart';
import '../../../domain/models/tool_bars.dart';
import '../view_models/editor_view_model.dart';
import 'tool_bar.dart';

/// The tools floating over the pages. Dragging the handle moves them
/// anywhere, and tapping it turns them between standing and lying.
class FloatingToolBar extends StatefulWidget {
  const FloatingToolBar({
    super.key,
    required this.viewModel,
    required this.which,
    required this.actions,
  });

  final EditorViewModel viewModel;
  final WhichToolBar which;
  final ToolBarActions actions;

  @override
  State<FloatingToolBar> createState() => _FloatingToolBarState();
}

class _FloatingToolBarState extends State<FloatingToolBar> {
  final _bar = GlobalKey();

  /// Where the bar is being dragged to, while it is, as a part of the room
  /// it has. Can be past the edges, so the bar waits there for the finger
  /// to come back.
  Offset? _dragged;

  ToolBarPreferences get _toolBar => widget.viewModel.toolBars.at(widget.which);

  Offset get _saved => Offset(_toolBar.x, _toolBar.y);

  void _drag(Offset delta) {
    final area = (context.findRenderObject()! as RenderBox).size;
    final bar = (_bar.currentContext!.findRenderObject()! as RenderBox).size;
    final room = area - bar as Offset;
    final from = _dragged ?? _saved;
    setState(() {
      _dragged = Offset(
        room.dx > 0 ? from.dx + delta.dx / room.dx : from.dx,
        room.dy > 0 ? from.dy + delta.dy / room.dy : from.dy,
      );
    });
  }

  void _drop() {
    final dragged = _dragged;
    if (dragged == null) return;
    widget.viewModel.setToolBar(
      widget.which,
      _toolBar.copyWith(x: dragged.dx, y: dragged.dy),
    );
    setState(() => _dragged = null);
  }

  @override
  Widget build(BuildContext context) {
    final viewModel = widget.viewModel;
    final vertical = _toolBar.vertical;
    final label = switch (widget.which) {
      WhichToolBar.first => 'Move toolbar',
      WhichToolBar.second => 'Move the second toolbar',
    };
    final at = _dragged ?? _saved;
    final colors = Theme.of(context).colorScheme;
    return Align(
      alignment: Alignment(
        at.dx.clamp(0.0, 1.0) * 2 - 1,
        at.dy.clamp(0.0, 1.0) * 2 - 1,
      ),
      child: Padding(
        key: _bar,
        padding: const EdgeInsets.all(4),
        child: Material(
          elevation: 3,
          color: colors.surfaceContainer,
          borderRadius: BorderRadius.circular(28),
          clipBehavior: Clip.antiAlias,
          child: CompactToolBar(
            viewModel: viewModel,
            which: widget.which,
            actions: widget.actions,
            axis: vertical ? Axis.vertical : Axis.horizontal,
            handle: Tooltip(
              message: label,
              child: Semantics(
                container: true,
                button: true,
                label: label,
                hint: 'Tap to turn it',
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => viewModel.setToolBar(
                    widget.which,
                    _toolBar.copyWith(vertical: !vertical),
                  ),
                  onPanUpdate: (details) => _drag(details.delta),
                  onPanEnd: (_) => _drop(),
                  onPanCancel: _drop,
                  child: Center(
                    child: Icon(
                      vertical
                          ? LucideIcons.gripHorizontal
                          : LucideIcons.gripVertical,
                      size: 22,
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
