import 'package:flutter/foundation.dart';

/// When to remind of something that lasts all day: at a time of day, some
/// [days] before.
///
/// It's kept as how long that is before the day begins, like other
/// reminders. On the day itself that's less than nothing: 8:00 AM is 8 hours
/// after it began.
@immutable
class DayReminder {
  const DayReminder(this.days, {this.minute = usualMinute});

  /// The one that comes [before] the day begins.
  factory DayReminder.of(Duration before) {
    final days = (before.inMinutes / _day).ceil();
    return DayReminder(days, minute: days * _day - before.inMinutes);
  }

  /// The usual time: 8:00 AM.
  static const usualMinute = 8 * 60;

  /// The choices of [days].
  static const dayChoices = [0, 1, 2, 3, 7];

  static const _day = 24 * 60;

  /// How many days before; 0 for the day itself.
  final int days;

  /// The time of day, in minutes since midnight.
  final int minute;

  /// How long before the day begins. That's never exactly midnight, which is
  /// what these were before their time could be picked: see [fixed].
  Duration get before =>
      Duration(minutes: days * _day - (minute == 0 ? 1 : minute));

  /// [before], with the usual time for one at midnight. Nobody picked that,
  /// or wants it.
  static Duration fixed(Duration before) => before.inMinutes % _day == 0
      ? DayReminder(before.inMinutes ~/ _day).before
      : before;

  /// When it comes for the day of [date], in local time.
  DateTime on(DateTime date) =>
      DateTime(date.year, date.month, date.day - days, 0, minute);

  DayReminder copyWith({int? days, int? minute}) =>
      DayReminder(days ?? this.days, minute: minute ?? this.minute);

  @override
  bool operator ==(Object other) =>
      other is DayReminder && other.days == days && other.minute == minute;

  @override
  int get hashCode => Object.hash(days, minute);
}
