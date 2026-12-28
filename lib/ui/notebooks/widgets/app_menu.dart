import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../data/repositories/plan_repository.dart';
import '../../../routing/routes.dart';
import '../../app_lock/view_models/app_lock_view_model.dart';
import '../../app_lock/widgets/app_lock_sheet.dart';
import '../../calculator/widgets/calculator_sheet.dart';
import '../../home_widgets/widgets/home_widgets_sheet.dart';
import '../../timer/widgets/study_timer.dart';
import 'label_widgets.dart';

/// The app's menu, opened with ☰ on the home screen: the parts of the app
/// first, then what's set up once: labels, the app's look, home screen
/// widgets, the app's lock, backups, storage and what the AI used, or the
/// plans that pay for it once those count; and help last.
class AppMenu extends StatelessWidget {
  const AppMenu({super.key, required this.screen, this.backupFails = false});

  /// The home screen's context, which opens what's picked.
  final BuildContext screen;

  /// Whether the last backup on this device failed, so the user should look.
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

    return Drawer(
      child: SafeArea(
        child: ListView(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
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
            item(
              LucideIcons.layers,
              'Flashcards',
              (context) => context.go(Routes.flashcardsPath),
            ),
            item(LucideIcons.timer, 'Study timer', showStudyTimer),
            item(LucideIcons.calculator, 'Calculator', showCalculator),
            item(
              LucideIcons.chartColumn,
              'Study time',
              (context) => context.go(Routes.statsPath),
            ),
            item(
              LucideIcons.users,
              'Study with friends',
              (context) => context.go(Routes.friendsPath),
            ),
            item(
              LucideIcons.trash2,
              'Recently deleted',
              (context) => context.go(Routes.binPath),
            ),
            const Divider(indent: 16, endIndent: 16, height: 24),
            item(LucideIcons.tags, 'Labels', showLabelEditor),
            item(
              LucideIcons.palette,
              'Colors and words',
              (context) => context.go(Routes.lookPath),
            ),
            item(
              LucideIcons.layoutGrid,
              'Home screen widgets',
              showHomeWidgetsSheet,
            ),
            if (context.read<AppLockViewModel>().isSupported)
              item(LucideIcons.lock, 'App lock', showAppLockSheet),
            item(
              LucideIcons.archive,
              'Backup',
              (context) => context.go(Routes.backupPath),
              trailing: backupFails
                  ? Icon(
                      LucideIcons.triangleAlert,
                      color: theme.colorScheme.error,
                      semanticLabel: "The last backup didn't work",
                    )
                  : null,
            ),
            item(
              LucideIcons.hardDrive,
              'Storage',
              (context) => context.go(Routes.storagePath),
            ),
            if (context.watch<PlanRepository>().plans.isOn)
              item(
                LucideIcons.sparkles,
                'Plans',
                (context) => context.go(Routes.plansPath),
              )
            else
              item(
                LucideIcons.sparkles,
                'AI usage',
                (context) => context.go(Routes.aiPath),
              ),
            const Divider(indent: 16, endIndent: 16, height: 24),
            item(
              LucideIcons.circleQuestionMark,
              'Help',
              (context) => context.go(Routes.helpPath),
            ),
            item(
              LucideIcons.messageSquareText,
              'Send feedback',
              (context) => context.go(Routes.reportPath),
            ),
          ],
        ),
      ),
    );
  }
}
