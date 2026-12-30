import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../routing/routes.dart';
import '../../calculator/view_models/calculator_view_model.dart';
import '../../timer/widgets/study_timer.dart';

/// The app's menu, opened with ☰ on the home screen: notebooks and what's
/// planned, what helps with studying, and then what's rarely needed. What's
/// set up once is in Settings, so all of it fits a phone's screen.
class AppMenu extends StatelessWidget {
  const AppMenu({super.key, required this.screen, this.backupFails = false});

  /// The home screen's context, which opens what's picked.
  final BuildContext screen;

  /// Whether the last backup on this device failed, so the user should look:
  /// Settings leads there.
  final bool backupFails;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // Closes the menu, then opens [then] from the screen under it.
    void close(void Function(BuildContext context) then) {
      Navigator.of(context).pop();
      if (screen.mounted) then(screen);
    }

    Widget item(
      IconData icon,
      String label,
      void Function(BuildContext context) open, {
      bool here = false,
      Widget? trailing,
    }) => ListTile(
      leading: Icon(icon),
      title: Text(label),
      trailing: trailing,
      selected: here,
      // Where you are is marked by a tint; its words stay dark.
      selectedColor: theme.colorScheme.onSurface,
      selectedTileColor: theme.colorScheme.secondaryContainer,
      shape: const StadiumBorder(),
      onTap: () => close(open),
    );

    const line = Divider(indent: 16, endIndent: 16, height: 9);
    return Drawer(
      child: SafeArea(
        child: ListView(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
              child: Text('LockIn Z', style: theme.textTheme.titleLarge),
            ),
            item(LucideIcons.notebook, 'Notebooks', (_) {}, here: true),
            item(
              LucideIcons.calendarDays,
              'Calendar',
              (context) => context.go(Routes.plannerPath),
            ),
            item(
              LucideIcons.calendarRange,
              'Class schedule',
              (context) => context.go(Routes.schedulePath),
            ),
            line,
            item(
              LucideIcons.layers,
              'Flashcards',
              (context) => context.go(Routes.flashcardsPath),
            ),
            item(LucideIcons.timer, 'Study timer', showStudyTimer),
            item(
              LucideIcons.chartColumn,
              'Time studied',
              (context) => context.go(Routes.statsPath),
            ),
            item(
              LucideIcons.users,
              'Study with friends',
              (context) => context.go(Routes.friendsPath),
            ),
            item(
              LucideIcons.calculator,
              'Calculator',
              (context) =>
                  unawaited(context.read<CalculatorViewModel>().open()),
            ),
            line,
            item(
              LucideIcons.trash2,
              'Recently deleted',
              (context) => context.go(Routes.binPath),
            ),
            item(
              LucideIcons.settings,
              'Settings',
              (context) => context.go(Routes.settingsPath),
              trailing: backupFails
                  ? Icon(
                      LucideIcons.triangleAlert,
                      color: theme.colorScheme.error,
                      semanticLabel: "The last backup didn't work",
                    )
                  : null,
            ),
            item(
              LucideIcons.circleQuestionMark,
              'Help and feedback',
              (context) => context.go(Routes.helpPath),
            ),
          ],
        ),
      ),
    );
  }
}
