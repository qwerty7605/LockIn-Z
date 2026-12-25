import 'dart:async';

import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../domain/models/day_reminder.dart';
import '../../../domain/models/plan_item.dart';
import '../../core/keyboard.dart';
import 'alarm_switch.dart';

/// When to remind of something in the planner, and whether to ring like an
/// alarm then.
class ReminderFields extends StatelessWidget {
  const ReminderFields({
    super.key,
    this.label = 'Reminder',
    required this.before,
    required this.alarm,
    this.allDay = false,
    this.next,
    this.isLate = false,
    required this.onChanged,
  });

  final String label;

  /// How long before it starts; null for no reminder.
  final Duration? before;

  /// Whether the reminder is an alarm, or would be if there were one.
  final bool alarm;

  /// Whether it's for something that lasts all day, which has reminders at a
  /// time of day: see [DayReminder].
  final bool allDay;

  /// When it comes next, to say so.
  final DateTime? next;

  /// Whether it can't come any more, as its time has passed.
  final bool isLate;
  final void Function(Duration? before, bool alarm) onChanged;

  @override
  Widget build(BuildContext context) {
    final rings = alarm && before != null;
    final icon = Icon(rings ? LucideIcons.alarmClock : LucideIcons.bell);
    void pick(Duration? picked) {
      onChanged(picked, alarm);
      if (before == null && picked != null && alarm) {
        unawaited(askToRing(context));
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (allDay)
          _DayFields(label: label, icon: icon, before: before, onPicked: pick)
        else
          _Choice(
            label: label,
            icon: icon,
            value: before,
            choices: [
              for (final minutes in PlanItem.reminderChoices)
                Duration(minutes: minutes),
            ],
            text: reminderText,
            onPicked: pick,
          ),
        if (before != null && (isLate || next != null))
          _Next(at: isLate ? null : next, rings: rings),
        AlarmSwitch(
          title: 'Ring like an alarm',
          subtitle: 'Until you stop it, even with the app closed.',
          value: rings,
          onChanged: (on) => onChanged(on ? before ?? _first : before, on),
        ),
      ],
    );
  }

  /// When an alarm rings for something that had no reminder.
  Duration get _first =>
      allDay ? const DayReminder(0).before : PlanItem.firstAlarmBefore;
}

/// A list to pick when to remind from, with no reminder first.
class _Choice extends StatelessWidget {
  const _Choice({
    required this.label,
    required this.icon,
    required this.value,
    required this.choices,
    required this.text,
    required this.onPicked,
  });

  final String label;
  final Widget icon;
  final Duration? value;
  final List<Duration> choices;
  final String Function(Duration? choice) text;
  final ValueChanged<Duration?> onPicked;

  @override
  Widget build(BuildContext context) => DropdownButtonFormField<Duration?>(
    // Another field when the switch changes it, as a field keeps what was
    // picked in it.
    key: ValueKey(value),
    initialValue: value,
    isExpanded: true,
    decoration: InputDecoration(labelText: label, prefixIcon: icon),
    items: [
      // With one from when there were other choices.
      for (final choice in [
        null,
        ...{...choices, ?value}.toList()..sort(),
      ])
        DropdownMenuItem(
          value: choice,
          child: Text(text(choice), overflow: TextOverflow.ellipsis),
        ),
    ],
    onTap: closeKeyboard,
    onChanged: onPicked,
  );
}

/// How many days before something that lasts all day to remind of it, and at
/// what time.
class _DayFields extends StatelessWidget {
  const _DayFields({
    required this.label,
    required this.icon,
    required this.before,
    required this.onPicked,
  });

  final String label;
  final Widget icon;
  final Duration? before;
  final ValueChanged<Duration?> onPicked;

  @override
  Widget build(BuildContext context) {
    final before = this.before;
    final reminder = before == null
        ? const DayReminder(0)
        : DayReminder.of(before);
    final days = _Choice(
      label: label,
      icon: icon,
      value: before,
      choices: [
        for (final days in DayReminder.dayChoices)
          reminder.copyWith(days: days).before,
      ],
      text: (before) =>
          dayReminderText(before == null ? null : DayReminder.of(before).days),
      onPicked: onPicked,
    );
    if (before == null) return days;
    final DayReminder(:minute) = reminder;
    final time = TimeOfDay(hour: minute ~/ 60, minute: minute % 60);
    return Row(
      children: [
        Expanded(child: days),
        const SizedBox(width: 8),
        TextButton(
          onPressed: () async {
            closeKeyboard();
            final picked = await showTimePicker(
              context: context,
              initialTime: time,
              helpText: 'Remind me at',
            );
            if (picked == null) return;
            final minute = picked.hour * 60 + picked.minute;
            onPicked(reminder.copyWith(minute: minute).before);
          },
          child: Text(MaterialLocalizations.of(context).formatTimeOfDay(time)),
        ),
      ],
    );
  }
}

/// Says when a reminder comes, or that it won't as its time has passed.
class _Next extends StatelessWidget {
  const _Next({required this.at, required this.rings});

  /// Null when its time has passed.
  final DateTime? at;
  final bool rings;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final at = this.at;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
      child: Row(
        children: [
          if (at == null) ...[
            Icon(
              LucideIcons.circleAlert,
              size: 18,
              color: theme.colorScheme.error,
            ),
            const SizedBox(width: 8),
          ],
          Expanded(
            child: Text(
              at == null
                  ? 'Too late for this one: its time has passed.'
                  : '${rings ? 'Rings' : 'Comes'} ${dayAndTime(context, at)}.',
              style: theme.textTheme.bodySmall,
            ),
          ),
        ],
      ),
    );
  }
}

/// The day and time of [at], from now, such as "today at 6:30 AM".
String dayAndTime(BuildContext context, DateTime at) {
  final localizations = MaterialLocalizations.of(context);
  final local = at.toLocal();
  final now = DateTime.now();
  final days = DateTime.utc(
    local.year,
    local.month,
    local.day,
  ).difference(DateTime.utc(now.year, now.month, now.day)).inDays;
  final day = switch (days) {
    0 => 'today',
    1 => 'tomorrow',
    _ => localizations.formatMediumDate(local),
  };
  return '$day at '
      '${localizations.formatTimeOfDay(TimeOfDay.fromDateTime(local))}';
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

/// How many [days] before something that lasts all day, in words.
String dayReminderText(int? days) => switch (days) {
  null => 'No reminder',
  0 => 'On the day',
  1 => '1 day before',
  7 => '1 week before',
  _ => '$days days before',
};
