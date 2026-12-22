import 'dart:async';

import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../data/services/phone_calendar_service.dart';
import '../view_models/planner_view_model.dart';

/// Opens the choice to show the phone's calendar in the planner, and which
/// of its calendars.
Future<void> showPhoneCalendarSheet(
  BuildContext context,
  PlannerViewModel viewModel,
) {
  unawaited(viewModel.loadPhoneCalendars());
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    builder: (context) => ListenableBuilder(
      listenable: viewModel,
      builder: (context, _) => _PhoneCalendar(viewModel: viewModel),
    ),
  );
}

class _PhoneCalendar extends StatefulWidget {
  const _PhoneCalendar({required this.viewModel});

  final PlannerViewModel viewModel;

  @override
  State<_PhoneCalendar> createState() => _PhoneCalendarState();
}

class _PhoneCalendarState extends State<_PhoneCalendar> {
  /// Whether the user just turned the switch on and the phone said no.
  bool _turnedDown = false;

  Future<void> _turn(bool on) async {
    setState(() => _turnedDown = false);
    final shown = await widget.viewModel.setPhoneCalendarOn(on);
    if (mounted && on && !shown) setState(() => _turnedDown = true);
  }

  @override
  Widget build(BuildContext context) {
    final viewModel = widget.viewModel;
    final theme = Theme.of(context);
    final settings = viewModel.phoneCalendar;
    final access = viewModel.phoneAccess;
    final calendars = viewModel.phoneCalendars;
    final muted = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    return ListView(
      shrinkWrap: true,
      padding: const EdgeInsets.fromLTRB(8, 0, 8, 24),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Text(
            "Your phone's calendar",
            style: theme.textTheme.titleLarge,
          ),
        ),
        SwitchListTile(
          value: settings.on,
          onChanged: _turn,
          title: const Text('Show it in the planner'),
          subtitle: const Text(
            'Events from calendars like Google Calendar show here and on '
            "planner pages. They're read on this phone, never saved in "
            'LockIn Z or sent anywhere.',
          ),
        ),
        if (access == CalendarAccess.denied)
          ListTile(
            leading: const Icon(LucideIcons.lock),
            title: const Text("LockIn Z isn't allowed to read your calendar."),
            subtitle: const Text(
              'Allow it in the phone\'s settings, under Permissions.',
            ),
            trailing: TextButton(
              onPressed: viewModel.openPhoneSettings,
              child: const Text('Settings'),
            ),
          )
        else if (_turnedDown)
          ListTile(
            leading: const Icon(LucideIcons.info),
            title: const Text(
              "Without your OK, LockIn Z can't show your calendar.",
            ),
          ),
        if (settings.on && access == CalendarAccess.allowed) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
            child: Text('Calendars', style: theme.textTheme.titleMedium),
          ),
          if (calendars.isEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              child: Text('This phone has no calendars yet.', style: muted),
            ),
          for (final calendar in calendars)
            CheckboxListTile(
              value: settings.shows(calendar),
              onChanged: (shown) =>
                  viewModel.setPhoneCalendarShown(calendar, shown ?? false),
              secondary: CircleAvatar(
                radius: 8,
                backgroundColor: Color(calendar.color),
              ),
              title: Text(calendar.name),
              subtitle: switch (calendar.account) {
                final account? when account != calendar.name => Text(account),
                _ => null,
              },
            ),
        ],
        if (!settings.on && access == CalendarAccess.allowed)
          ListTile(
            leading: const Icon(LucideIcons.shieldCheck),
            title: const Text('LockIn Z may still read your calendar.'),
            subtitle: const Text(
              "To take that back too, turn it off in the phone's settings, "
              'under Permissions.',
            ),
            trailing: TextButton(
              onPressed: viewModel.openPhoneSettings,
              child: const Text('Settings'),
            ),
          ),
      ],
    );
  }
}
