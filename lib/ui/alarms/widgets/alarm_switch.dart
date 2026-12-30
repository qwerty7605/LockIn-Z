import 'dart:async';

import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/keyboard.dart';
import '../view_models/alarm_switch_view_model.dart';
import 'alarms_sheet.dart';
import 'late_words.dart';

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

  /// What it does. That it's different during a class is added to it.
  final String subtitle;
  final bool value;

  /// Null when it can't be switched.
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
    create: (context) =>
        AlarmSwitchViewModel(reminderRepository: context.read())..load(),
    builder: (context, _) {
      final alarms = context.watch<AlarmSwitchViewModel>();
      if (!alarms.isSupported) return const SizedBox.shrink();
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(title),
            subtitle: Text(
              alarms.ringsInClass
                  ? subtitle
                  : "$subtitle During a class it's only a notification.",
            ),
            value: value,
            onChanged: onChanged == null
                ? null
                : (on) {
                    onChanged!(on);
                    if (!on) return;
                    closeKeyboard();
                    unawaited(askToRing(context, again: true));
                  },
          ),
          if (value)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(LucideIcons.music),
              title: const Text('Alarm sound and test'),
              trailing: const Icon(LucideIcons.chevronRight),
              onTap: () async {
                closeKeyboard();
                await showAlarmsSheet(context);
                // Whether they ring during classes may be another now.
                await alarms.load();
              },
            ),
        ],
      );
    },
  );
}

/// Asks the phone for what alarms need, on devices that can ring. It only
/// asks in its settings whether they may ring on the minute, so this says
/// first what to do there: once until the app starts again, unless [again].
Future<void> askToRing(BuildContext context, {bool again = false}) async {
  final alarms = AlarmSwitchViewModel(reminderRepository: context.read());
  try {
    if (!alarms.isSupported) return;
    if (!await alarms.askToRing(again: again) || !context.mounted) return;
    final open = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        icon: const Icon(LucideIcons.alarmClock),
        title: const Text('Let alarms ring on time'),
        content: Text(
          '${lateText(context, rings: true)}\n\nOn the next screen, turn on '
          '"Allow setting alarms and reminders" for LockIn Z. Then come back '
          'here.',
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
  } finally {
    alarms.dispose();
  }
}
