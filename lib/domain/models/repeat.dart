import 'outside_values.dart';

/// How far apart a repeating planner entry's times are.
enum RepeatEvery {
  day('day', 'days'),
  week('week', 'weeks'),
  month('month', 'months'),
  year('year', 'years');

  const RepeatEvery(this.one, this.many);

  /// The word for one, and for more than one.
  final String one;
  final String many;
}

/// When a planner entry happens again after its first time: every
/// [interval] days, weeks, months or years, on [weekdays] for weeks, up to
/// [until].
class Repeat {
  const Repeat({
    required this.every,
    this.interval = 1,
    this.weekdays = const {},
    this.until,
  });

  /// Every week on the first one's weekday, as every repeating entry did
  /// before there were other choices.
  static const weekly = Repeat(every: RepeatEvery.week);

  final RepeatEvery every;

  /// 1 for every one, 2 for every other one, and so on.
  final int interval;

  /// For weeks, the days it happens on, [DateTime.monday] to
  /// [DateTime.sunday]. Empty means the first one's weekday.
  final Set<int> weekdays;

  /// The last date it may happen on, a local date; null for no end.
  final DateTime? until;

  /// The most days, weeks, months or years apart.
  static const maxInterval = 99;

  static const weekdayNames = [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday',
  ];

  static const _monthNames = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  int get _interval => interval.clamp(1, maxInterval);

  /// The weekdays it happens on, when [first] is the first time's date.
  Set<int> daysOfWeek(DateTime first) =>
      weekdays.isEmpty ? {first.weekday} : weekdays;

  /// Whether it happens again on the local [date], when [first] is the
  /// local date it first happens. Dates before [first] are never hit.
  bool hits(DateTime first, DateTime date) {
    if (date.isBefore(first)) return false;
    if (until case final last? when date.isAfter(last)) return false;
    final n = _interval;
    return switch (every) {
      RepeatEvery.day => _daysApart(first, date) % n == 0,
      RepeatEvery.week =>
        daysOfWeek(first).contains(date.weekday) &&
            _daysApart(_monday(first), _monday(date)) ~/ 7 % n == 0,
      RepeatEvery.month =>
        date.day == first.day &&
            ((date.year - first.year) * 12 + date.month - first.month) % n == 0,
      RepeatEvery.year =>
        date.month == first.month &&
            date.day == first.day &&
            (date.year - first.year) % n == 0,
    };
  }

  /// Says when it repeats, such as "Every week on Mon, Thu until Dec 18",
  /// when [first] is the first time's date.
  String describe(DateTime first) {
    final n = _interval;
    final days = daysOfWeek(first).toList()..sort();
    final every = switch (this.every) {
      RepeatEvery.week when days.length == 1 => switch (n) {
        1 => 'Every ${weekdayNames[days.single - 1]}',
        2 => 'Every other ${weekdayNames[days.single - 1]}',
        _ => 'Every $n weeks on ${weekdayNames[days.single - 1]}',
      },
      RepeatEvery.week =>
        '${_every(n, this.every)} on '
            '${[for (final day in days) weekdayNames[day - 1].substring(0, 3)].join(', ')}',
      RepeatEvery.month => '${_every(n, this.every)} on the ${_nth(first.day)}',
      RepeatEvery.year =>
        '${_every(n, this.every)} on '
            '${_monthNames[first.month - 1]} ${first.day}',
      RepeatEvery.day => _every(n, this.every),
    };
    final last = until;
    if (last == null) return every;
    final year = last.year == first.year ? '' : ', ${last.year}';
    return '$every until ${_monthNames[last.month - 1]} ${last.day}$year';
  }

  Repeat copyWith({
    RepeatEvery? every,
    int? interval,
    Set<int>? weekdays,
    Object? until = _keep,
  }) => Repeat(
    every: every ?? this.every,
    interval: interval ?? this.interval,
    weekdays: weekdays ?? this.weekdays,
    until: until == _keep ? this.until : until as DateTime?,
  );

  static const _keep = Object();

  Map<String, Object?> toJson() => {
    'every': every.name,
    if (_interval != 1) 'interval': _interval,
    if (weekdays.isNotEmpty) 'days': (weekdays.toList()..sort()),
    if (until case final last?) 'until': _dateText(last),
  };

  /// Reads [toJson]'s output; null for anything else.
  static Repeat? fromJson(Object? json) {
    if (json is! Map<String, Object?>) return null;
    final every = RepeatEvery.values.asNameMap()[json['every']];
    if (every == null) return null;
    final until = json['until'];
    return Repeat(
      every: every,
      interval: switch (json['interval']) {
        final int n when n >= 1 => n.clamp(1, maxInterval),
        _ => 1,
      },
      weekdays: {
        if (json['days'] case final List<Object?> days)
          for (final day in days)
            if (day is int && day >= DateTime.monday && day <= DateTime.sunday)
              day,
      },
      until: until is String ? _parseDate(until) : null,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is Repeat &&
      other.every == every &&
      other._interval == _interval &&
      other.weekdays.length == weekdays.length &&
      other.weekdays.containsAll(weekdays) &&
      other.until == until;

  @override
  int get hashCode =>
      Object.hash(every, _interval, Object.hashAllUnordered(weekdays), until);

  static String _every(int n, RepeatEvery every) => switch (n) {
    1 => 'Every ${every.one}',
    2 => 'Every other ${every.one}',
    _ => 'Every $n ${every.many}',
  };

  static String _nth(int day) {
    final suffix = day >= 11 && day <= 13
        ? 'th'
        : switch (day % 10) {
            1 => 'st',
            2 => 'nd',
            3 => 'rd',
            _ => 'th',
          };
    return '$day$suffix';
  }

  /// Whole days from [from] to [to], both local dates, whatever the clocks
  /// did in between.
  static int _daysApart(DateTime from, DateTime to) => DateTime.utc(
    to.year,
    to.month,
    to.day,
  ).difference(DateTime.utc(from.year, from.month, from.day)).inDays;

  static DateTime _monday(DateTime date) =>
      DateTime(date.year, date.month, date.day - (date.weekday - 1));

  static String _dateText(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';

  static DateTime? _parseDate(String text) {
    final parsed = DateTime.tryParse(text);
    if (parsed == null) return null;
    final date = safeTime(parsed);
    return DateTime(date.year, date.month, date.day);
  }
}
