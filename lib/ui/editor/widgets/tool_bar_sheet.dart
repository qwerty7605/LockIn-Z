import 'dart:math' as math;

import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../domain/models/ready_made_tool_bar.dart';
import '../../../domain/models/tool_bar_preferences.dart';
import '../../../domain/models/tool_bars.dart';
import '../../../domain/models/tool_preferences.dart';
import '../../core/ask.dart';
import '../../core/choice_bar.dart';
import '../../core/color_choice.dart';
import '../../core/layout/window_size.dart';
import '../../core/readable_color.dart';
import '../../core/sheet.dart';
import '../view_models/editor_view_model.dart';
import 'drawing_settings.dart';
import 'tool_bar.dart';

extension on ToolBarPlace {
  String get label => switch (this) {
    ToolBarPlace.top => 'Top',
    ToolBarPlace.bottom => 'Bottom',
    ToolBarPlace.left => 'Left',
    ToolBarPlace.right => 'Right',
    ToolBarPlace.floating => 'Floating',
  };

  IconData get icon => switch (this) {
    ToolBarPlace.top => LucideIcons.panelTop,
    ToolBarPlace.bottom => LucideIcons.panelBottom,
    ToolBarPlace.left => LucideIcons.panelLeft,
    ToolBarPlace.right => LucideIcons.panelRight,
    ToolBarPlace.floating => LucideIcons.move,
  };
}

extension on ReadyMadeToolBar {
  String get label => switch (this) {
    ReadyMadeToolBar.standard => 'Standard',
    ReadyMadeToolBar.math => 'Math',
    ReadyMadeToolBar.reading => 'Reading',
    ReadyMadeToolBar.drawing => 'Drawing',
  };

  IconData get icon => switch (this) {
    ReadyMadeToolBar.standard => LucideIcons.notebookPen,
    ReadyMadeToolBar.math => LucideIcons.sigma,
    ReadyMadeToolBar.reading => LucideIcons.bookOpenText,
    ReadyMadeToolBar.drawing => LucideIcons.palette,
  };
}

/// Everything that can go on a tool bar, by what it's for.
const _groups = <String, List<ToolBarButton>>{
  'Writing and drawing': [
    ToolBarButton.tool(EditorTool.pen),
    ToolBarButton.tool(EditorTool.pencil),
    ToolBarButton.tool(EditorTool.brush),
    ToolBarButton.tool(EditorTool.highlighter),
    ToolBarButton.tool(EditorTool.eraser),
    ToolBarButton.tool(EditorTool.tape),
    ToolBarButton.tool(EditorTool.shapes),
    ToolBarButton.tool(EditorTool.lasso),
    ToolBarButton.tool(EditorTool.text),
    ToolBarButton.tool(EditorTool.laser),
    ToolBarButton.shortcut(ToolBarShortcut.zoomBox),
  ],
  'Geometry': [
    ToolBarButton.shortcut(ToolBarShortcut.ruler),
    ToolBarButton.shortcut(ToolBarShortcut.protractor),
    ToolBarButton.shortcut(ToolBarShortcut.compass),
  ],
  'Add to page': [
    ToolBarButton.shortcut(ToolBarShortcut.takePhoto),
    ToolBarButton.shortcut(ToolBarShortcut.insertImage),
    ToolBarButton.shortcut(ToolBarShortcut.pasteImage),
    ToolBarButton.shortcut(ToolBarShortcut.stickers),
    ToolBarButton.shortcut(ToolBarShortcut.note),
    ToolBarButton.shortcut(ToolBarShortcut.table),
    ToolBarButton.shortcut(ToolBarShortcut.link),
  ],
  'Pages': [
    ToolBarButton.shortcut(ToolBarShortcut.addPage),
    ToolBarButton.shortcut(ToolBarShortcut.pages),
    ToolBarButton.shortcut(ToolBarShortcut.pageDesigns),
    ToolBarButton.shortcut(ToolBarShortcut.paper),
    ToolBarButton.shortcut(ToolBarShortcut.scanPages),
    ToolBarButton.shortcut(ToolBarShortcut.find),
    ToolBarButton.shortcut(ToolBarShortcut.exportPdf),
    ToolBarButton.shortcut(ToolBarShortcut.sharePage),
  ],
  'Study and more': [
    ToolBarButton.shortcut(ToolBarShortcut.study),
    ToolBarButton.shortcut(ToolBarShortcut.studyTimer),
    ToolBarButton.shortcut(ToolBarShortcut.readAloud),
    ToolBarButton.shortcut(ToolBarShortcut.recordings),
    ToolBarButton.shortcut(ToolBarShortcut.calculator),
    ToolBarButton.shortcut(ToolBarShortcut.openAnother),
    ToolBarButton.shortcut(ToolBarShortcut.undo),
    ToolBarButton.shortcut(ToolBarShortcut.redo),
  ],
};

/// The pages of the sheet.
enum _Page {
  add('Add tools'),
  arrange('Arrange'),
  settings('Settings');

  const _Page(this.label);

  final String label;
}

/// Opens what can go on the tool bar [which], to put there or take off with a
/// tap, or to fill it at once with a ready-made one. Its second page has where
/// the bar is, the order of what's on it, and
/// whether there's a second bar, and its last one how the tools write and
/// draw. The first bar is at [usualPlace] until the user picks another.
/// [wideBar] is whether the screen has room for a long bar along its top or
/// bottom, as tablets do, and [canAdd] whether a shortcut works on this
/// device. Changes show at once.
Future<void> showToolBarSheet(
  BuildContext context,
  EditorViewModel viewModel, {
  required WhichToolBar which,
  required ToolBarPlace usualPlace,
  required bool wideBar,
  required bool Function(ToolBarShortcut shortcut) canAdd,
}) => showSheet<void>(
  context,
  // Eight tools fit side by side on a tablet.
  constraints: const BoxConstraints(maxWidth: 760),
  builder: (context) => ListenableBuilder(
    listenable: viewModel,
    builder: (context, _) => _ToolBarSheet(
      viewModel: viewModel,
      which: which,
      usualPlace: usualPlace,
      wideBar: wideBar,
      canAdd: canAdd,
    ),
  ),
);

class _ToolBarSheet extends StatefulWidget {
  const _ToolBarSheet({
    required this.viewModel,
    required this.which,
    required this.usualPlace,
    required this.wideBar,
    required this.canAdd,
  });

  final EditorViewModel viewModel;
  final WhichToolBar which;
  final ToolBarPlace usualPlace;
  final bool wideBar;
  final bool Function(ToolBarShortcut shortcut) canAdd;

  @override
  State<_ToolBarSheet> createState() => _ToolBarSheetState();
}

class _ToolBarSheetState extends State<_ToolBarSheet> {
  _Page _page = _Page.add;

  FavoritePen? _pen(ToolBarButton button) {
    for (final pen in widget.viewModel.favoritePens) {
      if (pen.id == button.favorite) return pen;
    }
    return null;
  }

  ToolBars get _bars => widget.viewModel.toolBars;
  ToolBarPreferences get _bar => _bars.at(widget.which);

  ToolBarPlace _place(WhichToolBar which) =>
      _bars.places(widget.usualPlace)[which] ?? widget.usualPlace;

  /// Whether the bar [which] has the picked tool's colors and sizes.
  bool _hasColors(WhichToolBar which) =>
      _bars.at(which).quickPicks ??
      (widget.wideBar &&
          switch (_place(which)) {
            ToolBarPlace.top || ToolBarPlace.bottom => true,
            _ => false,
          });

  /// The bar's buttons, but for favorites deleted elsewhere, as by
  /// restoring a backup.
  List<ToolBarButton> get _buttons => [
    for (final button in _bar.buttons)
      if (button.favorite == null || _pen(button) != null) button,
  ];

  void _setButtons(List<ToolBarButton> buttons) =>
      widget.viewModel.setToolBarButtons(widget.which, buttons);

  /// Puts [button] on this bar or takes it off. Null if it has to stay where
  /// it is, as the first bar's last tool to write with.
  VoidCallback? _onTap(ToolBarButton button) {
    final on = _buttons;
    final next = on.contains(button)
        ? [
            for (final other in on)
              if (other != button) other,
          ]
        : [...on, button];
    return widget.viewModel.toolBars.withButtons(widget.which, next) == null
        ? null
        : () => _setButtons(next);
  }

  /// Fills this bar with [set], in place of what's on it. That's asked first
  /// if the user arranged it.
  Future<void> _useReadyMade(ReadyMadeToolBar set) async {
    final which = widget.which;
    final isTheirs =
        _buttons.isNotEmpty &&
        _bars.readyMadeOn(which, works: widget.canAdd) == null;
    if (isTheirs) {
      final replace = await ask(
        context,
        title: 'Replace your toolbar?',
        text: 'The buttons you picked, and their order, will be replaced.',
        yes: 'Replace',
      );
      if (!replace || !mounted) return;
    }
    widget.viewModel.setToolBarsFilled(
      _bars.withReadyMade(
        set,
        which,
        works: widget.canAdd,
        colorsElsewhere: _bars.shown.any(
          (other) => other != which && _hasColors(other),
        ),
      ),
    );
  }

  void _switchSecond(bool on) {
    // This one is about to go.
    if (widget.which == WhichToolBar.second) Navigator.pop(context);
    widget.viewModel.setSecondToolBar(on);
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    // As high for all pages, so what's under the finger stays there.
    height: math.min(
      _mostHeight,
      MediaQuery.sizeOf(context).height * _mostOfScreen,
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SheetTitle(switch (widget.which) {
          WhichToolBar.second => 'Second toolbar',
          WhichToolBar.first when widget.viewModel.toolBars.hasSecond =>
            'First toolbar',
          WhichToolBar.first => 'Toolbar',
        }),
        Padding(
          padding: const EdgeInsets.fromLTRB(sheetMargin, 4, sheetMargin, 8),
          child: ChoiceBar(
            choices: {for (final page in _Page.values) page: page.label},
            picked: _page,
            onPicked: (page) => setState(() => _page = page),
          ),
        ),
        Expanded(
          child: switch (_page) {
            _Page.add => _addPage(context),
            _Page.arrange => _arrangePage(context),
            _Page.settings => DrawingSettings(viewModel: widget.viewModel),
          },
        ),
      ],
    ),
  );

  /// How high the first page is at least for its text to stay in sight.
  static const _roomForText = 320.0;
  static const _mostHeight = 860.0;
  static const _mostOfScreen = 0.85;

  Widget _addPage(BuildContext context) {
    final theme = Theme.of(context);
    final viewModel = widget.viewModel;
    final bars = _bars;
    final sets = [
      for (final set in ReadyMadeToolBar.values)
        if (bars.broughtBy(set, widget.which, works: widget.canAdd).isNotEmpty)
          set,
    ];
    final setNow = bars.readyMadeOn(widget.which, works: widget.canAdd);
    final groups = {
      for (final MapEntry(key: name, value: buttons) in _groups.entries)
        name: [
          for (final button in buttons)
            if (button.shortcut == null || widget.canAdd(button.shortcut!))
              button,
        ],
      'Favorite pens': [
        for (final pen in viewModel.favoritePens)
          ToolBarButton.favorite(pen.id),
      ],
    };
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = _TileSize.of(
          context,
          constraints.maxWidth - 2 * sheetMargin,
          [
            for (final set in sets) set.label,
            for (final group in groups.values)
              for (final button in group) _label(button),
          ],
        ).size;
        List<Widget> group(
          String name,
          List<_ToolTile> tiles, {
          double above = 16,
        }) => [
          if (tiles.isNotEmpty) ...[
            Padding(
              padding: EdgeInsets.only(top: above, bottom: 8),
              child: Text(name, style: theme.textTheme.titleMedium),
            ),
            Wrap(
              spacing: _TileSize.gap,
              runSpacing: _TileSize.gap,
              children: [
                for (final tile in tiles)
                  SizedBox.fromSize(size: size, child: tile),
              ],
            ),
          ],
        ];
        final tapping = Text(
          bars.hasSecond
              ? 'Tap a tool to put it on this toolbar, or to take it off. '
                    'The number says which toolbar it is on now.'
              : 'Tap a tool to put it on the toolbar, or to take it off.',
          style: theme.textTheme.bodyMedium,
        );
        // It stays in sight, as a tap on *Take a photo* takes one everywhere
        // else. Only on a phone on its side it would leave no room for tools.
        final staysInSight = constraints.maxHeight >= _roomForText;
        final tiles = ListView(
          padding: EdgeInsets.fromLTRB(
            sheetMargin,
            4,
            sheetMargin,
            16 + coveredBottom(context),
          ),
          children: [
            if (!staysInSight) ...[tapping, const SizedBox(height: 16)],
            ...group('Ready-made toolbars', above: 0, [
              for (final set in sets)
                _ToolTile(
                  icon: Icon(set.icon),
                  label: set.label,
                  isOn: set == setNow,
                  onTap: set == setNow ? null : () => _useReadyMade(set),
                ),
            ]),
            for (final (i, MapEntry(key: name, value: buttons))
                in groups.entries.indexed)
              ...group(name, above: i == 0 && sets.isEmpty ? 0 : 16, [
                for (final button in buttons)
                  _ToolTile(
                    icon: _icon(button),
                    label: _label(button),
                    isOn: bars.placeOf(button) == widget.which,
                    number: !bars.hasSecond
                        ? null
                        : switch (bars.placeOf(button)) {
                            WhichToolBar.first => 1,
                            WhichToolBar.second => 2,
                            null => null,
                          },
                    onTap: _onTap(button),
                  ),
              ]),
          ],
        );
        if (!staysInSight) return tiles;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                sheetMargin,
                0,
                sheetMargin,
                12,
              ),
              child: tapping,
            ),
            Expanded(child: tiles),
          ],
        );
      },
    );
  }

  Widget _arrangePage(BuildContext context) {
    final theme = Theme.of(context);
    final viewModel = widget.viewModel;
    final place = _place(widget.which);
    final buttons = _buttons;
    final pens = viewModel.favoritePens;
    Widget heading(String text) => Padding(
      padding: const EdgeInsets.fromLTRB(sheetMargin, 16, sheetMargin, 4),
      child: Text(text, style: theme.textTheme.titleMedium),
    );
    return ReorderableListView.builder(
      buildDefaultDragHandles: false,
      padding: EdgeInsets.only(bottom: 16 + coveredBottom(context)),
      header: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          heading('Where'),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: sheetMargin),
            child: Wrap(
              spacing: 8,
              children: [
                for (final option in ToolBarPlace.values)
                  ChoiceChip(
                    avatar: Icon(option.icon),
                    label: Text(option.label),
                    selected: option == place,
                    onSelected: (_) => viewModel.setToolBar(
                      widget.which,
                      _bar.copyWith(place: option),
                    ),
                  ),
              ],
            ),
          ),
          if (place == ToolBarPlace.floating)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                sheetMargin,
                8,
                sheetMargin,
                0,
              ),
              child: Text(
                'Drag it anywhere by its dotted handle. Tap the handle to '
                'turn it.',
                style: theme.textTheme.bodyMedium,
              ),
            ),
          SwitchListTile(
            title: const Text('Names under the icons'),
            subtitle: const Text(
              "Also at the top of the notebook. Without them there's room for "
              'more icons.',
            ),
            value: viewModel.iconNames,
            onChanged: viewModel.setIconNames,
          ),
          SwitchListTile(
            title: const Text('Colors and sizes on the toolbar'),
            subtitle: const Text(
              "The picked tool's colors and saved sizes, after its "
              'buttons, to change with one tap.',
            ),
            value: _hasColors(widget.which),
            onChanged: (on) => viewModel.setToolBar(
              widget.which,
              _bar.copyWith(quickPicks: on),
            ),
          ),
          SwitchListTile(
            title: const Text('Second toolbar'),
            subtitle: const Text(
              'Room for more tools. Each toolbar has its own + to fill it.',
            ),
            value: viewModel.toolBars.hasSecond,
            onChanged: _switchSecond,
          ),
          heading('Buttons'),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: sheetMargin),
            child: Text(switch (widget.which) {
              _ when buttons.isEmpty => 'None yet. "Add tools" has them all.',
              WhichToolBar.first =>
                'After the hand, in this order. Drag one by its handle to '
                    'move it.',
              WhichToolBar.second =>
                'In this order. Drag one by its handle to move it.',
            }, style: theme.textTheme.bodyMedium),
          ),
        ],
      ),
      itemCount: buttons.length,
      onReorderItem: (from, to) {
        final moved = [...buttons];
        moved.insert(to, moved.removeAt(from));
        _setButtons(moved);
      },
      itemBuilder: (context, i) {
        final button = buttons[i];
        final label = _label(button);
        return ListTile(
          key: ValueKey(button.id),
          contentPadding: sheetRowWithButton,
          leading: _icon(button),
          title: Text(label),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                tooltip:
                    'Take ${button.favorite == null ? label : 'this favorite'} '
                    'off',
                onPressed: _onTap(button),
                icon: const Icon(LucideIcons.circleMinus),
              ),
              ReorderableDragStartListener(
                index: i,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Icon(
                    LucideIcons.gripVertical,
                    semanticLabel: 'Move $label',
                  ),
                ),
              ),
            ],
          ),
        );
      },
      footer: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (pens.isNotEmpty) ...[
            heading('Favorite pens'),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: sheetMargin),
              child: Text(
                'Saved from a pen\'s options with the star. Deleting one '
                'takes it off the toolbar too.',
                style: theme.textTheme.bodyMedium,
              ),
            ),
            for (final pen in pens)
              ListTile(
                contentPadding: sheetRowWithButton,
                leading: _PenSwatch(pen),
                title: Text(favoritePenName(pen)),
                trailing: IconButton(
                  tooltip: 'Delete ${favoritePenName(pen)}',
                  onPressed: () => viewModel.deleteFavoritePen(pen.id),
                  icon: const Icon(LucideIcons.trash2),
                ),
              ),
          ],
        ],
      ),
    );
  }

  String _label(ToolBarButton button) =>
      button.tool?.label ??
      button.shortcut?.label ??
      switch (_pen(button)) {
        final pen? => favoritePenName(pen),
        null => 'Favorite pen',
      };

  Widget _icon(ToolBarButton button) => switch (_pen(button)) {
    final pen? => _PenSwatch(pen),
    null => Icon(
      button.tool?.icon ?? button.shortcut?.icon ?? LucideIcons.star,
    ),
  };
}

/// How big the tiles of the tools are: all the same, as many side by side as
/// are easy to read, in rows that fill the width.
class _TileSize {
  const _TileSize(this.size);

  /// For tiles with [labels] in [width].
  factory _TileSize.of(
    BuildContext context,
    double width,
    List<String> labels,
  ) {
    final scaler = MediaQuery.textScalerOf(context);
    double each(int across) => (width - (across - 1) * gap) / across;
    final painters = [
      for (final label in labels)
        TextPainter(
          text: TextSpan(text: label, style: _ToolTile.styleOf(context)),
          textAlign: TextAlign.center,
          textScaler: scaler,
          textDirection: Directionality.of(context),
        )..layout(),
    ];
    // Wide enough for the longest word, which would break in two otherwise.
    final least = painters.fold(
      scaler.scale(_least),
      (least, painter) => math.max(
        least,
        painter.minIntrinsicWidth.ceilToDouble() + 2 * _ToolTile.side,
      ),
    );
    final across = const [
      8,
      4,
      3,
      2,
    ].firstWhere((many) => each(many).floor() >= least, orElse: () => 1);
    var highest = 0.0;
    for (final painter in painters) {
      painter.layout(
        maxWidth: math.max(
          0,
          each(across).floorToDouble() - 2 * _ToolTile.side,
        ),
      );
      highest = math.max(highest, painter.height);
      painter.dispose();
    }
    return _TileSize(
      // Rounded down, so that a row never holds one less.
      Size(each(across).floorToDouble(), highest + _ToolTile.aroundWords),
    );
  }

  final Size size;

  static const gap = 8.0;

  /// The narrowest a tile gets, with words of the usual size.
  static const _least = 70.0;
}

/// A tool to put on the bar or take off, with a tick while it's there. With
/// two bars it has the [number] of the one it's on instead. It stays as big
/// either way.
class _ToolTile extends StatelessWidget {
  const _ToolTile({
    required this.icon,
    required this.label,
    required this.isOn,
    this.number,
    required this.onTap,
  });

  final Widget icon;
  final String label;
  final bool isOn;
  final int? number;
  final VoidCallback? onTap;

  /// Beside the words.
  static const side = 2.0;

  /// What a tile has above, between and under its icon and words.
  static const aroundWords = _above + _iconSize + _between + _under;
  static const _above = 12.0;
  static const _iconSize = 28.0;
  static const _between = 6.0;
  static const _under = 10.0;

  /// Set close, so that the longest words fit beside each other on a phone.
  static TextStyle? styleOf(BuildContext context) =>
      Theme.of(context).textTheme.bodySmall?.copyWith(letterSpacing: 0);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Semantics(
      container: true,
      button: true,
      selected: isOn,
      hint: number != null && !isOn ? 'On the other toolbar' : null,
      child: Material(
        color: isOn ? colors.secondaryContainer : Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(
            color: isOn ? colors.secondaryContainer : colors.outlineVariant,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Stack(
            children: [
              Positioned.fill(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(side, _above, side, 0),
                  child: Column(
                    children: [
                      SizedBox(
                        height: _iconSize,
                        child: IconTheme.merge(
                          data: IconThemeData(color: colors.onSurfaceVariant),
                          child: Center(child: icon),
                        ),
                      ),
                      const SizedBox(height: _between),
                      Text(
                        label,
                        textAlign: TextAlign.center,
                        style: styleOf(context),
                      ),
                    ],
                  ),
                ),
              ),
              if (number case final number?)
                Positioned(
                  top: 4,
                  right: 8,
                  child: ExcludeSemantics(
                    child: Text('$number', style: theme.textTheme.labelMedium),
                  ),
                )
              else if (isOn)
                Positioned(
                  top: 6,
                  right: 6,
                  child: Icon(
                    LucideIcons.check,
                    size: 14,
                    color: colors.onSecondaryContainer,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// [pen]'s tool on a dot of its color.
class _PenSwatch extends StatelessWidget {
  const _PenSwatch(this.pen);

  final FavoritePen pen;

  @override
  Widget build(BuildContext context) {
    final color = Color(pen.color);
    return Container(
      width: 28,
      height: 28,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        border: Border.all(
          color: sampleEdge(color, Theme.of(context).colorScheme),
        ),
      ),
      child: Icon(pen.tool.icon, size: 16, color: textOn(color)),
    );
  }
}
