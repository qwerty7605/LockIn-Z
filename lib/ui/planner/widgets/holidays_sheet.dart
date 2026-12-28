import 'dart:async';

import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../domain/models/holiday_settings.dart';
import '../../../domain/models/holidays.dart';
import '../../core/color_choice.dart';
import '../../core/layout/window_size.dart';
import '../view_models/planner_view_model.dart';

/// Opens the choice to show the Philippines' holidays in the planner, which
/// ones, their color, and whether there's class on them.
Future<void> showHolidaysSheet(
  BuildContext context,
  PlannerViewModel viewModel,
) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  useSafeArea: true,
  builder: (context) => ListenableBuilder(
    listenable: viewModel,
    builder: (context, _) => _Holidays(viewModel: viewModel),
  ),
);

/// Opens what [holiday] is, and whether to show it and there's class on it.
/// With [all], it leads to all of them.
Future<void> showHolidaySheet(
  BuildContext context,
  PlannerViewModel viewModel,
  Holiday holiday, {
  bool all = false,
}) async {
  final toAll = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    builder: (context) => ListenableBuilder(
      listenable: viewModel,
      builder: (context, _) =>
          _OneHoliday(viewModel: viewModel, holiday: holiday, all: all),
    ),
  );
  if (toAll == true && context.mounted) {
    await showHolidaysSheet(context, viewModel);
  }
}

class _Holidays extends StatelessWidget {
  const _Holidays({required this.viewModel});

  final PlannerViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final localizations = MaterialLocalizations.of(context);
    final settings = viewModel.holidays;
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    void set(HolidaySettings settings) =>
        unawaited(viewModel.setHolidays(settings));
    return ListView(
      shrinkWrap: true,
      padding: EdgeInsets.fromLTRB(8, 0, 8, 24 + coveredBottom(context)),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Text('Philippine holidays', style: theme.textTheme.titleLarge),
        ),
        SwitchListTile(
          value: settings.on,
          onChanged: (on) => set(settings.copyWith(on: on)),
          title: const Text('Show them in the calendar'),
          subtitle: const Text(
            'Also on planner pages and the Today widget. They work without '
            'internet.',
          ),
        ),
        if (settings.on) ...[
          SwitchListTile(
            value: settings.noClass,
            onChanged: (noClass) => set(settings.copyWith(noClass: noClass)),
            title: const Text('No class on holidays'),
            subtitle: const Text(
              'Classes are crossed out, and their reminders and alarms stay '
              'quiet.',
            ),
          ),
          ListTile(
            title: const Text('Color'),
            trailing: ColorDot(
              color: settings.color,
              size: 28,
              onTap: () => _pickColor(context),
            ),
            onTap: () => _pickColor(context),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
            child: Text('Which ones', style: theme.textTheme.titleMedium),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
            child: Text(
              'Each with its next date. Tap one to say if you have class '
              'then.',
              style: muted,
            ),
          ),
          for (final holiday in viewModel.comingHolidays)
            ListTile(
              title: Text(holiday.name),
              subtitle: Text(
                [
                  '${localizations.formatMediumDate(holiday.date)}, '
                      '${holiday.date.year}',
                  if (holiday.isExpected)
                    'Not declared yet'
                  else if (settings.noClass && !settings.isDayOff(holiday))
                    'Classes stay on',
                ].join(' · '),
              ),
              trailing: Checkbox(
                value: settings.shows(holiday),
                semanticLabel: 'Show ${holiday.name}',
                onChanged: (shown) =>
                    set(settings.withShown(holiday, shown ?? false)),
              ),
              onTap: () => showHolidaySheet(context, viewModel, holiday),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: Text(
              'Dates up to ${PhilippineHolidays.declaredTo} are as the '
              "President declared them. Eid'l Fitr and Eid'l Adha follow the "
              'moon, and are declared a week or two before. Later dates are '
              'worked out, and may move.',
              style: muted,
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: Text(
              "For your town's or school's own days off, add No class to "
              'that day.',
              style: muted,
            ),
          ),
        ],
      ],
    );
  }

  Future<void> _pickColor(BuildContext context) async {
    final color = await showColorChoice(
      context,
      initial: viewModel.holidays.color,
      title: 'Holidays',
    );
    if (color == null) return;
    await viewModel.setHolidays(viewModel.holidays.copyWith(color: color));
  }
}

class _OneHoliday extends StatelessWidget {
  const _OneHoliday({
    required this.viewModel,
    required this.holiday,
    required this.all,
  });

  final PlannerViewModel viewModel;
  final Holiday holiday;
  final bool all;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final settings = viewModel.holidays;
    final muted = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final isOff = settings.isDayOff(holiday);
    return ListView(
      shrinkWrap: true,
      padding: EdgeInsets.fromLTRB(8, 0, 8, 24 + coveredBottom(context)),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
          child: Text(holiday.name, style: theme.textTheme.titleLarge),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Text(
            [
              if (holiday.alsoCalled.isNotEmpty) holiday.alsoCalled,
              MaterialLocalizations.of(context).formatFullDate(holiday.date),
              holiday.type.label,
            ].join('\n'),
            style: muted,
          ),
        ),
        if (holiday.isExpected)
          const ListTile(
            leading: Icon(LucideIcons.info),
            title: Text("This date isn't declared yet, and may change."),
            subtitle: Text(
              "Your classes stay on, unless you say there's none.",
            ),
          ),
        SwitchListTile(
          value: isOff,
          onChanged: settings.noClass
              ? (isOff) =>
                    viewModel.setHolidays(settings.withDayOff(holiday, isOff))
              : null,
          title: const Text('No class that day'),
          subtitle: Text(
            settings.noClass
                ? holiday.isExpected
                      ? 'Only for this date'
                      : 'Every year'
                : 'Turned off for all holidays',
          ),
        ),
        SwitchListTile(
          value: settings.shows(holiday),
          onChanged: (shown) =>
              viewModel.setHolidays(settings.withShown(holiday, shown)),
          title: const Text('Show it in the calendar'),
          subtitle: const Text('Every year'),
        ),
        if (all)
          ListTile(
            leading: const Icon(LucideIcons.listChecks),
            title: const Text('All Philippine holidays'),
            trailing: const Icon(LucideIcons.chevronRight),
            onTap: () => Navigator.pop(context, true),
          ),
      ],
    );
  }
}
