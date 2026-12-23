import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../domain/models/plan_item.dart';
import 'alarm_switch.dart';

/// When to remind of something in the planner, and whether to ring like an
/// alarm then.
class ReminderFields extends StatelessWidget {
  const ReminderFields({
    super.key,
    this.label = 'Reminder',
    required this.before,
    required this.alarm,
    this.canRing = true,
    required this.onChanged,
  });

  final String label;

  /// How long before it starts; null for no reminder.
  final Duration? before;
  final bool alarm;

  /// Whether an alarm makes sense, which it doesn't for a whole day.
  final bool canRing;
  final void Function(Duration? before, bool alarm) onChanged;

  @override
  Widget build(BuildContext context) {
    final rings = alarm && before != null && canRing;
    final choices = {
      for (final minutes in PlanItem.reminderChoices)
        Duration(minutes: minutes),
      // One from when there were other choices.
      ?before,
    }.toList()..sort();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DropdownButtonFormField<Duration?>(
          // Another field when the switch changes it, as a field keeps what
          // was picked in it.
          key: ValueKey(before),
          initialValue: before,
          isExpanded: true,
          decoration: InputDecoration(
            labelText: label,
            prefixIcon: Icon(rings ? LucideIcons.alarmClock : LucideIcons.bell),
          ),
          items: [
            for (final choice in [null, ...choices])
              DropdownMenuItem(
                value: choice,
                child: Text(
                  reminderText(choice),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
          ],
          onChanged: (value) => onChanged(value, alarm && value != null),
        ),
        if (canRing)
          AlarmSwitch(
            title: 'Ring like an alarm',
            subtitle:
                'Until you stop it, even with the app closed. During a class '
                "it's a normal reminder.",
            value: rings,
            onChanged: (on) => onChanged(
              on ? before ?? PlanItem.firstAlarmBefore : before,
              on,
            ),
          ),
      ],
    );
  }
}

/// How long [before] something starts, in words.
String reminderText(Duration? before) => switch (before?.inMinutes) {
  null => 'No reminder',
  0 => 'When it starts',
  1 => '1 minute before',
  60 => '1 hour before',
  1440 => '1 day before',
  final minutes when minutes % 1440 == 0 => '${minutes ~/ 1440} days before',
  final minutes when minutes % 60 == 0 => '${minutes ~/ 60} hours before',
  final minutes => '$minutes minutes before',
};
