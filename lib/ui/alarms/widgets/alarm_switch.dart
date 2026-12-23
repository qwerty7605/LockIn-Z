import 'dart:async';

import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../view_models/alarms_view_model.dart';
import 'alarms_sheet.dart';

/// Has a reminder ring like an alarm, on devices that can. Turning it on asks
/// the phone for what that needs.
class AlarmSwitch extends StatelessWidget {
  const AlarmSwitch({
    super.key,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
    create: (context) => AlarmsViewModel(reminderRepository: context.read()),
    builder: (context, _) {
      final alarms = context.read<AlarmsViewModel>();
      if (!alarms.isSupported) return const SizedBox.shrink();
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(title),
            subtitle: Text(subtitle),
            value: value,
            onChanged: (on) {
              onChanged(on);
              if (on) unawaited(_askToRing(context, alarms));
            },
          ),
          if (value)
            TextButton.icon(
              onPressed: () => showAlarmsSheet(context),
              icon: const Icon(LucideIcons.music, size: 18),
              label: const Text('Alarm sound and test'),
            ),
        ],
      );
    },
  );

  /// The phone only asks about exact times in its settings, so this says
  /// first what to do there.
  static Future<void> _askToRing(
    BuildContext context,
    AlarmsViewModel alarms,
  ) async {
    if (await alarms.askToRing() || !context.mounted) return;
    final open = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        icon: const Icon(LucideIcons.alarmClock),
        title: const Text('Let alarms ring on time'),
        content: const Text(
          'On the next screen, turn on "Allow setting alarms and reminders" '
          'for LockIn Z. Then come back here.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Not now'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Next'),
          ),
        ],
      ),
    );
    if (open ?? false) await alarms.allowExactTimes();
  }
}
