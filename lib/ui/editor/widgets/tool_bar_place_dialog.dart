import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../domain/models/tool_bar_preferences.dart';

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

/// Asks where the tool bar should be, [current] being where it is now.
/// Returns null if the user leaves it.
Future<ToolBarPlace?> showToolBarPlaceDialog(
  BuildContext context, {
  required ToolBarPlace current,
}) => showDialog<ToolBarPlace>(
  context: context,
  builder: (context) => SimpleDialog(
    title: const Text('Toolbar position'),
    children: [
      for (final place in ToolBarPlace.values)
        ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 24),
          selected: place == current,
          leading: Icon(place.icon),
          title: Text(place.label),
          subtitle: place == ToolBarPlace.floating
              ? const Text(
                  'Drag it anywhere by its dotted handle. Tap the handle to '
                  'turn it.',
                )
              : null,
          trailing: place == current ? const Icon(LucideIcons.check) : null,
          onTap: () => Navigator.pop(context, place),
        ),
    ],
  ),
);
