import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../domain/models/tool_bar_preferences.dart';
import '../../../domain/models/tool_preferences.dart';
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

extension on ToolBarButton {
  String get label => tool?.label ?? shortcut!.label;
  IconData get icon => tool?.icon ?? shortcut!.icon;
}

/// Where the tool bar is and which buttons it has, in what order, [place]
/// being where it is now. Changes show at once.
Future<void> showToolBarSheet(
  BuildContext context,
  EditorViewModel viewModel, {
  required ToolBarPlace place,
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
    ),
  ),
);

class _ToolBarChoices extends StatelessWidget {
  const _ToolBarChoices({required this.viewModel, required this.place});

  final EditorViewModel viewModel;
  final ToolBarPlace place;

  List<ToolBarButton> get _buttons => viewModel.toolBar.buttons;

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
    final offBar = [
      for (final tool in EditorTool.values)
        if (!buttons.contains(ToolBarButton.tool(tool)))
          ToolBarButton.tool(tool),
      for (final shortcut in ToolBarShortcut.values)
        if (!buttons.contains(ToolBarButton.shortcut(shortcut)))
          ToolBarButton.shortcut(shortcut),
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
        padding: const EdgeInsets.only(bottom: 16),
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
          return ListTile(
            key: ValueKey(button.id),
            contentPadding: const EdgeInsets.only(left: 24, right: 8),
            leading: Icon(button.icon),
            title: Text(button.label),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  tooltip: 'Take ${button.label} off',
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
                      semanticLabel: 'Move ${button.label}',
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
                        avatar: Icon(button.icon),
                        label: Text(button.label),
                        onPressed: () =>
                            viewModel.setToolBarButtons([...buttons, button]),
                      ),
                  ],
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
