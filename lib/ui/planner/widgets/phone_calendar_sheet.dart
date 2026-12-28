import 'dart:async';

import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../data/services/phone_calendar_service.dart';
import '../../../domain/models/phone_calendar.dart';
import '../../core/layout/window_size.dart';
import '../../core/readable_color.dart';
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
    final accounts = viewModel.phoneAccounts;
    final device = deviceName(context);
    final muted = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    return ListView(
      shrinkWrap: true,
      padding: EdgeInsets.fromLTRB(8, 0, 8, 24 + coveredBottom(context)),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Text(
            "Your $device's calendar",
            style: theme.textTheme.titleLarge,
          ),
        ),
        SwitchListTile(
          value: settings.on,
          onChanged: _turn,
          title: const Text('Show it in LockIn Z'),
          subtitle: Text(
            'Events from calendars like Google Calendar show here and on '
            "planner pages. They're read on this $device, never saved in "
            'LockIn Z or sent anywhere.',
          ),
        ),
        if (access == CalendarAccess.denied)
          ListTile(
            leading: const Icon(LucideIcons.lock),
            title: const Text("LockIn Z isn't allowed to read your calendar."),
            subtitle: Text(
              "Allow it in the $device's settings, under Permissions.",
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
          if (accounts.isEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              child: Text('This $device has no calendars yet.', style: muted),
            ),
          for (final account in accounts)
            _Account(
              viewModel: viewModel,
              account: account,
              isOnly: accounts.length == 1,
            ),
        ],
        if (!settings.on && access == CalendarAccess.allowed)
          ListTile(
            leading: const Icon(LucideIcons.shieldCheck),
            title: const Text('LockIn Z may still read your calendar.'),
            subtitle: Text(
              "To take that back too, turn it off in the $device's settings, "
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

/// The calendars of an account: folded away under its name when there are
/// more accounts, with a box to tick for all of them at once.
class _Account extends StatelessWidget {
  const _Account({
    required this.viewModel,
    required this.account,
    required this.isOnly,
  });

  final PlannerViewModel viewModel;
  final PhoneAccount account;
  final bool isOnly;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final calendars = account.calendars;
    final name = account.name ?? 'On this ${deviceName(context)}';
    if (calendars case [final only]) {
      final label = account.labelOf(only);
      final isMain = only.name == account.name;
      return _calendar(
        context,
        only,
        isMain ? name : label,
        isMain ? null : name,
      );
    }
    final shown = calendars.where(viewModel.showsPhoneCalendar).length;
    final children = [
      for (final calendar in calendars)
        _calendar(context, calendar, account.labelOf(calendar), null),
    ];
    if (isOnly) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
            child: Text(name, style: theme.textTheme.bodyMedium),
          ),
          ...children,
        ],
      );
    }
    return ExpansionTile(
      // Without the lines it has over and under it when it's open.
      shape: const Border(),
      collapsedShape: const Border(),
      textColor: theme.colorScheme.onSurface,
      iconColor: theme.colorScheme.onSurfaceVariant,
      controlAffinity: ListTileControlAffinity.trailing,
      childrenPadding: const EdgeInsets.only(left: 32),
      leading: Checkbox(
        // As small as those of the calendars, so they line up.
        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
        tristate: true,
        value: shown == 0
            ? false
            : shown == calendars.length
            ? true
            : null,
        semanticLabel: 'All calendars of $name',
        onChanged: (_) => viewModel.setPhoneCalendarsShown(
          calendars,
          shown < calendars.length,
        ),
      ),
      title: Text(name),
      subtitle: Text(
        shown == 0
            ? 'None of ${calendars.length} shown'
            : shown == calendars.length
            ? 'All ${calendars.length} shown'
            : '$shown of ${calendars.length} shown',
      ),
      children: children,
    );
  }

  /// A box to tick for [calendar], in its color, as calendar apps have it.
  Widget _calendar(
    BuildContext context,
    PhoneCalendar calendar,
    String title,
    String? subtitle,
  ) {
    final color = legible(Color(calendar.color), [
      Theme.of(context).colorScheme.surfaceContainerLow,
    ], ratio: 3);
    final about = viewModel.holidays.on && calendar.isPhilippineHolidays
        ? 'LockIn Z already shows these.'
        : subtitle;
    return CheckboxListTile(
      controlAffinity: ListTileControlAffinity.leading,
      activeColor: color,
      checkColor: textOn(color),
      side: BorderSide(color: color, width: 2),
      value: viewModel.showsPhoneCalendar(calendar),
      onChanged: (shown) =>
          viewModel.setPhoneCalendarsShown([calendar], shown ?? false),
      title: Text(title),
      subtitle: about == null ? null : Text(about),
    );
  }
}
