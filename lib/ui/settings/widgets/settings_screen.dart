import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../data/repositories/ai_repository.dart';
import '../../../data/repositories/plan_repository.dart';
import '../../../domain/models/app_lock.dart';
import '../../../routing/routes.dart';
import '../../alarms/widgets/alarms_sheet.dart';
import '../../app_lock/view_models/app_lock_view_model.dart';
import '../../app_lock/widgets/app_lock_sheet.dart';
import '../../core/layout/window_size.dart';
import '../../core/screen_title.dart';
import '../../core/section_heading.dart';
import '../../flashcards/widgets/flashcard_reminder.dart';
import '../../home_widgets/widgets/home_widgets_sheet.dart';
import '../view_models/settings_view_model.dart';
import 'writing_settings_sheet.dart';

/// What's set up once and rarely looked at again, under headings, so the ☰
/// menu has only the parts of the app. Each says what it does, or how it is.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final appLock = context.watch<AppLockViewModel>();
    final backupFails = context.watch<SettingsViewModel>().backupFails;
    final hasPlans = context.watch<PlanRepository>().plans.isOn;
    final showsCosts = context.read<AiRepository>().showsCosts;
    final colors = Theme.of(context).colorScheme;
    final device = deviceName(context);
    return Scaffold(
      appBar: AppBar(title: const ScreenTitle('Settings')),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24) + rowMargins(context),
        children: [
          const SectionHeading('General'),
          _Row(
            icon: LucideIcons.palette,
            title: 'Appearance',
            about: 'Theme color, light or dark, and text size',
            onTap: () => context.go(Routes.lookPath),
          ),
          _Row(
            icon: LucideIcons.penLine,
            title: 'Writing and gestures',
            about:
                'Gestures, writing sound, perfect shapes and handwriting to '
                'text',
            onTap: () => showWritingSettingsSheet(context),
          ),
          _Row(
            icon: LucideIcons.layoutGrid,
            title: 'Home screen widgets',
            about:
                "Today's plan, the study timer or your exams on your "
                "$device's home screen",
            onTap: () => showHomeWidgetsSheet(context),
          ),
          const SectionHeading('Reminders'),
          _Row(
            icon: LucideIcons.alarmClock,
            title: 'Alarms',
            about: "Their sound, a test, and help when they don't ring",
            onTap: () => showAlarmsSheet(context),
          ),
          _Row(
            icon: LucideIcons.layers,
            title: 'Flashcard reminder',
            about: 'Once a day, when cards are due',
            onTap: () => showFlashcardReminderSheet(context),
          ),
          const SectionHeading('Your notebooks'),
          _Row(
            icon: LucideIcons.archive,
            title: 'Backup',
            about: backupFails
                ? "The last backup didn't work. Tap to see why."
                : 'Copies on this $device and in Google Drive',
            trailing: backupFails
                ? Icon(LucideIcons.triangleAlert, color: colors.error)
                : null,
            onTap: () => context.go(Routes.backupPath),
          ),
          _Row(
            icon: LucideIcons.hardDrive,
            title: 'Storage',
            about: 'What takes up room, and what can go',
            onTap: () => context.go(Routes.storagePath),
          ),
          if (appLock.isSupported)
            _Row(
              icon: LucideIcons.lock,
              title: 'App lock',
              about: _lockText(appLock.lock),
              onTap: () => showAppLockSheet(context),
            ),
          if (hasPlans || showsCosts) const SectionHeading('Study tools'),
          if (hasPlans)
            _Row(
              icon: LucideIcons.sparkles,
              title: 'Plans',
              about: 'What you have, and what is left this month',
              onTap: () => context.go(Routes.plansPath),
            ),
          if (showsCosts)
            _Row(
              icon: LucideIcons.receiptText,
              title: 'AI usage',
              about: 'What the study tools cost. Only you see this',
              onTap: () => context.go(Routes.aiPath),
            ),
        ],
      ),
    );
  }

  static String _lockText(AppLock lock) => switch (lock) {
    AppLock(isOn: false) => 'Off',
    AppLock(after: Duration.zero) => 'On, as soon as you leave the app',
    AppLock(:final after) =>
      'On, ${after.inMinutes == 1 ? '1 minute' : '${after.inMinutes} minutes'} '
          'after you leave the app',
  };
}

class _Row extends StatelessWidget {
  const _Row({
    required this.icon,
    required this.title,
    required this.about,
    this.trailing,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String about;
  final Widget? trailing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ListTile(
    leading: Icon(icon),
    title: Text(title),
    subtitle: Text(about),
    trailing: trailing,
    onTap: onTap,
  );
}
