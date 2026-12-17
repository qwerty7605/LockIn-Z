import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../../../domain/models/tool_preferences.dart';
import '../../core/color_labels.dart';
import '../view_models/editor_view_model.dart';
import 'color_picker.dart';

/// Names and icons for the tools.
extension EditorToolLabels on EditorTool {
  String get label => switch (this) {
    EditorTool.pen => 'Pen',
    EditorTool.pencil => 'Pencil',
    EditorTool.brush => 'Brush',
    EditorTool.highlighter => 'Highlighter',
    EditorTool.eraser => 'Eraser',
    EditorTool.shapes => 'Shapes',
    EditorTool.lasso => 'Lasso',
  };

  IconData get icon => switch (this) {
    EditorTool.pen => Symbols.ink_pen,
    EditorTool.pencil => Symbols.edit,
    EditorTool.brush => Symbols.brush,
    EditorTool.highlighter => Symbols.ink_highlighter,
    EditorTool.eraser => Symbols.ink_eraser,
    EditorTool.shapes => Symbols.shapes,
    EditorTool.lasso => Symbols.lasso_select,
  };
}

/// The hand, the tools, and the picked tool's color and size in one row,
/// under the app bar on tablets.
class TabletToolBar extends StatelessWidget implements PreferredSizeWidget {
  const TabletToolBar({super.key, required this.viewModel});

  final EditorViewModel viewModel;

  @override
  Size get preferredSize => const Size.fromHeight(56);

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: preferredSize.height,
      child: Center(
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              HandButton(viewModel: viewModel),
              const SizedBox(height: 24, child: VerticalDivider(width: 17)),
              ToolPicker(viewModel: viewModel),
              if (viewModel.toolColor != null) ...[
                const SizedBox(width: 8),
                ToolColorButton(viewModel: viewModel),
              ],
              if (viewModel.tool.hasSize) ...[
                const SizedBox(width: 16),
                SizedBox(
                  width: 260,
                  child: ToolSizeSlider(viewModel: viewModel),
                ),
              ],
              for (final option in _extraOptions(viewModel)) ...[
                const SizedBox(width: 8),
                option,
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// The hand, the tools and the picked tool's color along the bottom of
/// phones, where thumbs reach. Phones have no room for more, so tapping the
/// picked tool again opens its options. The buttons share the width, so
/// every one fits on narrow phones too.
class PhoneToolBar extends StatelessWidget {
  const PhoneToolBar({super.key, required this.viewModel});

  final EditorViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    return BottomAppBar(
      height: 64,
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Flexible(child: HandButton(viewModel: viewModel)),
          const SizedBox(height: 24, child: VerticalDivider(width: 7)),
          Flexible(
            flex: EditorTool.values.length,
            child: ToolPicker(
              viewModel: viewModel,
              onShowOptions: () => _showToolOptions(context),
            ),
          ),
          // Kept free for tools without a color, so the buttons stay put.
          Flexible(
            child: SizedBox(
              width: 48,
              child: Center(child: ToolColorButton(viewModel: viewModel)),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _showToolOptions(BuildContext context) async {
    if (!viewModel.tool.hasSize && _extraOptions(viewModel).isEmpty) return;
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      // The sheet is outside the editor's provider, so it listens to the
      // view model directly.
      builder: (context) => ListenableBuilder(
        listenable: viewModel,
        builder: (context, _) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  viewModel.tool.label,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                if (viewModel.tool.hasSize) ...[
                  const SizedBox(height: 8),
                  ToolSizeSlider(viewModel: viewModel),
                ],
                for (final option in _extraOptions(viewModel)) ...[
                  const SizedBox(height: 8),
                  option,
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A button for each tool. Tapping the picked tool again calls
/// [onShowOptions].
class ToolPicker extends StatelessWidget {
  const ToolPicker({super.key, required this.viewModel, this.onShowOptions});

  final EditorViewModel viewModel;
  final VoidCallback? onShowOptions;

  @override
  Widget build(BuildContext context) {
    final picked = viewModel.handPicked ? null : viewModel.tool;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final tool in EditorTool.values)
          Flexible(
            child: _ToolBarButton(
              label: tool.label,
              icon: tool.icon,
              picked: tool == picked,
              onPressed: () {
                if (tool == picked) {
                  onShowOptions?.call();
                } else {
                  viewModel.setTool(tool);
                }
              },
            ),
          ),
      ],
    );
  }
}

/// Switches one finger between drawing and scrolling. It's picked together
/// with a tool once there's a pen to use that tool, and instead of one until
/// then.
class HandButton extends StatelessWidget {
  const HandButton({super.key, required this.viewModel});

  final EditorViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final draws = viewModel.drawWithFinger;
    return _ToolBarButton(
      label: 'Scroll with finger',
      icon: Symbols.pan_tool,
      picked: !draws,
      onPressed: () => viewModel.setDrawWithFinger(!draws),
    );
  }
}

/// A button that's filled in while it's picked.
class _ToolBarButton extends StatelessWidget {
  const _ToolBarButton({
    required this.label,
    required this.icon,
    required this.picked,
    required this.onPressed,
  });

  final String label;
  final IconData icon;
  final bool picked;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return IconButton(
      tooltip: label,
      isSelected: picked,
      icon: Icon(icon),
      selectedIcon: Icon(icon, fill: 1),
      // Leaves the icon its room where buttons are narrow.
      padding: EdgeInsets.zero,
      style: ButtonStyle(
        backgroundColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? colors.secondaryContainer
              : null,
        ),
        foregroundColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? colors.onSecondaryContainer
              : colors.onSurfaceVariant,
        ),
      ),
      onPressed: onPressed,
    );
  }
}

/// Shows the picked tool's color, and opens the color picker to change it.
class ToolColorButton extends StatelessWidget {
  const ToolColorButton({super.key, required this.viewModel});

  final EditorViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final color = viewModel.toolColor;
    if (color == null) return const SizedBox.shrink();
    return Semantics(
      value: colorName(color),
      child: IconButton(
        tooltip: 'Color',
        padding: EdgeInsets.zero,
        icon: Container(
          width: 26,
          height: 26,
          decoration: BoxDecoration(
            color: Color(color),
            shape: BoxShape.circle,
            border: Border.all(
              color: Theme.of(context).colorScheme.outline,
              width: 1.5,
            ),
          ),
        ),
        onPressed: () async {
          final picked = await showColorPicker(
            context,
            viewModel: viewModel,
            initial: color,
          );
          if (picked != null) viewModel.setToolColor(picked);
        },
      ),
    );
  }
}

/// Options only some tools have, shown after the size.
List<Widget> _extraOptions(EditorViewModel viewModel) =>
    switch (viewModel.tool) {
      EditorTool.eraser => [EraseWholeStrokesChip(viewModel: viewModel)],
      EditorTool.shapes => [ShapePicker(viewModel: viewModel)],
      _ => const [],
    };

/// Names and icons for the shapes.
extension ShapeKindLabels on ShapeKind {
  String get label => switch (this) {
    ShapeKind.line => 'Line',
    ShapeKind.arrow => 'Arrow',
    ShapeKind.rectangle => 'Rectangle',
    ShapeKind.ellipse => 'Ellipse',
  };

  IconData get icon => switch (this) {
    ShapeKind.line => Symbols.horizontal_rule,
    ShapeKind.arrow => Symbols.arrow_right_alt,
    ShapeKind.rectangle => Symbols.rectangle,
    ShapeKind.ellipse => Symbols.circle,
  };
}

/// Picks the shape the shapes tool draws.
class ShapePicker extends StatelessWidget {
  const ShapePicker({super.key, required this.viewModel});

  final EditorViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    return SegmentedButton<ShapeKind>(
      showSelectedIcon: false,
      segments: [
        for (final kind in ShapeKind.values)
          ButtonSegment(
            value: kind,
            icon: Icon(kind.icon),
            tooltip: kind.label,
          ),
      ],
      selected: {viewModel.shape},
      onSelectionChanged: (selection) => viewModel.setShape(selection.single),
    );
  }
}

/// Switches the eraser between removing whole strokes and only the parts
/// it passes over.
class EraseWholeStrokesChip extends StatelessWidget {
  const EraseWholeStrokesChip({super.key, required this.viewModel});

  final EditorViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    return FilterChip(
      label: const Text('Erase whole strokes'),
      selected: viewModel.eraseWholeStrokes,
      onSelected: viewModel.setEraseWholeStrokes,
    );
  }
}

/// A slider for the picked tool's size, beside a preview on white paper.
class ToolSizeSlider extends StatelessWidget {
  const ToolSizeSlider({super.key, required this.viewModel});

  final EditorViewModel viewModel;

  /// Sizes go up in half points.
  static const _step = 0.5;

  @override
  Widget build(BuildContext context) {
    final tool = viewModel.tool;
    final size = viewModel.toolSize;
    return Row(
      children: [
        _SizePreview(tool: tool, size: size, color: viewModel.toolColor),
        Expanded(
          child: Slider(
            value: size,
            min: tool.minSize,
            max: tool.maxSize,
            divisions: ((tool.maxSize - tool.minSize) / _step).round(),
            label: _formatSize(size),
            semanticFormatterCallback: (value) =>
                '${tool.label} size ${_formatSize(value)}',
            onChanged: viewModel.setToolSize,
          ),
        ),
      ],
    );
  }

  static String _formatSize(double size) => size == size.roundToDouble()
      ? size.toStringAsFixed(0)
      : size.toStringAsFixed(1);
}

class _SizePreview extends StatelessWidget {
  const _SizePreview({
    required this.tool,
    required this.size,
    required this.color,
  });

  final EditorTool tool;
  final double size;
  final int? color;

  @override
  Widget build(BuildContext context) {
    final diameter = (size * 1.5).clamp(3.0, 32.0);
    final color = this.color;
    final ink = Color(color ?? 0x99000000);
    return Container(
      width: 40,
      height: 40,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        // White like the page, so dark ink shows in dark mode too.
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
      ),
      child: Container(
        width: diameter,
        height: diameter,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: switch (tool) {
            _ when color == null => null,
            EditorTool.highlighter => ink.withValues(alpha: ink.a * 0.4),
            _ => ink,
          },
          border: color == null ? Border.all(color: ink, width: 1.5) : null,
        ),
      ),
    );
  }
}
