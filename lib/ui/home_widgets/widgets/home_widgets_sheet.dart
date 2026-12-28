import 'dart:async';

import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/layout/window_size.dart';
import '../view_models/home_widgets_view_model.dart';

/// Lists the app's home screen widgets, each with a way to add it.
Future<void> showHomeWidgetsSheet(BuildContext context) =>
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) => ChangeNotifierProvider(
        create: (context) => HomeWidgetsViewModel(repository: context.read()),
        child: const _HomeWidgetsSheet(),
      ),
    );

class _HomeWidgetsSheet extends StatelessWidget {
  const _HomeWidgetsSheet();

  static const _about = {
    HomeScreenWidgetKind.today: (
      LucideIcons.calendarCheck,
      'Today',
      "Today's plan and the time you studied.",
    ),
    HomeScreenWidgetKind.timer: (
      LucideIcons.timer,
      'Study timer',
      'The time left, with a button to start or pause it without opening '
          'the app.',
    ),
    HomeScreenWidgetKind.exams: (
      LucideIcons.graduationCap,
      'Exam countdown',
      'Days left to your next exams in the calendar.',
    ),
  };

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<HomeWidgetsViewModel>();
    final theme = Theme.of(context);
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Home screen widgets', style: theme.textTheme.titleLarge),
            const SizedBox(height: 8),
            Text(
              "Put a part of LockIn Z on your ${deviceName(context)}'s home "
              'screen.',
              style: theme.textTheme.bodyMedium,
            ),
            const SizedBox(height: 8),
            for (final kind in HomeScreenWidgetKind.values)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(_about[kind]!.$1),
                title: Text(_about[kind]!.$2),
                subtitle: Text(_about[kind]!.$3),
                trailing: viewModel.canAdd == true
                    ? FilledButton.tonal(
                        onPressed: () => unawaited(viewModel.add(kind)),
                        child: const Text('Add'),
                      )
                    : null,
              ),
            if (viewModel.canAdd == false) ...[
              const SizedBox(height: 8),
              Text(
                'To add one, touch and hold an empty spot on your home '
                'screen, tap Widgets, and find LockIn Z.',
                style: theme.textTheme.bodyMedium,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
