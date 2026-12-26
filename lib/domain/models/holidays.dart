/// What a Philippine holiday is, as the President declares it.
enum HolidayType {
  regular('Regular holiday'),
  special('Special non-working day'),
  working('Special working day');

  const HolidayType(this.label);

  final String label;

  /// Whether schools and offices are closed then.
  bool get isDayOff => this != working;
}

/// A holiday, once: on one [date].
class Holiday {
  const Holiday({
    required this.id,
    required this.name,
    this.alsoCalled = '',
    required this.type,
    required this.date,
    this.isExpected = false,
  });

  /// Which holiday it is, the same every year.
  final String id;
  final String name;

  /// Its name in other words, if it has one.
  final String alsoCalled;
  final HolidayType type;

  /// The local date it's on.
  final DateTime date;

  /// Whether it isn't declared yet, as far as this version of the app knows,
  /// so it may turn out to be on another day.
  final bool isExpected;

  /// [date] as `2027-04-09`.
  String get day =>
      '${date.year}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';

  @override
  String toString() => 'Holiday($id, $day)';
}

/// The Philippines' national holidays.
///
/// Laws say which days they are, and each September or so the President
/// declares the next year's, with a few days more, and now and then one
/// moved to a Monday. The two Eids follow the moon, and are declared by
/// themselves a week or two before.
abstract final class PhilippineHolidays {
  /// The first year they're known for.
  static const firstYear = 2026;

  /// The years declared, with the dates of the Eids that are:
  /// - 2026: Proclamation 1006 of September 3, 2025, and one for each Eid;
  /// - 2027: Proclamation 1427 of September 8, 2026.
  ///
  /// To add a year, check its proclamation against [inYear] first: a holiday
  /// may have moved.
  static const _declared = <int, Map<String, (int, int)>>{
    2026: {'eidAlFitr': (3, 20), 'eidAlAdha': (5, 27)},
    2027: {},
  };

  static final _all = <_Rule>[
    _Rule('newYear', "New Year's Day", HolidayType.regular, _on(1, 1)),
    _Rule(
      'chineseNewYear',
      'Chinese New Year',
      HolidayType.special,
      (year) => [
        if (_chineseNewYear[year] case (final month, final day)?)
          DateTime(year, month, day),
      ],
      staysPut: false,
    ),
    _Rule(
      'edsa',
      'EDSA People Power Revolution Anniversary',
      HolidayType.working,
      _on(2, 25),
      staysPut: false,
    ),
    _Rule(
      'eidAlFitr',
      "Eid'l Fitr",
      HolidayType.regular,
      (year) => _islamic(year, 10, 1),
      alsoCalled: 'Feast of Ramadhan',
      followsMoon: true,
    ),
    _Rule(
      'maundyThursday',
      'Maundy Thursday',
      HolidayType.regular,
      _beforeEaster(3),
    ),
    _Rule('goodFriday', 'Good Friday', HolidayType.regular, _beforeEaster(2)),
    _Rule(
      'blackSaturday',
      'Black Saturday',
      HolidayType.special,
      _beforeEaster(1),
      staysPut: false,
    ),
    _Rule(
      'kagitingan',
      'Araw ng Kagitingan',
      HolidayType.regular,
      _on(4, 9),
      alsoCalled: 'Day of Valor',
      staysPut: false,
    ),
    _Rule(
      'laborDay',
      'Labor Day',
      HolidayType.regular,
      _on(5, 1),
      staysPut: false,
    ),
    _Rule(
      'eidAlAdha',
      "Eid'l Adha",
      HolidayType.regular,
      (year) => _islamic(year, 12, 10),
      alsoCalled: 'Feast of Sacrifice',
      followsMoon: true,
    ),
    _Rule(
      'independenceDay',
      'Independence Day',
      HolidayType.regular,
      _on(6, 12),
      staysPut: false,
    ),
    _Rule(
      'ninoyAquino',
      'Ninoy Aquino Day',
      HolidayType.special,
      _on(8, 21),
      staysPut: false,
    ),
    _Rule(
      'heroes',
      'National Heroes Day',
      HolidayType.regular,
      // The last Monday of August.
      (year) {
        final last = DateTime(year, 8, 31);
        return [DateTime(year, 8, 31 - (last.weekday - DateTime.monday))];
      },
    ),
    _Rule('allSaints', "All Saints' Day", HolidayType.special, _on(11, 1)),
    _Rule(
      'allSouls',
      "All Souls' Day",
      HolidayType.special,
      _on(11, 2),
      staysPut: false,
    ),
    _Rule(
      'bonifacio',
      'Bonifacio Day',
      HolidayType.regular,
      _on(11, 30),
      staysPut: false,
    ),
    _Rule(
      'immaculateConception',
      'Feast of the Immaculate Conception',
      HolidayType.special,
      _on(12, 8),
    ),
    _Rule(
      'christmasEve',
      'Christmas Eve',
      HolidayType.special,
      _on(12, 24),
      staysPut: false,
    ),
    _Rule('christmas', 'Christmas Day', HolidayType.regular, _on(12, 25)),
    _Rule(
      'rizal',
      'Rizal Day',
      HolidayType.regular,
      _on(12, 30),
      staysPut: false,
    ),
    _Rule('lastDay', 'Last Day of the Year', HolidayType.special, _on(12, 31)),
  ];

  /// The last year whose holidays are declared, as far as this version of
  /// the app knows.
  static final int declaredTo = _declared.keys.last;

  /// The IDs of all of them.
  static final Set<String> ids = {for (final rule in _all) rule.id};

  /// [year]'s, earliest first; none before [firstYear].
  static List<Holiday> inYear(int year) {
    if (year < firstYear) return const [];
    final declared = _declared[year];
    return [
      for (final rule in _all)
        if (declared?[rule.id] case (final month, final day)?)
          rule.on(DateTime(year, month, day), isExpected: false)
        else
          for (final date in rule.dates(year))
            rule.on(
              date,
              isExpected:
                  rule.followsMoon || (declared == null && !rule.staysPut),
            ),
    ]..sort((a, b) => a.date.compareTo(b.date));
  }

  /// The next time each of them is, from the local date [today] on, soonest
  /// first.
  static List<Holiday> comingUp(DateTime today) {
    final found = <String>{};
    return [
      for (var year = today.year; year <= today.year + 2; year++)
        for (final holiday in inYear(year))
          if (!holiday.date.isBefore(today) && found.add(holiday.id)) holiday,
    ];
  }

  static Iterable<DateTime> Function(int year) _on(int month, int day) =>
      (year) => [DateTime(year, month, day)];

  static Iterable<DateTime> Function(int year) _beforeEaster(int days) =>
      (year) {
        final easter = _easter(year);
        return [DateTime(year, easter.month, easter.day - days)];
      };

  /// Easter Sunday, by the usual sums.
  static DateTime _easter(int year) {
    final a = year % 19;
    final b = year ~/ 100;
    final c = year % 100;
    final d = b ~/ 4;
    final e = b % 4;
    final g = (b - (b + 8) ~/ 25 + 1) ~/ 3;
    final h = (19 * a + b - d - g + 15) % 30;
    final l = (32 + 2 * e + 2 * (c ~/ 4) - h - c % 4) % 7;
    final m = (a + 11 * h + 22 * l) ~/ 451;
    final n = h + l - 7 * m + 114;
    return DateTime(year, n ~/ 31, n % 31 + 1);
  }

  /// The month and day of Chinese New Year, which is no simple sum.
  static const _chineseNewYear = <int, (int, int)>{
    2026: (2, 17),
    2027: (2, 6),
    2028: (1, 26),
    2029: (2, 13),
    2030: (2, 3),
    2031: (1, 23),
    2032: (2, 11),
    2033: (1, 31),
    2034: (2, 19),
    2035: (2, 8),
    2036: (1, 28),
    2037: (2, 15),
    2038: (2, 4),
    2039: (1, 24),
    2040: (2, 12),
  };

  /// When the Islamic calendar's [day] of [month] is in [year], within a day
  /// or so: worked out, while the real one waits for the moon to be seen. Its
  /// years are shorter, so that can be twice.
  static Iterable<DateTime> _islamic(int year, int month, int day) sync* {
    final near = (year - 622) * 33 ~/ 32;
    for (var y = near - 1; y <= near + 2; y++) {
      final daysSince1970 =
          day +
          (59 * (month - 1) + 1) ~/ 2 +
          (y - 1) * 354 +
          (3 + 11 * y) ~/ 30 -
          492149;
      final date = DateTime.utc(1970, 1, 1 + daysSince1970);
      if (date.year == year) yield DateTime(year, date.month, date.day);
    }
  }
}

/// How to find the dates of one of the holidays.
class _Rule {
  const _Rule(
    this.id,
    this.name,
    this.type,
    this.dates, {
    this.alsoCalled = '',
    this.staysPut = true,
    this.followsMoon = false,
  });

  final String id;
  final String name;
  final HolidayType type;

  /// Its dates in a year.
  final Iterable<DateTime> Function(int year) dates;
  final String alsoCalled;

  /// Whether it's a holiday on that day by law alone, and never moved.
  final bool staysPut;

  /// Whether its date waits for the moon to be seen.
  final bool followsMoon;

  Holiday on(DateTime date, {required bool isExpected}) => Holiday(
    id: id,
    name: name,
    alsoCalled: alsoCalled,
    type: type,
    date: date,
    isExpected: isExpected,
  );
}
