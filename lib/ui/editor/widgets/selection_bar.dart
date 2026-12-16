import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../view_models/editor_view_model.dart';

/// Colors selected ink can be changed to, as 32-bit ARGB.
// TODO(colors): use the palettes and color picker from Part 1 step 6.
const selectionColors = <(String, int)>[
  ('Black', 0xFF1B1B1F),
  ('Gray', 0xFF757575),
  ('Red', 0xFFD32F2F),
  ('Orange', 0xFFF57C00),
  ('Yellow', 0xFFFBC02D),
  ('Green', 0xFF388E3C),
  ('Blue', 0xFF1976D2),
  ('Purple', 0xFF7B1FA2),
];

/// Actions for ink selected with the lasso, floating over the page.
class SelectionBar extends StatelessWidget {
  const SelectionBar({super.key, required this.viewModel});

  final EditorViewModel viewModel;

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
            for (final (name, color) in selectionColors)
              IconButton(
                tooltip: name,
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
            const SizedBox(height: 24, child: VerticalDivider(width: 16)),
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
