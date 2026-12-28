import 'dart:async';

import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../domain/models/day_reminder.dart';
import '../../../domain/models/plan_item.dart';
import '../../core/even.dart';
import '../../core/keyboard.dart';
import '../../core/pick_field.dart';
import '../../core/problem_text.dart';
import '../../core/time_text.dart';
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
    this.late,
    this.now,
    this.closest = _same,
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

  /// When it would have come, if its time has passed: it never comes.
  final DateTime? late;

  /// The time it is; null for the clock's.
  final DateTime? now;

  /// The reminder nearest to one that long before that's still to come; null
  /// when it's too late for any. What it's too late for can't be picked.
  final Duration? Function(Duration before) closest;
  final void Function(Duration? before, bool alarm) onChanged;

  static Duration? _same(Duration before) => before;

  @override
  Widget build(BuildContext context) {
    final rings = alarm && before != null;
    // The last one there could be.
    final canRemind =
        closest(allDay ? const DayReminder(0).before : Duration.zero) != null;
    final fields = _Fields(
      label: label,
      icon: Icon(rings ? LucideIcons.alarmClock : LucideIcons.bell),
      before: before,
      closest: closest,
      isWrong: late != null,
      onPicked: canRemind || before != null
          ? (picked) {
              onChanged(picked, alarm);
              if (before == null && picked != null && alarm) {
                unawaited(askToRing(context));
              }
            }
          : null,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        allDay ? _DayChoice(fields) : _TimeChoice(fields),
        if (_about(context, canRemind: canRemind, rings: rings)
            case final about?)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: about,
          ),
        AlarmSwitch(
          title: 'Ring like an alarm',
          subtitle: 'Until you stop it, even with the app closed.',
          value: rings,
          onChanged: canRemind || before != null
              ? (on) => onChanged(on ? before ?? _first : before, on)
              : null,
        ),
      ],
    );
  }

  /// When it comes, or why it doesn't.
  Widget? _about(
    BuildContext context, {
    required bool canRemind,
    required bool rings,
  }) {
    if (late case final late?) {
      final when = dayAndTime(context, late, now: now);
      final passed =
          '${when.substring(0, 1).toUpperCase()}${when.substring(1)} has '
          'passed';
      return ProblemText(
        canRemind
            ? '$passed. Pick another one.'
            : "$passed, so it won't ${rings ? 'ring' : 'come'}.",
      );
    }
    final text = switch ((before, next)) {
      (null, _) when !canRemind =>
        "It has started already, so it can't remind you.",
      (_?, final next?) =>
        '${rings ? 'Rings' : 'Comes'} ${dayAndTime(context, next, now: now)}.',
      _ => null,
    };
    return text == null
        ? null
        : Text(text, style: Theme.of(context).textTheme.bodySmall);
  }

  /// When an alarm rings for something that had no reminder.
  Duration? get _first =>
      closest(allDay ? const DayReminder(0).before : PlanItem.firstAlarmBefore);
}

/// What the lists to pick a reminder from need.
class _Fields {
  const _Fields({
    required this.label,
    required this.icon,
    required this.before,
    required this.closest,
    required this.isWrong,
    required this.onPicked,
  });

  final String label;
  final Widget icon;
  final Duration? before;
  final Duration? Function(Duration before) closest;
  final bool isWrong;

  /// Null when nothing can be picked.
  final ValueChanged<Duration?>? onPicked;
}

/// How long before something starts to remind of it.
class _TimeChoice extends StatelessWidget {
  const _TimeChoice(this.fields);

  final _Fields fields;

  @override
  Widget build(BuildContext context) => _Choice(
    fields: fields,
    choices: [
      for (final minutes in PlanItem.reminderChoices)
        Duration(minutes: minutes),
    ],
    text: reminderText,
    isTooLate: (choice) => fields.closest(choice) != choice,
  );
}

/// A list to pick when to remind from, with no reminder first.
class _Choice extends StatelessWidget {
  const _Choice({
    required this.fields,
    required this.choices,
    required this.text,
    required this.isTooLate,
  });

  final _Fields fields;
  final List<Duration> choices;
  final String Function(Duration? choice) text;
  final bool Function(Duration choice) isTooLate;

  @override
  Widget build(BuildContext context) {
    final before = fields.before;
    final gray = TextStyle(color: Theme.of(context).disabledColor);
    return DropdownButtonFormField<Duration?>(
      // Another field when the switch changes it, as a field keeps what was
      // picked in it.
      key: ValueKey(before),
      initialValue: before,
      isExpanded: true,
      decoration: InputDecoration(
        labelText: fields.label,
        prefixIcon: fields.icon,
        enabledBorder: fields.isWrong ? wrongBorder(context) : null,
      ),
      // What's picked is only its name, however late it is.
      selectedItemBuilder: (context) => [
        for (final choice in _all(before))
          Text(text(choice), overflow: TextOverflow.ellipsis),
      ],
      items: [
        for (final choice in _all(before))
          if (choice != null && isTooLate(choice))
            DropdownMenuItem(
              value: choice,
              enabled: false,
              child: Text(
                '${text(choice)} · too late',
                overflow: TextOverflow.ellipsis,
                style: gray,
              ),
            )
          else
            DropdownMenuItem(
              value: choice,
              child: Text(text(choice), overflow: TextOverflow.ellipsis),
            ),
      ],
      onTap: closeKeyboard,
      onChanged: fields.onPicked == null
          ? null
          : (picked) => fields.onPicked!(
              picked == null ? null : fields.closest(picked) ?? picked,
            ),
    );
  }

  /// The [choices], with [before] from when there were others.
  List<Duration?> _all(Duration? before) => [
    null,
    ...{...choices, ?before}.toList()..sort(),
  ];
}

/// How many days before something that lasts all day to remind of it, and at
/// what time.
class _DayChoice extends StatelessWidget {
  const _DayChoice(this.fields);

  final _Fields fields;

  @override
  Widget build(BuildContext context) {
    final before = fields.before;
    final reminder = before == null
        ? const DayReminder(0)
        : DayReminder.of(before);
    final days = _Choice(
      fields: fields,
      choices: [
        for (final days in DayReminder.dayChoices)
          reminder.copyWith(days: days).before,
      ],
      text: (before) =>
          dayReminderText(before == null ? null : DayReminder.of(before).days),
      // Another time on the same day is fine: it may still come then.
      isTooLate: (choice) => switch (fields.closest(choice)) {
        null => true,
        final other =>
          DayReminder.of(other).days != DayReminder.of(choice).days,
      },
    );
    if (before == null) return days;
    return EvenRow(
      children: [
        days,
        PickField(
          label: 'At',
          text: minuteText(context, reminder.minute),
          isWrong: fields.isWrong,
          onTap: () async {
            final minute = await pickMinute(
              context,
              reminder.minute,
              helpText: 'Remind me at',
            );
            if (minute == null) return;
            fields.onPicked?.call(reminder.copyWith(minute: minute).before);
          },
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

/// How many [days] before something that lasts all day, in words.
String dayReminderText(int? days) => switch (days) {
  null => 'No reminder',
  0 => 'On the day',
  1 => '1 day before',
  7 => '1 week before',
  _ => '$days days before',
};
