import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../settings/view_models/settings_view_model.dart';
import '../app_part.dart';

/// The app's menu on phones, opened with ☰ on the home screen. On tablets it's
/// always there: `SideMenu`.
class AppMenu extends StatelessWidget {
  const AppMenu({super.key, required this.screen});

  /// The home screen's context, which opens what's picked.
  final BuildContext screen;

  /// The parts with a line below them.
  static const _lineAfter = {AppPart.schedule, AppPart.calculator};

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final backupFails = context.watch<SettingsViewModel>().backupFails;
    return Drawer(
      child: SafeArea(
        child: ListView(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
              child: Text('LockIn Z', style: theme.textTheme.titleLarge),
            ),
            for (final part in AppPart.values) ...[
              ListTile(
                leading: Icon(part.icon),
                title: Text(part.label),
                // Settings leads to what's wrong with it.
                trailing: part == AppPart.settings && backupFails
                    ? Icon(
                        LucideIcons.triangleAlert,
                        color: theme.colorScheme.error,
                        semanticLabel: "The last backup didn't work",
                      )
                    : null,
                selected: part == AppPart.notebooks,
                // Where you are is marked by a tint; its words stay dark.
                selectedColor: theme.colorScheme.onSurface,
                selectedTileColor: theme.colorScheme.secondaryContainer,
                shape: const StadiumBorder(),
                // Closes the menu, then opens it from the screen under that.
                onTap: () {
                  Navigator.of(context).pop();
                  if (part != AppPart.notebooks && screen.mounted) {
                    part.open(screen);
                  }
                },
              ),
              if (_lineAfter.contains(part))
                const Divider(indent: 16, endIndent: 16, height: 9),
            ],
          ],
        ),
      ),
    );
  }
}
