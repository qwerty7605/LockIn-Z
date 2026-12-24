import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../domain/models/tool_bar_preferences.dart';
import '../../../domain/models/tool_preferences.dart';
import '../../core/color_choice.dart';
import '../../core/layout/window_size.dart';
import '../../core/readable_color.dart';
import '../view_models/editor_view_model.dart';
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

/// Where the tool bar is and which buttons it has, in what order, [place]
/// being where it is now. [wideBar] is whether the screen has room for a
/// long bar along its top or bottom, as tablets do. Changes show at once.
Future<void> showToolBarSheet(
  BuildContext context,
  EditorViewModel viewModel, {
  required ToolBarPlace place,
  required bool wideBar,
}) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  useSafeArea: true,
  builder: (context) => ListenableBuilder(
    listenable: viewModel,
    builder: (context, _) => _ToolBarChoices(
      viewModel: viewModel,
      // Until the user picks a place, it's the one the screen picked.
      place: viewModel.toolBar.place ?? place,
      wideBar: wideBar,
    ),
  ),
);

class _ToolBarChoices extends StatelessWidget {
  const _ToolBarChoices({
    required this.viewModel,
    required this.place,
    required this.wideBar,
  });

  final EditorViewModel viewModel;
  final ToolBarPlace place;
  final bool wideBar;

  /// The bar's buttons, but for favorites deleted elsewhere, as by
  /// restoring a backup.
  List<ToolBarButton> get _buttons => [
    for (final button in viewModel.toolBar.buttons)
      if (button.favorite == null || _pen(button) != null) button,
  ];

  FavoritePen? _pen(ToolBarButton button) {
    for (final pen in viewModel.favoritePens) {
      if (pen.id == button.favorite) return pen;
    }
    return null;
  }

  String _label(ToolBarButton button) =>
      button.tool?.label ??
      button.shortcut?.label ??
      switch (_pen(button)) {
        final pen? => 'Favorite: ${favoritePenName(pen)}',
        null => 'Favorite pen',
      };

  Widget _icon(ToolBarButton button) => switch (_pen(button)) {
    final pen? => _PenSwatch(pen),
    null => Icon(
      button.tool?.icon ?? button.shortcut?.icon ?? LucideIcons.star,
    ),
  };

  /// Moves the button at [from] to [to], counted without it.
  void _move(int from, int to) {
    final buttons = [..._buttons];
    buttons.insert(to, buttons.removeAt(from));
    viewModel.setToolBarButtons(buttons);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final buttons = _buttons;
    final tools = buttons.where((button) => button.tool != null).length;
    final pens = viewModel.favoritePens;
    final offBar = [
      for (final tool in EditorTool.values)
        if (!buttons.contains(ToolBarButton.tool(tool)))
          ToolBarButton.tool(tool),
      for (final shortcut in ToolBarShortcut.values)
        if (!buttons.contains(ToolBarButton.shortcut(shortcut)))
          ToolBarButton.shortcut(shortcut),
      for (final pen in pens)
        if (!buttons.contains(ToolBarButton.favorite(pen.id)))
          ToolBarButton.favorite(pen.id),
    ];
    Widget heading(String text) => Padding(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 4),
      child: Text(text, style: theme.textTheme.titleMedium),
    );
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.85,
      ),
      child: ReorderableListView.builder(
        shrinkWrap: true,
        buildDefaultDragHandles: false,
        padding: EdgeInsets.only(bottom: 16 + coveredBottom(context)),
        header: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Text('Toolbar', style: theme.textTheme.titleLarge),
            ),
            heading('Where'),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final option in ToolBarPlace.values)
                    ChoiceChip(
                      // The fill shows which is picked; a tick would cover
                      // the icon.
                      showCheckmark: false,
                      avatar: Icon(option.icon),
                      label: Text(option.label),
                      selected: option == place,
                      onSelected: (_) => viewModel.setToolBar(
                        viewModel.toolBar.copyWith(place: option),
                      ),
                    ),
                ],
              ),
            ),
            if (place == ToolBarPlace.floating)
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
                child: Text(
                  'Drag it anywhere by its dotted handle. Tap the handle to '
                  'turn it.',
                  style: theme.textTheme.bodyMedium,
                ),
              ),
            SwitchListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 24),
              title: const Text('Colors and sizes on the toolbar'),
              subtitle: const Text(
                "The picked tool's colors and saved sizes, after its "
                'buttons, to change with one tap.',
              ),
              value:
                  viewModel.toolBar.quickPicks ??
                  (wideBar &&
                      (place == ToolBarPlace.top ||
                          place == ToolBarPlace.bottom)),
              onChanged: (on) => viewModel.setToolBar(
                viewModel.toolBar.copyWith(quickPicks: on),
              ),
            ),
            heading('Buttons'),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Text(
                'After the hand, in this order. Drag one by its handle to '
                'move it.',
                style: theme.textTheme.bodyMedium,
              ),
            ),
          ],
        ),
        itemCount: buttons.length,
        onReorderItem: _move,
        itemBuilder: (context, i) {
          final button = buttons[i];
          // The bar keeps a tool, so the pages can be written on.
          final canTakeOff = button.tool == null || tools > 1;
          final label = _label(button);
          return ListTile(
            key: ValueKey(button.id),
            contentPadding: const EdgeInsets.only(left: 24, right: 8),
            leading: _icon(button),
            title: Text(label),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  tooltip:
                      'Take ${button.tool?.label ?? button.shortcut?.label ?? 'this favorite'} off',
                  onPressed: canTakeOff
                      ? () => viewModel.setToolBarButtons([
                          for (final other in buttons)
                            if (other != button) other,
                        ])
                      : null,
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
            if (offBar.isNotEmpty) ...[
              heading('More buttons'),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Text(
                  'Tap one to add it at the end.',
                  style: theme.textTheme.bodyMedium,
                ),
              ),
              const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final button in offBar)
                      ActionChip(
                        avatar: _icon(button),
                        label: Text(_label(button)),
                        onPressed: () =>
                            viewModel.setToolBarButtons([...buttons, button]),
                      ),
                  ],
                ),
              ),
            ],
            if (pens.isNotEmpty) ...[
              heading('Favorite pens'),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Text(
                  'Saved from a pen\'s options with the star. Deleting one '
                  'takes it off the toolbar too.',
                  style: theme.textTheme.bodyMedium,
                ),
              ),
              for (final pen in pens)
                ListTile(
                  contentPadding: const EdgeInsets.only(left: 24, right: 8),
                  leading: _PenSwatch(pen),
                  title: Text(favoritePenName(pen)),
                  trailing: IconButton(
                    tooltip: 'Delete ${favoritePenName(pen)}',
                    onPressed: () => viewModel.deleteFavoritePen(pen.id),
                    icon: const Icon(LucideIcons.trash2),
                  ),
                ),
            ],
            const SizedBox(height: 16),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed:
                      _listEquals(buttons, ToolBarPreferences.standardButtons)
                      ? null
                      : () => viewModel.setToolBarButtons(
                          ToolBarPreferences.standardButtons,
                        ),
                  icon: const Icon(LucideIcons.rotateCcw),
                  label: const Text('Back to the usual buttons'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

bool _listEquals(List<ToolBarButton> a, List<ToolBarButton> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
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
