import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../domain/models/stroke.dart';
import '../../../domain/models/tool_bar_preferences.dart';
import '../../../domain/models/tool_preferences.dart';
import '../ink/rendered_stroke.dart';
import '../../core/color_choice.dart';
import '../../core/color_labels.dart';
import '../../core/even.dart';
import '../../core/readable_color.dart';
import '../view_models/editor_view_model.dart';
import 'auto_text_sheet.dart';
import 'color_picker.dart';
import 'shape_picker.dart';
import 'side_by_side.dart';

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
    EditorTool.laser => 'Laser pointer',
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
    EditorTool.laser => LucideIcons.flashlight,
  };
}

/// Names and icons for the shortcuts.
extension ToolBarShortcutLabels on ToolBarShortcut {
  String get label => switch (this) {
    ToolBarShortcut.undo => 'Undo',
    ToolBarShortcut.redo => 'Redo',
    ToolBarShortcut.takePhoto => 'Take a photo',
    ToolBarShortcut.insertImage => 'Insert image',
    ToolBarShortcut.pasteImage => 'Paste',
    ToolBarShortcut.stickers => 'Stickers',
    ToolBarShortcut.addPage => 'Add page',
    ToolBarShortcut.pages => 'All pages',
    ToolBarShortcut.paper => 'Paper',
    ToolBarShortcut.find => 'Find in notebook',
    ToolBarShortcut.recordings => 'Recordings',
    ToolBarShortcut.studyTimer => 'Study timer',
    ToolBarShortcut.exportPdf => 'Export PDF',
    ToolBarShortcut.sharePage => 'Share page as image',
    ToolBarShortcut.scanPages => 'Scan pages',
    ToolBarShortcut.zoomBox => 'Zoom box',
    ToolBarShortcut.openAnother => 'Open another notebook',
    ToolBarShortcut.ruler => 'Ruler',
    ToolBarShortcut.readAloud => 'Read aloud',
    ToolBarShortcut.calculator => 'Calculator',
  };

  IconData get icon => switch (this) {
    ToolBarShortcut.undo => LucideIcons.undo2,
    ToolBarShortcut.redo => LucideIcons.redo2,
    ToolBarShortcut.takePhoto => LucideIcons.camera,
    ToolBarShortcut.insertImage => LucideIcons.imagePlus,
    ToolBarShortcut.pasteImage => LucideIcons.clipboardPaste,
    ToolBarShortcut.stickers => LucideIcons.sticker,
    ToolBarShortcut.addPage => LucideIcons.filePlus,
    ToolBarShortcut.pages => LucideIcons.layoutGrid,
    ToolBarShortcut.paper => LucideIcons.notebookText,
    ToolBarShortcut.find => LucideIcons.search,
    ToolBarShortcut.recordings => LucideIcons.audioLines,
    ToolBarShortcut.studyTimer => LucideIcons.timer,
    ToolBarShortcut.exportPdf => LucideIcons.fileDown,
    ToolBarShortcut.sharePage => LucideIcons.share2,
    ToolBarShortcut.scanPages => LucideIcons.scanText,
    ToolBarShortcut.zoomBox => LucideIcons.scanSearch,
    ToolBarShortcut.openAnother => LucideIcons.columns2,
    ToolBarShortcut.ruler => LucideIcons.ruler,
    ToolBarShortcut.readAloud => LucideIcons.volume2,
    ToolBarShortcut.calculator => LucideIcons.calculator,
  };
}

/// What a tool bar's shortcut buttons do, from the screen that has it.
typedef ShortcutAction = void Function(ToolBarShortcut shortcut);

/// What [pen] is, in words, such as "Pen, blue, size 2".
String favoritePenName(FavoritePen pen) =>
    '${pen.tool.label}, ${everydayColorName(pen.color).toLowerCase()}, size '
    '${ToolSizeSlider.formatSize(pen.size)}';

/// The tool bar's buttons after the hand, as the user put them.
List<Widget> _buttons(
  EditorViewModel viewModel,
  ToolOptionsSide optionsSide,
  ShortcutAction? onShortcut,
) => [
  for (final button in viewModel.toolBar.buttons)
    if (button.tool case final tool?)
      ToolButton(viewModel: viewModel, tool: tool, optionsSide: optionsSide)
    else if (button.shortcut case final shortcut?)
      ShortcutButton(
        viewModel: viewModel,
        shortcut: shortcut,
        onPressed: onShortcut,
      )
    else if (_favorite(viewModel, button.favorite) case final pen?)
      FavoritePenButton(viewModel: viewModel, pen: pen),
  // Picked from the menu: shown while it's in use, so it's clear why lines
  // fade, and how to get its options.
  if (viewModel.tool == EditorTool.laser &&
      !viewModel.toolBar.buttons.contains(
        const ToolBarButton.tool(EditorTool.laser),
      ))
    ToolButton(
      viewModel: viewModel,
      tool: EditorTool.laser,
      optionsSide: optionsSide,
    ),
];

/// The picked tool's quick colors and saved sizes, to change them with one
/// tap from the bar, as in FreeNotes; empty if it has neither.
List<Widget> _quickPicks(EditorViewModel viewModel) {
  final tool = viewModel.tool;
  final color = viewModel.colorOf(tool);
  final size = viewModel.sizeOf(tool);
  return [
    if (color != null)
      for (final option in ToolColors.quickColors(viewModel, tool).take(5))
        _QuickColor(
          color: option,
          picked: option == color,
          onTap: () => viewModel.setColorOf(tool, option),
        ),
    if (tool.hasSize)
      for (final option in viewModel.pinnedSizesOf(tool).take(4))
        _QuickSize(
          tool: tool,
          size: option,
          largest: viewModel.pinnedSizesOf(tool).take(4).last,
          color: color,
          picked: option == size,
          onTap: () => viewModel.setSizeOf(tool, option),
        ),
  ];
}

/// A color on the bar.
class _QuickColor extends StatelessWidget {
  const _QuickColor({
    required this.color,
    required this.picked,
    required this.onTap,
  });

  final int color;
  final bool picked;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Tooltip(
      message: everydayColorName(color),
      child: Semantics(
        button: true,
        selected: picked,
        child: InkResponse(
          onTap: onTap,
          radius: 20,
          child: SizedBox(
            width: 40,
            height: 40,
            child: Center(
              child: Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  color: Color(color),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: picked
                        ? colors.primary
                        : sampleEdge(Color(color), colors),
                    width: picked ? 3 : 1,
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

/// A saved size on the bar, as a dot that big.
class _QuickSize extends StatelessWidget {
  const _QuickSize({
    required this.tool,
    required this.size,
    required this.largest,
    required this.color,
    required this.picked,
    required this.onTap,
  });

  final EditorTool tool;
  final double size;

  /// The biggest size shown, whose dot fills the circle.
  final double largest;
  final int? color;
  final bool picked;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final ink = Color(color ?? 0x99000000);
    final dot = (size / largest * 18).clamp(3.0, 18.0);
    return Tooltip(
      message: 'Size ${ToolSizeSlider.formatSize(size)}',
      child: Semantics(
        button: true,
        selected: picked,
        child: InkResponse(
          onTap: onTap,
          radius: 20,
          child: SizedBox(
            width: 40,
            height: 40,
            child: Center(
              child: Container(
                width: 28,
                height: 28,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: picked ? colors.primary : colors.outlineVariant,
                    width: picked ? 2.5 : 1,
                  ),
                ),
                child: Container(
                  width: dot,
                  height: dot,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: color == null
                        ? null
                        : tool == EditorTool.highlighter
                        ? ink.withValues(alpha: ink.a * 0.4)
                        : ink,
                    border: color == null
                        ? Border.all(color: ink, width: 1.5)
                        : null,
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

FavoritePen? _favorite(EditorViewModel viewModel, String? id) {
  for (final pen in viewModel.favoritePens) {
    if (pen.id == id) return pen;
  }
  return null;
}

/// Where a tool's options open, beside its button.
enum ToolOptionsSide {
  /// Below the button, or above it if there's no room below.
  below,

  /// To the right, for tools along the left side.
  right,

  /// To the left, for tools along the right side.
  left,
}

/// The hand and the tools in one row, along the top or bottom of tablets.
/// A tool's color, size and other options open beside it when it's tapped
/// again.
class WideToolBar extends StatelessWidget implements PreferredSizeWidget {
  const WideToolBar({super.key, required this.viewModel, this.onShortcut});

  final EditorViewModel viewModel;
  final ShortcutAction? onShortcut;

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
              ..._buttons(viewModel, ToolOptionsSide.below, onShortcut),
              if (viewModel.toolBar.quickPicks ?? true)
                if (_quickPicks(viewModel) case final picks
                    when picks.isNotEmpty) ...[
                  const SizedBox(height: 24, child: VerticalDivider(width: 17)),
                  ...picks,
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

/// The hand and the tools, for phones, for the sides of the screen, and for
/// floating. The buttons share the length of the bar, so every one fits on
/// narrow phones too; where even that is too long, such as beside the pages
/// of a phone on its side, the bar scrolls.
class CompactToolBar extends StatelessWidget implements PreferredSizeWidget {
  const CompactToolBar({
    super.key,
    required this.viewModel,
    this.axis = Axis.horizontal,
    this.optionsSide = ToolOptionsSide.below,
    this.handle,
    this.onShortcut,
  });

  final EditorViewModel viewModel;
  final Axis axis;
  final ShortcutAction? onShortcut;

  /// Where the tools' options open.
  final ToolOptionsSide optionsSide;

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
      ..._buttons(viewModel, optionsSide, onShortcut),
      if (viewModel.toolBar.quickPicks ?? false) ..._quickPicks(viewModel),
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

/// Whether [tool] has anything to show in its options.
bool hasToolOptions(EditorTool tool) =>
    tool.hasSize || tool.defaultColor != null || _extraOptionsFor(tool);

bool _extraOptionsFor(EditorTool tool) => switch (tool) {
  EditorTool.eraser || EditorTool.tape || EditorTool.shapes => true,
  _ => tool.drawsFreely,
};

/// Picks [tool]. Tapping it again while it's picked opens its options right
/// beside it, so they're a short reach away, or closes them, as in most
/// apps. They close as soon as the page is touched, and that touch doesn't
/// draw.
class ToolButton extends StatefulWidget {
  const ToolButton({
    super.key,
    required this.viewModel,
    required this.tool,
    this.optionsSide = ToolOptionsSide.below,
  });

  final EditorViewModel viewModel;
  final EditorTool tool;
  final ToolOptionsSide optionsSide;

  @override
  State<ToolButton> createState() => _ToolButtonState();
}

class _ToolButtonState extends State<ToolButton> {
  final _options = MenuController();

  /// Whether the options are open, kept here since the menu doesn't say
  /// when it's closed by being taken off the screen.
  bool _open = false;

  void _pressed() {
    final viewModel = widget.viewModel;
    final tool = widget.tool;
    final picked = !viewModel.handPicked && tool == viewModel.tool;
    if (!picked) {
      viewModel.setTool(tool);
    } else if (_options.isOpen) {
      _options.close();
    } else if (hasToolOptions(tool)) {
      _options.open();
    }
  }

  void _openChanged(bool open) {
    _open = open;
    widget.viewModel.setToolOptionsOpen(this, open);
  }

  @override
  void dispose() {
    if (_open) widget.viewModel.setToolOptionsOpen(this, false);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final viewModel = widget.viewModel;
    final tool = widget.tool;
    final picked = !viewModel.handPicked && tool == viewModel.tool;
    final (alignment, offset) = switch (widget.optionsSide) {
      ToolOptionsSide.below => (
        AlignmentDirectional.bottomStart,
        const Offset(0, 4),
      ),
      ToolOptionsSide.right => (Alignment.topRight, const Offset(8, 0)),
      ToolOptionsSide.left => (
        Alignment.topLeft,
        const Offset(-ToolOptionsPanel.width - 8, 0),
      ),
    };
    return MenuAnchor(
      controller: _options,
      onOpen: () => _openChanged(true),
      onClose: () => _openChanged(false),
      // A touch elsewhere closes the options, and still works there: on
      // another button, it presses it. On the page, the view model keeps
      // it from drawing.
      consumeOutsideTap: false,
      alignmentOffset: offset,
      style: MenuStyle(
        alignment: alignment,
        padding: const WidgetStatePropertyAll(EdgeInsets.zero),
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        ),
      ),
      menuChildren: [
        // The options are outside the editor's provider, so they listen to
        // the view model directly.
        ListenableBuilder(
          listenable: viewModel,
          builder: (context, _) => ToolOptionsPanel(
            viewModel: viewModel,
            tool: tool,
            onClose: _options.close,
          ),
        ),
      ],
      child: _ToolBarButton(
        label: tool.label,
        icon: tool.icon,
        // So nobody is surprised when a drawing turns into letters.
        makesText: viewModel.textPreferences.auto && _writes(tool),
        picked: picked,
        color: viewModel.colorOf(tool),
        onPressed: _pressed,
      ),
    );
  }
}

bool _writes(EditorTool tool) => switch (tool) {
  EditorTool.pen || EditorTool.pencil || EditorTool.brush => true,
  _ => false,
};

/// Everything to set for [tool]: its size, color and other options, in a
/// card that opens beside its button.
class ToolOptionsPanel extends StatelessWidget {
  const ToolOptionsPanel({
    super.key,
    required this.viewModel,
    required this.tool,
    required this.onClose,
  });

  /// How wide the card is.
  static const width = 320.0;

  final EditorViewModel viewModel;
  final EditorTool tool;

  /// Closes the card.
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final extras = _extraOptions(viewModel, tool);
    // The menu the card is in scrolls it when it's taller than the screen.
    return SizedBox(
      width: width,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (FavoritePen.canBeFavorite(tool)) ...[
              Row(
                children: [
                  Expanded(
                    child: Text(tool.label, style: theme.textTheme.titleMedium),
                  ),
                  SaveFavoriteButton(viewModel: viewModel, tool: tool),
                ],
              ),
              if (viewModel.favoritePens.isNotEmpty)
                Wrap(
                  children: [
                    for (final pen in viewModel.favoritePens)
                      FavoritePenButton(viewModel: viewModel, pen: pen),
                  ],
                ),
            ] else
              Text(tool.label, style: theme.textTheme.titleMedium),
            if (tool.kinds.isNotEmpty) ...[
              const SizedBox(height: 8),
              InkKinds(viewModel: viewModel, tool: tool),
            ],
            if (tool == EditorTool.highlighter)
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                title: const Text('Snap to PDF text'),
                subtitle: const Text(
                  'On PDF pages, highlighting covers the words neatly.',
                ),
                value: viewModel.snapHighlights,
                onChanged: viewModel.setSnapHighlights,
              ),
            if (tool == EditorTool.tape) ...[
              const SizedBox(height: 8),
              TapePatterns(viewModel: viewModel),
              const SizedBox(height: 8),
              TapeEnds(viewModel: viewModel),
            ],
            if (tool.hasSize) ...[
              const SizedBox(height: 8),
              PinnedSizes(viewModel: viewModel, tool: tool),
              const SizedBox(height: 4),
              ToolSizeSlider(viewModel: viewModel, tool: tool),
            ],
            if (tool.canSteady)
              ToolStabilitySlider(viewModel: viewModel, tool: tool),
            if (viewModel.colorOf(tool) != null) ...[
              const SizedBox(height: 8),
              ToolColors(viewModel: viewModel, tool: tool, onClose: onClose),
            ],
            if (tool == EditorTool.shapes)
              ShapeGrid(viewModel: viewModel, onPicked: onClose),
            if (extras.isNotEmpty) ...[
              const SizedBox(height: 12),
              Wrap(spacing: 8, runSpacing: 8, children: extras),
            ],
          ],
        ),
      ),
    );
  }
}

/// Picks [tool]'s color from the favorite and recent colors in one tap, or
/// opens the color picker for any other.
class ToolColors extends StatelessWidget {
  const ToolColors({
    super.key,
    required this.viewModel,
    required this.tool,
    required this.onClose,
  });

  final EditorViewModel viewModel;
  final EditorTool tool;
  final VoidCallback onClose;

  /// How many colors fit in a row of quick picks.
  static const _quick = 8;

  /// Black, blue, red, green, purple, orange and yellow.
  static const _starters = [
    0xFF1B1B1F,
    0xFF1E5BD8,
    0xFFD32F2F,
    0xFF2E7D32,
    0xFF7B1FA2,
    0xFFF57C00,
    0xFFFFE135,
  ];

  /// Favorites and recent colors first; a few to start with fill the row.
  static Iterable<int> quickColors(
    EditorViewModel viewModel,
    EditorTool tool,
  ) => <int>{
    ...viewModel.favoriteColors,
    ...viewModel.recentColors,
    ?tool.defaultColor,
    ..._starters,
  };

  @override
  Widget build(BuildContext context) {
    final color = viewModel.colorOf(tool);
    if (color == null) return const SizedBox.shrink();
    final quick = quickColors(viewModel, tool).take(_quick);
    return EvenWrap(
      spacing: 0,
      runSpacing: 4,
      children: [
        for (final option in quick)
          _ColorDot(
            color: option,
            picked: option == color,
            onTap: () => viewModel.setColorOf(tool, option),
          ),
        Semantics(
          value: colorName(color),
          child: IconButton(
            tooltip: 'Color',
            // As big as the colors beside it.
            style: IconButton.styleFrom(
              minimumSize: const Size.square(36),
              padding: EdgeInsets.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            icon: const Icon(LucideIcons.palette),
            onPressed: () async {
              onClose();
              final picked = await showColorPicker(
                context,
                viewModel: viewModel,
                initial: color,
              );
              if (picked != null) viewModel.setColorOf(tool, picked);
            },
          ),
        ),
      ],
    );
  }
}

class _ColorDot extends StatelessWidget {
  const _ColorDot({
    required this.color,
    required this.picked,
    required this.onTap,
  });

  final int color;
  final bool picked;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      selected: picked,
      label: colorName(color),
      child: InkResponse(
        onTap: onTap,
        radius: 20,
        child: Container(
          width: 30,
          height: 30,
          margin: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            color: Color(color),
            shape: BoxShape.circle,
            border: Border.all(
              color: picked ? colors.primary : sampleEdge(Color(color), colors),
              width: picked ? 3 : 1,
            ),
          ),
        ),
      ),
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
      icon: LucideIcons.hand,
      picked: !draws,
      onPressed: () => viewModel.setDrawWithFinger(!draws),
    );
  }
}

/// Does something otherwise in the ⋮ menu, or undoes or redoes.
class ShortcutButton extends StatelessWidget {
  const ShortcutButton({
    super.key,
    required this.viewModel,
    required this.shortcut,
    required this.onPressed,
  });

  final EditorViewModel viewModel;
  final ToolBarShortcut shortcut;
  final ShortcutAction? onPressed;

  @override
  Widget build(BuildContext context) {
    final enabled =
        onPressed != null &&
        switch (shortcut) {
          ToolBarShortcut.undo => viewModel.canUndo,
          ToolBarShortcut.redo => viewModel.canRedo,
          // No more than two fit.
          ToolBarShortcut.openAnother =>
            SideBySide.maybeOf(context)?.onOpenAnother != null,
          _ => true,
        };
    return _ToolBarButton(
      label: shortcut.label,
      icon: shortcut.icon,
      picked: false,
      onPressed: enabled ? () => onPressed!(shortcut) : null,
    );
  }
}

/// Picks [pen]'s tool, set just as [pen] is.
class FavoritePenButton extends StatelessWidget {
  const FavoritePenButton({
    super.key,
    required this.viewModel,
    required this.pen,
  });

  final EditorViewModel viewModel;
  final FavoritePen pen;

  @override
  Widget build(BuildContext context) => _ToolBarButton(
    label: 'Favorite: ${favoritePenName(pen)}',
    icon: pen.tool.icon,
    picked: viewModel.isUsingFavorite(pen),
    color: pen.color,
    favorite: true,
    onPressed: () => viewModel.useFavoritePen(pen),
  );
}

/// Saves [tool] as it is now as a favorite pen.
class SaveFavoriteButton extends StatelessWidget {
  const SaveFavoriteButton({
    super.key,
    required this.viewModel,
    required this.tool,
  });

  final EditorViewModel viewModel;
  final EditorTool tool;

  @override
  Widget build(BuildContext context) {
    final pens = viewModel.favoritePens;
    final saved = pens.any(
      (pen) => pen.tool == tool && viewModel.isUsingFavorite(pen),
    );
    final full = pens.length >= FavoritePen.most;
    return IconButton(
      visualDensity: VisualDensity.compact,
      tooltip: saved
          ? 'Saved as a favorite pen'
          : full
          ? 'No room for more favorite pens'
          : 'Save as a favorite pen',
      onPressed: saved || full || tool != viewModel.tool
          ? null
          : viewModel.saveFavoritePen,
      icon: const Icon(LucideIcons.star),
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
    this.color,
    this.favorite = false,
  });

  final String label;
  final IconData icon;
  final bool picked;

  /// The tool's color as 32-bit ARGB, shown as a dot by its icon.
  final int? color;

  /// Whether it's marked as turning writing into text.
  final bool makesText;

  /// Whether it's marked as a favorite pen.
  final bool favorite;

  /// Null when it can't be pressed now.
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return IconButton(
      tooltip: label,
      isSelected: picked,
      icon: Badge(
        isLabelVisible: makesText || favorite,
        backgroundColor: colors.primary,
        textColor: colors.onPrimary,
        label: ExcludeSemantics(
          child: favorite
              ? Icon(LucideIcons.star, size: 8, color: colors.onPrimary)
              : const Text('T'),
        ),
        child: color == null
            ? Icon(icon)
            : Stack(
                clipBehavior: Clip.none,
                children: [
                  Icon(icon),
                  Positioned(
                    right: -3,
                    bottom: -3,
                    child: Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        color: Color(color!),
                        shape: BoxShape.circle,
                        // Apart from the icon, and from the bar where it's
                        // as dark or as light as the bar is.
                        border: Border.all(
                          color: contrastOf(Color(color!), colors.surface) < 1.5
                              ? colors.outline
                              : colors.surface,
                          width: 1.5,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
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
          (states) => states.contains(WidgetState.disabled)
              ? colors.onSurface.withValues(alpha: 0.38)
              : states.contains(WidgetState.selected)
              ? colors.onSecondaryContainer
              : colors.onSurfaceVariant,
        ),
      ),
      onPressed: onPressed,
    );
  }
}

/// Options only some tools have, shown after the size and color.
List<Widget> _extraOptions(EditorViewModel viewModel, EditorTool tool) =>
    switch (tool) {
      EditorTool.eraser => [EraseWholeStrokesChip(viewModel: viewModel)],
      EditorTool.tape => [
        StraightLinesChip(viewModel: viewModel, tool: tool),
        AllTapeButton(viewModel: viewModel),
      ],
      EditorTool.pen || EditorTool.pencil || EditorTool.brush => [
        AutoTextChip(viewModel: viewModel),
        StraightLinesChip(viewModel: viewModel, tool: tool),
      ],
      _ when tool.drawsFreely => [
        StraightLinesChip(viewModel: viewModel, tool: tool),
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

/// Switches [tool] between drawing freely and drawing only straight lines.
class StraightLinesChip extends StatelessWidget {
  const StraightLinesChip({
    super.key,
    required this.viewModel,
    required this.tool,
  });

  final EditorViewModel viewModel;
  final EditorTool tool;

  @override
  Widget build(BuildContext context) {
    return FilterChip(
      label: const Text('Straight lines'),
      selected: viewModel.drawsStraight(tool),
      onSelected: (value) => viewModel.setDrawsStraight(tool, value),
    );
  }
}

/// A slider for [tool]'s size, beside a preview on white paper.
/// The kinds of ink [tool] can draw with, such as a fountain pen, as
/// samples to tap.
class InkKinds extends StatelessWidget {
  const InkKinds({super.key, required this.viewModel, required this.tool});

  final EditorViewModel viewModel;
  final EditorTool tool;

  @override
  Widget build(BuildContext context) {
    final picked = viewModel.kindOf(tool);
    return Wrap(
      spacing: 6,
      children: [
        for (final kind in tool.kinds)
          ChoiceChip(
            label: Text(kind.label),
            selected: kind == picked,
            showCheckmark: false,
            onSelected: (_) => viewModel.setKind(tool, kind),
          ),
      ],
    );
  }
}

/// The pictures to print on tape, as samples of tape in its color.
class TapePatterns extends StatelessWidget {
  const TapePatterns({super.key, required this.viewModel});

  final EditorViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final picked = viewModel.tapePattern;
    final color = viewModel.colorOf(EditorTool.tape)!;
    final colors = Theme.of(context).colorScheme;
    Widget sample(TapePattern? pattern) {
      final selected = pattern == picked;
      return Tooltip(
        message: pattern?.label ?? 'Plain',
        child: Semantics(
          button: true,
          selected: selected,
          label: pattern?.label ?? 'Plain',
          excludeSemantics: true,
          child: InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: () => viewModel.setTapePattern(pattern),
            child: Container(
              width: 64,
              height: 30,
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: selected ? colors.primary : colors.outlineVariant,
                  width: selected ? 2 : 1,
                ),
              ),
              child: CustomPaint(
                painter: TapeSamplePainter(
                  color: color,
                  pattern: pattern,
                  roundEnds: viewModel.tapeRoundEnds,
                ),
              ),
            ),
          ),
        ),
      );
    }

    return EvenWrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        sample(null),
        for (final pattern in TapePattern.values) sample(pattern),
      ],
    );
  }
}

/// A short strip of tape in [color] with [pattern] printed on it.
class TapeSamplePainter extends CustomPainter {
  const TapeSamplePainter({
    required this.color,
    required this.pattern,
    this.roundEnds = 0,
  });

  final int color;
  final TapePattern? pattern;

  /// How round its ends are, from 0 to 1.
  final double roundEnds;

  @override
  void paint(Canvas canvas, Size size) {
    final y = size.height / 2;
    final strip = RenderedStroke(
      Stroke(
        id: '',
        pageId: '',
        tool: StrokeTool.washi,
        color: color,
        width: size.height,
        points: [
          StrokePoint(x: 0, y: y),
          StrokePoint(x: size.width, y: y),
        ],
        startedAt: DateTime.utc(2026),
        pattern: pattern?.name,
        roundEnds: roundEnds,
      ),
    );
    strip.paintOn(canvas, strip.paint);
  }

  @override
  bool shouldRepaint(TapeSamplePainter oldDelegate) =>
      oldDelegate.color != color ||
      oldDelegate.pattern != pattern ||
      oldDelegate.roundEnds != roundEnds;
}

/// How round new tape's ends are, from cut square to a half circle.
class TapeEnds extends StatelessWidget {
  const TapeEnds({super.key, required this.viewModel});

  final EditorViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final small = theme.textTheme.labelSmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Ends', style: theme.textTheme.labelLarge),
        Row(
          children: [
            Text('Square', style: small),
            Expanded(
              child: Slider(
                value: viewModel.tapeRoundEnds,
                divisions: 10,
                label: tapeEndsName(viewModel.tapeRoundEnds),
                semanticFormatterCallback: tapeEndsName,
                onChanged: viewModel.setTapeRoundEnds,
              ),
            ),
            Text('Round', style: small),
          ],
        ),
      ],
    );
  }
}

/// What tape ends [round] are, in words.
String tapeEndsName(double round) => round <= 0
    ? 'Square'
    : round >= 1
    ? 'Round'
    : 'Rounded corners';

/// The sizes saved for [tool], to pick with one tap, and a button that
/// saves the size now. Holding a saved size takes it away.
class PinnedSizes extends StatelessWidget {
  const PinnedSizes({super.key, required this.viewModel, required this.tool});

  final EditorViewModel viewModel;
  final EditorTool tool;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final size = viewModel.sizeOf(tool);
    final pinned = viewModel.pinnedSizesOf(tool);
    final ink = Color(viewModel.colorOf(tool) ?? 0x99000000);
    final canPin =
        !pinned.contains(size) &&
        pinned.length < ToolPreferences.maxPinnedSizes;
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        for (final option in pinned)
          Tooltip(
            message:
                'Size ${ToolSizeSlider.formatSize(option)}. Hold to remove.',
            child: Semantics(
              button: true,
              selected: option == size,
              label: '${tool.label} size ${ToolSizeSlider.formatSize(option)}',
              child: InkResponse(
                onTap: () => viewModel.setSizeOf(tool, option),
                onLongPress: () => viewModel.unpinSize(tool, option),
                radius: 24,
                child: Container(
                  width: 44,
                  height: 44,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: option == size
                          ? colors.primary
                          : colors.outlineVariant,
                      width: option == size ? 3 : 1,
                    ),
                  ),
                  child: Container(
                    // The biggest saved size fills the circle.
                    width: (option / pinned.last * 28).clamp(4.0, 28.0),
                    height: (option / pinned.last * 28).clamp(4.0, 28.0),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: viewModel.colorOf(tool) == null
                          ? null
                          : tool == EditorTool.highlighter
                          ? ink.withValues(alpha: ink.a * 0.4)
                          : ink,
                      border: viewModel.colorOf(tool) == null
                          ? Border.all(color: ink, width: 1.5)
                          : null,
                    ),
                  ),
                ),
              ),
            ),
          ),
        IconButton(
          tooltip: 'Save this size',
          onPressed: canPin ? () => viewModel.pinSize(tool) : null,
          icon: const Icon(LucideIcons.pin),
        ),
      ],
    );
  }
}

/// How much [tool] smooths the shakes out of its lines: Off, or from 1, a
/// little, to 10, the most.
class ToolStabilitySlider extends StatelessWidget {
  const ToolStabilitySlider({
    super.key,
    required this.viewModel,
    required this.tool,
  });

  final EditorViewModel viewModel;
  final EditorTool tool;

  static String describe(double amount) =>
      amount <= 0 ? 'Off' : (amount * 10).round().toString();

  @override
  Widget build(BuildContext context) {
    final amount = viewModel.steadinessOf(tool);
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text('Stability', style: text.bodyMedium),
            Expanded(
              child: Slider(
                value: amount,
                divisions: 10,
                label: describe(amount),
                semanticFormatterCallback: (value) =>
                    '${tool.label} stability ${describe(value)}',
                onChanged: (value) => viewModel.setSteadinessOf(tool, value),
              ),
            ),
            SizedBox(
              width: 28,
              child: Text(
                describe(amount),
                textAlign: TextAlign.end,
                style: text.bodyMedium,
              ),
            ),
          ],
        ),
        Text('Smooths out shaky lines as you write.', style: text.bodySmall),
      ],
    );
  }
}

class ToolSizeSlider extends StatelessWidget {
  const ToolSizeSlider({
    super.key,
    required this.viewModel,
    required this.tool,
  });

  final EditorViewModel viewModel;
  final EditorTool tool;

  /// Sizes go up in half points.
  static const _step = 0.5;

  @override
  Widget build(BuildContext context) {
    final size = viewModel.sizeOf(tool);
    return Row(
      children: [
        _SizePreview(tool: tool, size: size, color: viewModel.colorOf(tool)),
        Expanded(
          child: Slider(
            value: size,
            min: tool.minSize,
            max: tool.maxSize,
            divisions: ((tool.maxSize - tool.minSize) / _step).round(),
            label: _formatSize(size),
            semanticFormatterCallback: (value) =>
                '${tool.label} size ${_formatSize(value)}',
            onChanged: (value) => viewModel.setSizeOf(tool, value),
          ),
        ),
      ],
    );
  }

  static String formatSize(double size) => _formatSize(size);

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
