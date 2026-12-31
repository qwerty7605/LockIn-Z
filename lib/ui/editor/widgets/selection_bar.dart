import 'dart:math' show Point;

import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../domain/models/color_palettes.dart';
import '../../../domain/models/page_image.dart';
import '../../../domain/models/photo_corners.dart';
import '../../core/color_labels.dart';
import '../../core/side_scroll.dart';
import '../../crop/widgets/crop_screen.dart';
import '../../fonts/widgets/font_sheet.dart';
import '../../straighten/widgets/straighten_screen.dart';
import '../view_models/editor_view_model.dart';
import 'color_picker.dart';
import 'convert_sheet.dart';
import 'link_picker.dart';
import 'named_button.dart';
import 'table_editor.dart';
import 'note_editor.dart';
import 'text_editor_dialog.dart';

/// Copies what's selected in [viewModel], or cuts it if [cut], and says so
/// if it can't. The bar for pasting then takes the selection bar's place.
Future<void> copySelection(
  BuildContext context,
  EditorViewModel viewModel, {
  bool cut = false,
}) async {
  final messenger = ScaffoldMessenger.of(context);
  try {
    await (cut ? viewModel.cutSelection() : viewModel.copySelection());
  } catch (error, stackTrace) {
    FlutterError.reportError(
      FlutterErrorDetails(
        exception: error,
        stack: stackTrace,
        library: 'editor',
      ),
    );
    messenger.showSnackBar(
      const SnackBar(content: Text("Couldn't copy the picture.")),
    );
  }
}

/// Actions for what's selected, floating over the page: cut and copy, turning
/// handwriting into text, or changing text selected alone, a few colors to
/// change ink and text to and the color picker for any other, when either is
/// selected, cropping and straightening when one image is, then saving as a
/// sticker, delete and deselect.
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

  /// Straightens the page or board in the selected picture, starting from
  /// the part it shows if it's cropped.
  Future<void> _straighten(BuildContext context) async {
    final image = viewModel.selectedImage;
    if (image == null) return;
    final messenger = ScaffoldMessenger.of(context);
    final straight = await showStraightenScreen(
      context,
      loadPhoto: () => viewModel.loadPicture(image.fileId),
      corners: image.crop.isWhole ? null : _cornersOf(image.crop),
      wholeToo: false,
    );
    if (straight == null) return;
    try {
      await viewModel.replacePicture(image.id, straight);
    } catch (error, stackTrace) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stackTrace,
          library: 'editor',
        ),
      );
      messenger.showSnackBar(
        const SnackBar(content: Text("Couldn't straighten the picture.")),
      );
    }
  }

  static PhotoCorners _cornersOf(ImageCrop crop) => PhotoCorners(
    topLeft: Point(crop.left, crop.top),
    topRight: Point(crop.right, crop.top),
    bottomRight: Point(crop.right, crop.bottom),
    bottomLeft: Point(crop.left, crop.bottom),
  );

  Future<void> _editText(BuildContext context) async {
    final text = viewModel.selectedText;
    if (text == null) return;
    if (text.table != null) return editSelectedTable(context, viewModel);
    if (text.isNote) {
      final said = await showNoteEditor(context, text: text.content);
      if (said != null && viewModel.selectedText?.id == text.id) {
        viewModel.editText(said, look: text.look);
      }
      return;
    }
    final edited = await showPageTextEditor(context, viewModel, text: text);
    if (edited == null || viewModel.selectedText?.id != text.id) return;
    // Text with nothing left in it goes.
    edited.content.trim().isEmpty
        ? viewModel.deleteSelection()
        : viewModel.editText(edited.content, look: edited.look);
  }

  /// Makes the selected text a link, or changes where it leads.
  Future<void> _pickLink(BuildContext context) async {
    final text = viewModel.selectedText;
    if (text == null) return;
    final picked = await pickLink(context, viewModel);
    if (picked != null && viewModel.selectedText?.id == text.id) {
      viewModel.setTextLink(picked.link);
    }
  }

  Future<void> _pickFont(BuildContext context) async {
    final text = viewModel.selectedText;
    if (text == null) return;
    final picked = await showFontSheet(context, current: text.font);
    if (picked != null && viewModel.selectedText?.id == text.id) {
      viewModel.setTextFont(picked.key);
    }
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
        content: Text(
          'Saved to your stickers. Find them in the menu, under Add to page.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final named = IconNames.shownIn(context);
    const tapeEnds = Icon(LucideIcons.rectangleHorizontal);
    return Material(
      elevation: 3,
      color: colors.surfaceContainer,
      borderRadius: BorderRadius.circular(28),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Where there's no room for all, such as on a phone, these
            // scroll. Delete and deselect always show.
            Flexible(
              child: SideScroll(
                padding: const EdgeInsets.only(left: 8),
                children: [
                  NamedButton(
                    label: 'Cut',
                    icon: const Icon(LucideIcons.scissors),
                    onPressed: () =>
                        copySelection(context, viewModel, cut: true),
                  ),
                  NamedButton(
                    label: 'Copy',
                    icon: const Icon(LucideIcons.copy),
                    onPressed: () => copySelection(context, viewModel),
                  ),
                  if (viewModel.canConvert)
                    NamedButton(
                      label: 'Convert to text',
                      name: 'To text',
                      icon: const Icon(LucideIcons.scanText),
                      onPressed: () => showConvertSheet(context, viewModel),
                    ),
                  if (viewModel.selectedText?.link case final link?) ...[
                    NamedButton(
                      label: 'Open link',
                      name: 'Open',
                      icon: const Icon(LucideIcons.squareArrowOutUpRight),
                      onPressed: () => viewModel.followLink(link),
                    ),
                    NamedButton(
                      label: 'Remove link',
                      name: 'Unlink',
                      icon: const Icon(LucideIcons.unlink),
                      onPressed: () => viewModel.setTextLink(null),
                    ),
                  ],
                  if (viewModel.selectedText != null) ...[
                    NamedButton(
                      label: viewModel.selectedText?.table == null
                          ? 'Edit text'
                          : 'Edit table',
                      name: 'Edit',
                      icon: const Icon(LucideIcons.squarePen),
                      onPressed: () => _editText(context),
                    ),
                    NamedButton(
                      label: 'Font',
                      icon: const Icon(LucideIcons.type),
                      onPressed: () => _pickFont(context),
                    ),
                    NamedButton(
                      label: 'Smaller text',
                      name: 'Smaller',
                      icon: const Icon(LucideIcons.aArrowDown),
                      onPressed: () => viewModel.resizeText(-2),
                    ),
                    NamedButton(
                      label: 'Larger text',
                      name: 'Larger',
                      icon: const Icon(LucideIcons.aArrowUp),
                      onPressed: () => viewModel.resizeText(2),
                    ),
                  ],
                  if (viewModel.selectionHasColor) ...[
                    for (final color in _quickColors)
                      IconButton(
                        tooltip: colorName(color),
                        style: IconButton.styleFrom(
                          minimumSize: const Size(40, kMinInteractiveDimension),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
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
                    NamedButton(
                      label: 'More colors',
                      name: 'Colors',
                      icon: const Icon(LucideIcons.palette),
                      onPressed: () => _pickColor(context),
                    ),
                    const SizedBox(
                      height: 24,
                      child: VerticalDivider(width: 16),
                    ),
                  ],
                  if (viewModel.selectionRoundEnds case final round?)
                    PopupMenuButton<double>(
                      tooltip: 'Tape ends',
                      icon: named
                          ? const NamedIcon(name: 'Ends', icon: tapeEnds)
                          : tapeEnds,
                      style: named ? NamedButton.style : null,
                      initialValue: round,
                      onSelected: viewModel.setSelectionRoundEnds,
                      itemBuilder: (context) => [
                        for (final (value, name) in const [
                          (0.0, 'Square ends'),
                          (0.5, 'Rounded corners'),
                          (1.0, 'Round ends'),
                        ])
                          CheckedPopupMenuItem(
                            value: value,
                            checked: (round - value).abs() < 0.01,
                            child: Text(name),
                          ),
                      ],
                    ),
                  if (viewModel.selectedText case final text?
                      when text.table == null)
                    NamedButton(
                      label: 'Link to a page or notebook',
                      name: 'Link',
                      icon: const Icon(LucideIcons.link),
                      onPressed: () => _pickLink(context),
                    ),
                  NamedButton(
                    label: 'Turn right',
                    name: 'Turn',
                    icon: const Icon(LucideIcons.rotateCwSquare),
                    onPressed: viewModel.turnSelection,
                  ),
                  if (viewModel.selectedImage != null)
                    NamedButton(
                      label: 'Crop',
                      icon: const Icon(LucideIcons.crop),
                      onPressed: () => _crop(context),
                    ),
                  if (viewModel.selectedImage != null)
                    NamedButton(
                      label: 'Straighten',
                      icon: const Icon(LucideIcons.scan),
                      onPressed: () => _straighten(context),
                    ),
                  if (viewModel.canSaveSticker)
                    NamedButton(
                      label: 'Save as sticker',
                      name: 'Sticker',
                      icon: const Icon(LucideIcons.sticker),
                      onPressed: () => _saveSticker(context),
                    ),
                ],
              ),
            ),
            NamedButton(
              label: 'Delete',
              icon: const Icon(LucideIcons.trash2),
              onPressed: viewModel.deleteSelection,
            ),
            NamedButton(
              label: 'Deselect',
              name: 'Close',
              icon: const Icon(LucideIcons.x),
              onPressed: viewModel.clearSelection,
            ),
            const SizedBox(width: 8),
          ],
        ),
      ),
    );
  }
}
