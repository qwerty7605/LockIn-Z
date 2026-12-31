import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../routing/routes.dart';
import '../calculator/view_models/calculator_view_model.dart';
import '../timer/widgets/study_timer.dart';

/// The parts of the app, in the order its menu has them: notebooks and what's
/// planned, what helps with studying, and then what's rarely needed. What's
/// set up once is in Settings, so all of them fit a phone's screen.
enum AppPart {
  notebooks('Notebooks', LucideIcons.notebook, path: Routes.notebooks),
  calendar('Calendar', LucideIcons.calendarDays, path: Routes.plannerPath),
  schedule(
    'Class schedule',
    LucideIcons.calendarRange,
    path: Routes.schedulePath,
  ),
  flashcards('Flashcards', LucideIcons.layers, path: Routes.flashcardsPath),
  timer('Study timer', LucideIcons.timer),
  statistics('Statistics', LucideIcons.chartColumn, path: Routes.statsPath),
  friends('Study with friends', LucideIcons.users, path: Routes.friendsPath),
  calculator('Calculator', LucideIcons.calculator),
  recentlyDeleted('Recently deleted', LucideIcons.trash2, path: Routes.binPath),
  settings('Settings', LucideIcons.settings, path: Routes.settingsPath),
  help(
    'Help and feedback',
    LucideIcons.circleQuestionMark,
    path: Routes.helpPath,
  );

  const AppPart(this.label, this.icon, {this.path});

  final String label;
  final IconData icon;

  /// Where its page is; null for what opens over the page that shows.
  final String? path;

  /// Opens it from the page that [context] is on.
  void open(BuildContext context) => switch (this) {
    timer => unawaited(showStudyTimer(context)),
    calculator => unawaited(context.read<CalculatorViewModel>().open()),
    _ => context.go(path!),
  };
}
