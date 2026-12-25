import 'package:material_ui/material_ui.dart';

/// When a backup was made, such as `today, 9:30 AM` or `Fri, Dec 25, 9:30
/// AM`, or only the day if [time] is null.
String backupTimeText(BuildContext context, DateTime time, {DateTime? now}) {
  final local = time.toLocal();
  final clock = MaterialLocalizations.of(context).formatTimeOfDay(
    TimeOfDay.fromDateTime(local),
    alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
  );
  return '${backupDayText(context, time, now: now)}, $clock';
}

/// The day a backup was made, such as `today` or `Fri, Dec 25`, with the year
/// if it's another one.
String backupDayText(BuildContext context, DateTime time, {DateTime? now}) {
  final local = time.toLocal();
  final today = now ?? DateTime.now();
  if (DateUtils.isSameDay(local, today)) return 'today';
  final yesterday = DateTime(today.year, today.month, today.day - 1);
  if (DateUtils.isSameDay(local, yesterday)) return 'yesterday';
  final localizations = MaterialLocalizations.of(context);
  final day = localizations.formatMediumDate(local);
  return local.year == today.year ? day : '$day, ${local.year}';
}
