import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../domain/models/tool_preferences.dart';
import '../../core/color_labels.dart';
import '../view_models/editor_view_model.dart';
import 'auto_text_sheet.dart';
import 'color_picker.dart';
import 'shape_picker.dart';

/// Names and icons for the tools.
extension EditorToolLabels on EditorTool {
  String get label => switch (this) {
    EditorTool.pen => 'Pen',
    EditorTool.pencil => 'Pencil',
    EditorTool.brush => 'Brush',
    EditorTool.highlighter => 'Highlighter',
    EditorTool.eraser => 'Eraser',
    EditorTool.tape => 'Tape',
    EditorTool.shapes => 'Shapes',
    EditorTool.lasso => 'Lasso',
    EditorTool.text => 'Text',
  };

  IconData get icon => switch (this) {
    EditorTool.pen => LucideIcons.penTool,
    EditorTool.pencil => LucideIcons.pencil,
    EditorTool.brush => LucideIcons.brush,
    EditorTool.highlighter => LucideIcons.highlighter,
    EditorTool.eraser => LucideIcons.eraser,
    EditorTool.tape => LucideIcons.bandage,
    EditorTool.shapes => LucideIcons.shapes,
    EditorTool.lasso => LucideIcons.lasso,
    EditorTool.text => LucideIcons.type,
  };
}

/// The hand, the tools, and the picked tool's color and size in one row,
/// along the top or bottom of tablets.
class WideToolBar extends StatelessWidget implements PreferredSizeWidget {
  const WideToolBar({super.key, required this.viewModel});

  final EditorViewModel viewModel;

  @override
  Size get preferredSize => const Size.fromHeight(toolBarThickness);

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
              for (final tool in EditorTool.values)
                ToolButton(viewModel: viewModel, tool: tool),
              if (viewModel.toolColor != null) ...[
                const SizedBox(width: 8),
                ToolColorButton(viewModel: viewModel),
              ],
              if (viewModel.tool.hasSize) ...[
                const SizedBox(width: 16),
                SizedBox(
                  width: 200,
                  child: ToolSizeSlider(viewModel: viewModel),
                ),
              ],
              if (viewModel.tool == EditorTool.shapes) ...[
                const SizedBox(width: 8),
                ShapePicker(viewModel: viewModel),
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

/// How high tool bars along the top and bottom are, and how wide those
/// along the sides.
const toolBarThickness = 56.0;

/// The hand, the tools and the picked tool's color, for phones, for the
/// sides of the screen, and for floating. There's no room for more, so
/// tapping the picked tool again opens its options. The buttons share the
/// length of the bar, so every one fits on narrow phones too; where even
/// that is too long, such as beside the pages of a phone on its side, the
/// bar scrolls.
class CompactToolBar extends StatelessWidget implements PreferredSizeWidget {
  const CompactToolBar({
    super.key,
    required this.viewModel,
    this.axis = Axis.horizontal,
    this.optionsButton = false,
    this.handle,
  });

  final EditorViewModel viewModel;
  final Axis axis;

  /// Whether to show a button for the picked tool's options too, where
  /// there's room for one.
  final bool optionsButton;

  /// What the bar is dragged by, if it floats.
  final Widget? handle;

  static const _minButton = 30.0;
  static const _maxButton = 48.0;
  static const _divider = 7.0;
  static const _handle = 24.0;
  static const _padding = 4.0;

  @override
  Size get preferredSize => const Size.fromHeight(toolBarThickness);

  @override
  Widget build(BuildContext context) {
    final vertical = axis == Axis.vertical;
    final buttons = [
      for (final tool in EditorTool.values)
        ToolButton(
          viewModel: viewModel,
          tool: tool,
          onShowOptions: () => _showToolOptions(context, viewModel),
        ),
      // Kept free for tools without a color or options, so the buttons
      // stay put.
      Center(child: ToolColorButton(viewModel: viewModel)),
      if (optionsButton)
        _hasOptions(viewModel)
            ? IconButton(
                tooltip: '${viewModel.tool.label} options',
                padding: EdgeInsets.zero,
                icon: const Icon(LucideIcons.slidersHorizontal),
                onPressed: () => _showToolOptions(context, viewModel),
              )
            : const SizedBox.shrink(),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        final room =
            (vertical ? constraints.maxHeight : constraints.maxWidth) -
            2 * _padding -
            _divider -
            (handle == null ? 0 : _handle);
        final length = (room / (buttons.length + 1)).clamp(
          _minButton,
          _maxButton,
        );
        Widget slot(Widget child) => SizedBox(
          width: vertical ? _maxButton : length,
          height: vertical ? length : _maxButton,
          child: child,
        );
        return Padding(
          padding: const EdgeInsets.all(_padding),
          child: Flex(
            direction: axis,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (handle case final handle?)
                SizedBox(
                  width: vertical ? _maxButton : _handle,
                  height: vertical ? _handle : _maxButton,
                  child: handle,
                ),
              Flexible(
                child: SingleChildScrollView(
                  scrollDirection: axis,
                  child: Flex(
                    direction: axis,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      slot(HandButton(viewModel: viewModel)),
                      vertical
                          ? const SizedBox(
                              width: 24,
                              child: Divider(height: _divider),
                            )
                          : const SizedBox(
                              height: 24,
                              child: VerticalDivider(width: _divider),
                            ),
                      ...buttons.map(slot),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

bool _hasOptions(EditorViewModel viewModel) =>
    viewModel.tool.hasSize || _extraOptions(viewModel).isNotEmpty;

Future<void> _showToolOptions(
  BuildContext context,
  EditorViewModel viewModel,
) async {
  if (!_hasOptions(viewModel)) return;
  await showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    useSafeArea: true,
    // The sheet is outside the editor's provider, so it listens to the
    // view model directly.
    builder: (context) => ListenableBuilder(
      listenable: viewModel,
      builder: (context, _) => SafeArea(
        child: SingleChildScrollView(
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
              if (viewModel.tool == EditorTool.shapes)
                ShapeGrid(viewModel: viewModel),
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

/// Picks [tool]. Tapping it again while it's picked calls [onShowOptions].
class ToolButton extends StatelessWidget {
  const ToolButton({
    super.key,
    required this.viewModel,
    required this.tool,
    this.onShowOptions,
  });

  final EditorViewModel viewModel;
  final EditorTool tool;
  final VoidCallback? onShowOptions;

  @override
  Widget build(BuildContext context) {
    final picked = !viewModel.handPicked && tool == viewModel.tool;
    return _ToolBarButton(
      label: tool.label,
      icon: tool.icon,
      // So nobody is surprised when a drawing turns into letters.
      makesText: viewModel.textPreferences.auto && _writes(tool),
      picked: picked,
      onPressed: () {
        if (picked) {
          onShowOptions?.call();
        } else {
          viewModel.setTool(tool);
        }
      },
    );
  }
}

bool _writes(EditorTool tool) => switch (tool) {
  EditorTool.pen || EditorTool.pencil || EditorTool.brush => true,
  _ => false,
};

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
      icon: LucideIcons.hand,
      picked: !draws,
      onPressed: () => viewModel.setDrawWithFinger(!draws),
    );
  }
}

/// A button with a filled background while it's picked.
class _ToolBarButton extends StatelessWidget {
  const _ToolBarButton({
    required this.label,
    required this.icon,
    required this.picked,
    required this.onPressed,
    this.makesText = false,
  });

  final String label;
  final IconData icon;
  final bool picked;

  /// Whether it's marked as turning writing into text.
  final bool makesText;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return IconButton(
      tooltip: label,
      isSelected: picked,
      icon: Badge(
        isLabelVisible: makesText,
        backgroundColor: colors.primary,
        textColor: colors.onPrimary,
        label: const ExcludeSemantics(child: Text('T')),
        child: Icon(icon),
      ),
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
      EditorTool.tape => [
        StraightLinesChip(viewModel: viewModel),
        AllTapeButton(viewModel: viewModel),
      ],
      EditorTool.pen || EditorTool.pencil || EditorTool.brush => [
        AutoTextChip(viewModel: viewModel),
        StraightLinesChip(viewModel: viewModel),
      ],
      final tool when tool.drawsFreely => [
        StraightLinesChip(viewModel: viewModel),
      ],
      _ => const [],
    };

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

/// Shows what's under all the tape at once, or covers it all again.
class AllTapeButton extends StatelessWidget {
  const AllTapeButton({super.key, required this.viewModel});

  final EditorViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final covers = viewModel.anyTapeShownThrough;
    return TextButton.icon(
      icon: Icon(covers ? LucideIcons.eyeOff : LucideIcons.eye),
      label: Text(covers ? 'Cover all tape' : 'Show under all tape'),
      onPressed: viewModel.hasTape
          ? () => viewModel.showThroughAllTape(!covers)
          : null,
    );
  }
}

/// Switches on and off that writing turns into text by itself. If its
/// language must be downloaded first, the settings open to do that.
class AutoTextChip extends StatelessWidget {
  const AutoTextChip({super.key, required this.viewModel});

  final EditorViewModel viewModel;

  @override
  Widget build(BuildContext context) => FilterChip(
    label: const Text('Writing to text'),
    selected: viewModel.textPreferences.auto,
    onSelected: (value) async {
      viewModel.setAutoText(value);
      if (!value) return;
      final ready = await viewModel.canReadHandwriting();
      if (!ready && context.mounted) {
        await showAutoTextSheet(context, viewModel);
      }
    },
  );
}

/// Switches the picked tool between drawing freely and drawing only
/// straight lines.
class StraightLinesChip extends StatelessWidget {
  const StraightLinesChip({super.key, required this.viewModel});

  final EditorViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final tool = viewModel.tool;
    return FilterChip(
      label: const Text('Straight lines'),
      selected: viewModel.drawsStraight(tool),
      onSelected: (value) => viewModel.setDrawsStraight(tool, value),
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
