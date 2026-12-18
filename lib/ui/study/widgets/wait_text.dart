/// How long [wait] is, in the largest unit that fits, like "10 min" or
/// "3 days".
String waitText(Duration wait) {
  final minutes = wait.inMinutes;
  if (minutes < 1) return 'now';
  if (minutes < 60) return '$minutes min';
  final hours = wait.inHours;
  if (hours < 24) return '$hours h';
  final days = wait.inDays;
  if (days < 31) return days == 1 ? '1 day' : '$days days';
  final months = (days / 30.4).round();
  if (months < 12) return months == 1 ? '1 month' : '$months months';
  final years = (days / 365).round();
  return years == 1 ? '1 year' : '$years years';
}
