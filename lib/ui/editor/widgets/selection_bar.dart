import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../../../domain/models/color_palettes.dart';
import '../../core/color_labels.dart';
import '../view_models/editor_view_model.dart';
import 'color_picker.dart';

/// Actions for the selected ink and images, floating over the page: a few
/// colors to change the ink to and the color picker for any other, when
/// ink is selected, then delete and deselect.
class SelectionBar extends StatelessWidget {
  const SelectionBar({super.key, required this.viewModel});

  final EditorViewModel viewModel;

  /// How many colors the bar offers before "More colors".
  static const quickColorCount = 5;

  /// Recent colors first, then the Material palette's.
  List<int> get _quickColors => {
    ...viewModel.recentColors,
    for (final named in colorPalettes.first.colors) named.value,
  }.take(quickColorCount).toList();

  Future<void> _pickColor(BuildContext context) async {
    final picked = await showColorPicker(
      context,
      viewModel: viewModel,
      initial: viewModel.selectionColor ?? _quickColors.first,
    );
    if (picked != null) viewModel.recolorSelection(picked);
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Material(
      elevation: 3,
      color: colors.surfaceContainer,
      borderRadius: BorderRadius.circular(28),
      clipBehavior: Clip.antiAlias,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (viewModel.selectionHasInk) ...[
              for (final color in _quickColors)
                IconButton(
                  tooltip: colorName(color),
                  visualDensity: VisualDensity.compact,
                  onPressed: () => viewModel.recolorSelection(color),
                  icon: Container(
                    width: 24,
                    height: 24,
                    decoration: BoxDecoration(
                      color: Color(color),
                      shape: BoxShape.circle,
                      border: Border.all(color: colors.outlineVariant),
                    ),
                  ),
                ),
              IconButton(
                tooltip: 'More colors',
                icon: const Icon(Symbols.palette),
                onPressed: () => _pickColor(context),
              ),
              const SizedBox(height: 24, child: VerticalDivider(width: 16)),
            ],
            IconButton(
              tooltip: 'Delete',
              icon: const Icon(Symbols.delete),
              onPressed: viewModel.deleteSelection,
            ),
            IconButton(
              tooltip: 'Deselect',
              icon: const Icon(Symbols.deselect),
              onPressed: viewModel.clearSelection,
            ),
          ],
        ),
      ),
    );
  }
}
