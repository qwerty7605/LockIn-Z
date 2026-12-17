import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../domain/models/color_palettes.dart';
import '../../core/color_labels.dart';
import '../../crop/widgets/crop_screen.dart';
import '../view_models/editor_view_model.dart';
import 'color_picker.dart';

/// Actions for the selected ink and images, floating over the page: a few
/// colors to change the ink to and the color picker for any other, when
/// ink is selected, cropping when one image is, then saving as a sticker,
/// delete and deselect.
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

  Future<void> _crop(BuildContext context) async {
    final image = viewModel.selectedImage;
    if (image == null) return;
    final crop = await showCropScreen(
      context,
      crop: image.crop,
      loadPicture: () => viewModel.loadPicture(image.fileId),
    );
    if (crop != null) viewModel.cropImage(image.id, crop);
  }

  Future<void> _saveSticker(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await viewModel.saveSticker();
    } catch (error, stackTrace) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stackTrace,
          library: 'editor',
        ),
      );
      messenger.showSnackBar(
        const SnackBar(content: Text("Couldn't save the sticker.")),
      );
      return;
    }
    messenger.showSnackBar(
      const SnackBar(
        content: Text('Saved to your stickers. Find them in the menu.'),
      ),
    );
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
            if (viewModel.selectionHasColor) ...[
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
                icon: const Icon(LucideIcons.palette),
                onPressed: () => _pickColor(context),
              ),
              const SizedBox(height: 24, child: VerticalDivider(width: 16)),
            ],
            IconButton(
              tooltip: 'Turn right',
              icon: const Icon(LucideIcons.rotateCwSquare),
              onPressed: viewModel.turnSelection,
            ),
            if (viewModel.selectedImage != null)
              IconButton(
                tooltip: 'Crop',
                icon: const Icon(LucideIcons.crop),
                onPressed: () => _crop(context),
              ),
            if (viewModel.canSaveSticker)
              IconButton(
                tooltip: 'Save as sticker',
                icon: const Icon(LucideIcons.sticker),
                onPressed: () => _saveSticker(context),
              ),
            IconButton(
              tooltip: 'Delete',
              icon: const Icon(LucideIcons.trash2),
              onPressed: viewModel.deleteSelection,
            ),
            IconButton(
              tooltip: 'Deselect',
              icon: const Icon(LucideIcons.x),
              onPressed: viewModel.clearSelection,
            ),
          ],
        ),
      ),
    );
  }
}
