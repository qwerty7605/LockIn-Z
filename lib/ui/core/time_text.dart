import 'package:material_ui/material_ui.dart';

/// The time of day [minute] minutes after midnight, as the phone shows times:
/// "4:30 PM", or "16:30" when it's set to 24 hours.
String minuteText(BuildContext context, int minute) =>
    MaterialLocalizations.of(context).formatTimeOfDay(
      TimeOfDay(hour: minute ~/ 60 % 24, minute: minute % 60),
      alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
    );

/// The time of day of [time] where the phone is. See [minuteText].
String timeText(BuildContext context, DateTime time) {
  final local = time.toLocal();
  return minuteText(context, local.hour * 60 + local.minute);
}

/// The day and time of [at], seen from [now], such as "today at 6:30 AM".
String dayAndTime(BuildContext context, DateTime at, {DateTime? now}) {
  final local = at.toLocal();
  final today = (now ?? DateTime.now()).toLocal();
  final days = DateTime.utc(
    local.year,
    local.month,
    local.day,
  ).difference(DateTime.utc(today.year, today.month, today.day)).inDays;
  final day = switch (days) {
    -1 => 'yesterday',
    0 => 'today',
    1 => 'tomorrow',
    _ => MaterialLocalizations.of(context).formatMediumDate(local),
  };
  return '$day at ${timeText(context, at)}';
}

/// Asks for a time of day with a clock that shows [minute] at first. Both are
/// in minutes after midnight. Null when the user picks none.
Future<int?> pickMinute(
  BuildContext context,
  int minute, {
  String? helpText,
}) async {
  final picked = await showTimePicker(
    context: context,
    initialTime: TimeOfDay(hour: minute ~/ 60 % 24, minute: minute % 60),
    helpText: helpText,
  );
  return picked == null ? null : picked.hour * 60 + picked.minute;
}
