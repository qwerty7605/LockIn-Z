import 'dart:math' as math;

import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../domain/models/stroke.dart';
import '../../../domain/models/tool_bar_preferences.dart';
import '../../../domain/models/tool_bars.dart';
import '../../../domain/models/tool_preferences.dart';
import '../ink/rendered_stroke.dart';
import '../../core/color_choice.dart';
import '../../core/color_labels.dart';
import '../../core/even.dart';
import '../../core/guide.dart';
import '../../core/readable_color.dart';
import '../../core/room_to_tap.dart';
import '../../core/side_scroll.dart';
import '../view_models/editor_view_model.dart';
import 'auto_text_sheet.dart';
import 'color_picker.dart';
import 'editor_guide.dart';
import 'named_button.dart';
import 'options_card.dart';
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

  /// The same where there's room for a word, as under its icon.
  String get shortLabel => switch (this) {
    EditorTool.highlighter => 'Highlight',
    EditorTool.laser => 'Laser',
    _ => label,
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
    ToolBarShortcut.zoomBox => 'Zoom window',
    ToolBarShortcut.openAnother => 'Split screen',
    ToolBarShortcut.ruler => 'Ruler',
    ToolBarShortcut.readAloud => 'Read aloud',
    ToolBarShortcut.calculator => 'Calculator',
    ToolBarShortcut.study => 'Study guide',
    ToolBarShortcut.note => 'Add a sticky note',
    ToolBarShortcut.table => 'Add a table',
    ToolBarShortcut.link => 'Add a link',
    ToolBarShortcut.pageDesigns => 'Templates',
    ToolBarShortcut.protractor => 'Protractor',
    ToolBarShortcut.compass => 'Compass',
  };

  /// The same where there's room for a word or two, as under its icon.
  String get shortLabel => switch (this) {
    ToolBarShortcut.takePhoto => 'Photo',
    ToolBarShortcut.insertImage => 'Image',
    ToolBarShortcut.pages => 'Pages',
    ToolBarShortcut.find => 'Find',
    ToolBarShortcut.recordings => 'Audio',
    ToolBarShortcut.studyTimer => 'Timer',
    ToolBarShortcut.exportPdf => 'Export',
    ToolBarShortcut.sharePage => 'Share',
    ToolBarShortcut.scanPages => 'Scan',
    ToolBarShortcut.zoomBox => 'Zoom',
    ToolBarShortcut.openAnother => 'Split',
    ToolBarShortcut.readAloud => 'Read',
    ToolBarShortcut.study => 'Study',
    ToolBarShortcut.note => 'Note',
    ToolBarShortcut.table => 'Table',
    ToolBarShortcut.link => 'Link',
    _ => label,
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
    ToolBarShortcut.study => LucideIcons.graduationCap,
    ToolBarShortcut.note => LucideIcons.stickyNote,
    ToolBarShortcut.table => LucideIcons.table,
    ToolBarShortcut.link => LucideIcons.link,
    ToolBarShortcut.pageDesigns => LucideIcons.layoutTemplate,
    ToolBarShortcut.protractor => LucideIcons.gauge,
    ToolBarShortcut.compass => LucideIcons.draftingCompass,
  };
}

/// What a tool bar's buttons need the screen for that has it.
class ToolBarActions {
  const ToolBarActions({
    required this.run,
    required this.isOn,
    required this.addTools,
  });

  /// Does what a shortcut does.
  final ValueChanged<ToolBarShortcut> run;

  /// Whether what a shortcut switches on and off is on, such as the ruler.
  final bool Function(ToolBarShortcut shortcut) isOn;

  /// Opens the choice of what's on the bar.
  final VoidCallback addTools;
}

/// What [pen] is, in words, such as "Pen, blue, size 2".
String favoritePenName(FavoritePen pen) =>
    '${pen.tool.label}, ${everydayColorName(pen.color).toLowerCase()}, size '
    '${ToolSizeSlider.formatSize(pen.size)}';

/// The buttons of the tool bar [which], as the user put them.
List<Widget> _buttons(
  EditorViewModel viewModel,
  WhichToolBar which,
  ToolOptionsSide optionsSide,
  ToolBarActions actions,
) => [
  for (final button in viewModel.toolBars.at(which).buttons)
    if (button.tool case final tool?)
      ToolButton(
        key: ValueKey(button.id),
        viewModel: viewModel,
        tool: tool,
        optionsSide: optionsSide,
      )
    else if (button.shortcut case final shortcut?)
      ShortcutButton(
        key: ValueKey(button.id),
        viewModel: viewModel,
        shortcut: shortcut,
        actions: actions,
      )
    else if (_favorite(viewModel, button.favorite) case final pen?)
      FavoritePenButton(
        key: ValueKey(button.id),
        viewModel: viewModel,
        pen: pen,
      ),
  // Picked from the menu: shown while it's in use, so it's clear why lines
  // fade, and how to get its options.
  if (which == WhichToolBar.first &&
      viewModel.tool == EditorTool.laser &&
      viewModel.toolBars.placeOf(const ToolBarButton.tool(EditorTool.laser)) ==
          null)
    ToolButton(
      key: ValueKey(EditorTool.laser.name),
      viewModel: viewModel,
      tool: EditorTool.laser,
      optionsSide: optionsSide,
    ),
];

/// The picked tool's quick colors and saved sizes, to change them with one
/// tap from the bar, as in other note apps. A tool with fewer than the others
/// leaves their room empty, so that the bar stays as it is when another tool
/// is picked.
List<Widget> _quickPicks(EditorViewModel viewModel) {
  final tool = viewModel.tool;
  final color = viewModel.colorOf(tool);
  final size = viewModel.sizeOf(tool);
  final (colors, sizes) = _quickChoices(viewModel, tool);
  final most = EditorTool.values
      .map((tool) => _quickChoices(viewModel, tool))
      .map((choices) => choices.$1.length + choices.$2.length)
      .reduce(math.max);
  return [
    for (final option in colors)
      _QuickColor(
        color: option,
        picked: option == color,
        onTap: () => viewModel.setColorOf(tool, option),
      ),
    for (final option in sizes)
      _QuickSize(
        tool: tool,
        size: option,
        largest: sizes.last,
        color: color,
        picked: option == size,
        onTap: () => viewModel.setSizeOf(tool, option),
      ),
    for (var i = colors.length + sizes.length; i < most; i++)
      const SizedBox.shrink(),
  ];
}

/// The quick colors and saved sizes of [tool] that the bar has.
(List<int> colors, List<double> sizes) _quickChoices(
  EditorViewModel viewModel,
  EditorTool tool,
) => (
  viewModel.colorOf(tool) == null
      ? const []
      : [...ToolColors.quickColors(viewModel, tool).take(5)],
  tool.hasSize ? [...viewModel.pinnedSizesOf(tool).take(4)] : const [],
);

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

/// The names under the icons of the tool bar [which].
List<String> _names(EditorViewModel viewModel, WhichToolBar which) => [
  if (which == WhichToolBar.first) HandButton.name,
  for (final button in viewModel.toolBars.at(which).buttons)
    ?button.tool?.shortLabel ??
        button.shortcut?.shortLabel ??
        _favorite(viewModel, button.favorite)?.tool.shortLabel,
  _addTools,
];

const _addTools = 'Add tools';

FavoritePen? _favorite(EditorViewModel viewModel, String? id) {
  for (final pen in viewModel.favoritePens) {
    if (pen.id == id) return pen;
  }
  return null;
}

/// How high tool bars along the top and bottom are, and how wide those
/// along the sides.
const toolBarThickness = 56.0;

/// A tool bar in one row, along the top or bottom of tablets. A tool's color,
/// size and other options open beside it when it's tapped again.
class WideToolBar extends StatelessWidget {
  const WideToolBar({
    super.key,
    required this.viewModel,
    required this.which,
    required this.actions,
  });

  final EditorViewModel viewModel;
  final WhichToolBar which;
  final ToolBarActions actions;

  @override
  Widget build(BuildContext context) => _BarLine(
    margin: 8,
    divider: 17,
    buttons: _buttons(viewModel, which, ToolOptionsSide.below, actions),
    quickPicks: viewModel.toolBars.at(which).quickPicks ?? true
        ? _quickPicks(viewModel)
        : const [],
    viewModel: viewModel,
    which: which,
    onAdd: actions.addTools,
  );
}

/// A tool bar for phones, for the sides of the screen, and for floating.
class CompactToolBar extends StatelessWidget {
  const CompactToolBar({
    super.key,
    required this.viewModel,
    required this.which,
    required this.actions,
    this.axis = Axis.horizontal,
    this.optionsSide = ToolOptionsSide.below,
    this.handle,
  });

  final EditorViewModel viewModel;
  final WhichToolBar which;
  final ToolBarActions actions;
  final Axis axis;

  /// Where the tools' options open.
  final ToolOptionsSide optionsSide;

  /// What the bar is dragged by, if it floats.
  final Widget? handle;

  @override
  Widget build(BuildContext context) => _BarLine(
    axis: axis,
    margin: 4,
    divider: 7,
    handle: handle,
    buttons: _buttons(viewModel, which, optionsSide, actions),
    quickPicks: viewModel.toolBars.at(which).quickPicks ?? false
        ? _quickPicks(viewModel)
        : const [],
    viewModel: viewModel,
    which: which,
    onAdd: actions.addTools,
  );
}

/// What's on a tool bar, in one line: the hand if it's the first, the
/// buttons, the colors and sizes, and the button that adds tools. They share
/// the length of the bar, so every one fits on narrow phones too; where even
/// that is too long, such as beside the pages of a phone on its side, those
/// between the ends scroll, to a button that was just added too.
class _BarLine extends StatelessWidget {
  const _BarLine({
    required this.viewModel,
    required this.which,
    required this.buttons,
    required this.quickPicks,
    required this.onAdd,
    required this.margin,
    required this.divider,
    this.axis = Axis.horizontal,
    this.handle,
  });

  final EditorViewModel viewModel;
  final WhichToolBar which;
  final List<Widget> buttons;
  final List<Widget> quickPicks;
  final VoidCallback onAdd;

  /// The room at both ends of the bar.
  final double margin;

  /// The room a line between two parts of the bar takes.
  final double divider;
  final Axis axis;
  final Widget? handle;

  static const _button = 48.0;
  static const _handle = 24.0;

  /// How long a button is along the bar, and a color or a size, where
  /// [buttons] and [picks] of them share [room]: as long as is comfortable, or
  /// less so that all fit.
  static ({double button, double pick}) _lengths(
    double room, {
    required int buttons,
    required int picks,
    required bool named,
    required bool vertical,
  }) {
    // Names need more room beside each other than below each other.
    final mostButton = named && !vertical ? 56.0 : _button;
    final leastButton = named ? 44.0 : 30.0;
    const mostPick = 40.0;
    final leastPick = named ? 28.0 : 25.0;
    final least = buttons * leastButton + picks * leastPick;
    if (room >= least) {
      final most = buttons * mostButton + picks * mostPick;
      final part = math.min(1.0, (room - least) / (most - least));
      return (
        button: leastButton + part * (mostButton - leastButton),
        pick: leastPick + part * (mostPick - leastPick),
      );
    }
    if (!named) return (button: leastButton, pick: leastPick);
    // It scrolls anyway, so nothing has to be small. It ends in the middle of
    // a button, which shows best that there are more, before the one that adds
    // tools.
    final shown = math.max(1, (room / _button - 1.5).round()) + 1.5;
    return (button: math.min(room / shown, mostButton), pick: mostPick);
  }

  /// The key of the picked tool's button, or of the favorite pen in use if
  /// the bar only has that. It stays in sight, also when the pen's own button
  /// picked it.
  Key? get _picked {
    final keys = {for (final button in buttons) button.key};
    final tool = ValueKey(ToolBarButton.tool(viewModel.tool).id);
    if (keys.contains(tool)) return tool;
    for (final pen in viewModel.favoritePens) {
      final favorite = ValueKey(ToolBarButton.favorite(pen.id).id);
      if (viewModel.isUsingFavorite(pen) && keys.contains(favorite)) {
        return favorite;
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final vertical = axis == Axis.vertical;
    final isFirst = which == WhichToolBar.first;
    final named = IconNames.shownIn(context);
    // With a line after each.
    final parts = [
      if (isFirst) [HandButton(viewModel: viewModel)],
      buttons,
      quickPicks,
    ].where((part) => part.isNotEmpty).toList();
    final addLabel = isFirst ? _addTools : 'Add tools to the second toolbar';
    Widget lit(EditorSpot spot, Widget child) =>
        isFirst ? GuideSpot(spot, child: child) : child;
    final bar = LayoutBuilder(
      builder: (context, constraints) {
        final room =
            (vertical ? constraints.maxHeight : constraints.maxWidth) -
            2 * margin -
            parts.length * divider -
            (handle == null ? 0 : _handle);
        final lengths = _lengths(
          room,
          buttons: buttons.length + (isFirst ? 2 : 1),
          picks: quickPicks.length,
          named: named,
          vertical: vertical,
        );
        Widget slot(Widget child, double length) => SizedBox(
          key: child.key,
          width: vertical ? _button : length,
          height: vertical ? length : _button,
          child: child,
        );
        final line = vertical
            ? SizedBox(width: 24, child: Divider(height: divider))
            : SizedBox(height: 24, child: VerticalDivider(width: divider));
        final ends = margin - 4;
        return Padding(
          padding: vertical
              ? EdgeInsets.symmetric(horizontal: 4, vertical: 4 + ends)
              : EdgeInsets.symmetric(horizontal: 4 + ends, vertical: 4),
          child: EvenNames(
            names: _names(viewModel, which),
            width: vertical ? _button : lengths.button,
            child: Flex(
              direction: axis,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (handle case final handle?)
                  SizedBox(
                    width: vertical ? _button : _handle,
                    height: vertical ? _handle : _button,
                    child: handle,
                  ),
                if (parts.isNotEmpty) ...[
                  Flexible(
                    child: SideScroll(
                      axis: axis,
                      showsNew: true,
                      current: _picked,
                      children: [
                        for (final (i, part) in parts.indexed) ...[
                          if (i > 0) line,
                          for (final child in part)
                            slot(
                              child,
                              identical(part, quickPicks)
                                  ? lengths.pick
                                  : lengths.button,
                            ),
                        ],
                      ],
                    ),
                  ),
                  line,
                ],
                // An empty bar says what it's for, where there's room.
                if (parts.isEmpty && !vertical)
                  Tooltip(
                    message: addLabel,
                    excludeFromSemantics: true,
                    child: TextButton.icon(
                      onPressed: onAdd,
                      icon: const Icon(LucideIcons.plus),
                      label: const Text(_addTools),
                    ),
                  )
                else
                  slot(
                    lit(
                      EditorSpot.addTools,
                      _ToolBarButton(
                        label: addLabel,
                        name: _addTools,
                        icon: LucideIcons.plus,
                        picked: false,
                        onPressed: onAdd,
                      ),
                    ),
                    lengths.button,
                  ),
              ],
            ),
          ),
        );
      },
    );
    // A part of its own for screen readers. Without that, Flutter loses the
    // last button when the notebook goes from half of the screen to all of
    // it.
    return lit(
      EditorSpot.tools,
      Semantics(container: true, explicitChildNodes: true, child: bar),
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
    // A touch elsewhere closes the options, and still works there: on
    // another button, it presses it. On the page, the view model keeps it
    // from drawing.
    return RawMenuAnchor(
      controller: _options,
      onOpen: () => _openChanged(true),
      onClose: () => _openChanged(false),
      overlayBuilder: (context, menu) => OptionsCard(
        menu: menu,
        side: widget.optionsSide,
        onClose: _options.close,
        child: ListenableBuilder(
          listenable: viewModel,
          builder: (context, _) => ToolOptionsPanel(
            viewModel: viewModel,
            tool: tool,
            onClose: _options.close,
          ),
        ),
      ),
      child: _ToolBarButton(
        label: tool.label,
        name: tool.shortLabel,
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

  final EditorViewModel viewModel;
  final EditorTool tool;

  /// Closes the card.
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final extras = _extraOptions(viewModel, tool);
    return Padding(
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
      runSpacing: 0,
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
              minimumSize: const Size(36, kMinInteractiveDimension),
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
      child: RoomToTap(
        width: 36,
        onTap: onTap,
        child: Container(
          width: 30,
          height: 30,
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

  /// What's under its icon.
  static const name = 'Scroll';

  final EditorViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final draws = viewModel.drawWithFinger;
    return _ToolBarButton(
      label: 'Scroll with finger',
      name: name,
      icon: LucideIcons.hand,
      picked: !draws,
      onPressed: () => viewModel.setDrawWithFinger(!draws),
    );
  }
}

/// Does one thing with a tap, such as adding a page or showing the ruler.
/// It's picked while what it switches on is on.
class ShortcutButton extends StatelessWidget {
  const ShortcutButton({
    super.key,
    required this.viewModel,
    required this.shortcut,
    required this.actions,
  });

  final EditorViewModel viewModel;
  final ToolBarShortcut shortcut;
  final ToolBarActions actions;

  @override
  Widget build(BuildContext context) {
    final enabled = switch (shortcut) {
      ToolBarShortcut.undo => viewModel.canUndo,
      ToolBarShortcut.redo => viewModel.canRedo,
      // No more than two fit.
      ToolBarShortcut.openAnother =>
        SideBySide.maybeOf(context)?.onOpenAnother != null,
      _ => true,
    };
    return _ToolBarButton(
      label: shortcut.label,
      name: shortcut.shortLabel,
      icon: shortcut.icon,
      picked: actions.isOn(shortcut),
      onPressed: enabled ? () => actions.run(shortcut) : null,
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
    name: pen.tool.shortLabel,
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
    required this.name,
    required this.icon,
    required this.picked,
    required this.onPressed,
    this.makesText = false,
    this.color,
    this.favorite = false,
  });

  final String label;

  /// The same in a word or two, for under the icon.
  final String name;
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
    return NamedButton(
      label: label,
      name: name,
      picked: picked,
      isFilled: true,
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
      label: const Text('Stroke eraser'),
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
/// language must be downloaded first, that's asked at once.
class AutoTextChip extends StatefulWidget {
  const AutoTextChip({super.key, required this.viewModel});

  final EditorViewModel viewModel;

  @override
  State<AutoTextChip> createState() => _AutoTextChipState();
}

class _AutoTextChipState extends State<AutoTextChip> {
  /// Whether it's being turned on, so a second tap doesn't ask twice.
  bool _turningOn = false;

  Future<void> _switch(bool on) async {
    if (!on) return widget.viewModel.setAutoText(false);
    if (_turningOn) return;
    _turningOn = true;
    await turnOnAutoText(context, widget.viewModel);
    _turningOn = false;
  }

  @override
  Widget build(BuildContext context) => FilterChip(
    label: const Text('Handwriting to text'),
    selected: widget.viewModel.textPreferences.auto,
    onSelected: _switch,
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
            Text('Stabilization', style: text.bodyMedium),
            Expanded(
              child: Slider(
                value: amount,
                divisions: 10,
                label: describe(amount),
                semanticFormatterCallback: (value) =>
                    '${tool.label} stabilization ${describe(value)}',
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
