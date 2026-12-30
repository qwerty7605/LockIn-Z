import 'holidays.dart';
import 'plan_item.dart';

/// Whether the planner shows the Philippines' holidays, which ones, and
/// whether there's class on them.
class HolidaySettings {
  const HolidaySettings({
    this.on = false,
    this.asked = false,
    this.noClass = true,
    this.color = firstColor,
    this.hidden = const {},
    this.dayOff = const {},
  });

  /// Their color until the user picks another.
  static const firstColor = 0xFFC2185B;

  /// Whether the planner shows them.
  final bool on;

  /// Whether the user was asked if they want them, which is done once.
  final bool asked;

  /// Whether classes are off on them.
  final bool noClass;

  /// Their color, 32-bit ARGB.
  final int color;

  /// The IDs of those the user doesn't want to see.
  final Set<String> hidden;

  /// Where the user says whether there's class: by a holiday's ID for every
  /// year, or by its ID and date for one that isn't declared yet.
  final Map<String, bool> dayOff;

  /// Whether the planner shows [holiday].
  bool shows(Holiday holiday) => on && !hidden.contains(holiday.id);

  /// Whether classes are off on [holiday]: on days schools close, unless the
  /// user says otherwise. One that isn't declared yet may turn out to be
  /// another day, and an alarm kept quiet on a wrong guess is a class missed,
  /// so there it's only what the user says.
  bool isDayOff(Holiday holiday) =>
      noClass &&
      (dayOff[_key(holiday)] ?? (!holiday.isExpected && holiday.type.isDayOff));

  static String _key(Holiday holiday) =>
      holiday.isExpected ? '${holiday.id} ${holiday.day}' : holiday.id;

  HolidaySettings withShown(Holiday holiday, bool shown) => copyWith(
    hidden: shown ? ({...hidden}..remove(holiday.id)) : {...hidden, holiday.id},
  );

  HolidaySettings withDayOff(Holiday holiday, bool isDayOff) =>
      copyWith(dayOff: {...dayOff, _key(holiday): isDayOff});

  HolidaySettings copyWith({
    bool? on,
    bool? asked,
    bool? noClass,
    int? color,
    Set<String>? hidden,
    Map<String, bool>? dayOff,
  }) => HolidaySettings(
    on: on ?? this.on,
    asked: asked ?? this.asked,
    noClass: noClass ?? this.noClass,
    color: color ?? this.color,
    hidden: hidden ?? this.hidden,
    dayOff: dayOff ?? this.dayOff,
  );

  Map<String, Object?> toJson() => {
    'on': on,
    'asked': asked,
    'noClass': noClass,
    'color': color,
    'hidden': hidden.toList(),
    'dayOff': dayOff,
  };

  /// The settings saved as [json]; the defaults if it isn't them. Holidays
  /// there are none of are left out.
  static HolidaySettings fromJson(Object? json) {
    if (json is! Map<String, Object?>) return const HolidaySettings();
    final hidden = json['hidden'];
    final dayOff = json['dayOff'];
    return HolidaySettings(
      on: json['on'] == true,
      asked: json['asked'] == true,
      noClass: json['noClass'] != false,
      color: switch (json['color']) {
        final int color => color,
        _ => firstColor,
      },
      hidden: {
        if (hidden is List<Object?>)
          for (final id in hidden)
            if (id is String && PhilippineHolidays.ids.contains(id)) id,
      },
      dayOff: {
        if (dayOff is Map<String, Object?>)
          for (final MapEntry(:key, :value) in dayOff.entries)
            if (value is bool && _isKey(key)) key: value,
      },
    );
  }

  static final _date = RegExp(r'^20\d\d-\d\d-\d\d$');

  static bool _isKey(String key) => switch (key.split(' ')) {
    [final id] => PhilippineHolidays.ids.contains(id),
    [final id, final date] =>
      PhilippineHolidays.ids.contains(id) && _date.hasMatch(date),
    _ => false,
  };

  /// Planner entries for the holidays shown, from last year's, so what's
  /// past stays as it was, to those three years after [now]'s.
  List<PlanItem> itemsAround(DateTime now) => [
    for (var year = now.year - 1; on && year <= now.year + 3; year++)
      for (final holiday in PhilippineHolidays.inYear(year))
        if (shows(holiday)) _itemFor(holiday),
  ];

  PlanItem _itemFor(Holiday holiday) {
    final isOff = isDayOff(holiday);
    final never = DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
    return PlanItem(
      id: '${PlanItem.holidayPrefix}${holiday.id}:${holiday.day}',
      title: holiday.name,
      kind: PlanKind(
        id: isOff ? PlanKind.holidayId : '${PlanKind.holidayId}:class',
        label: 'Holiday',
        color: color,
        isDayOff: isOff,
      ),
      startsAt: holiday.date.toUtc(),
      allDay: true,
      createdAt: never,
      updatedAt: never,
    );
  }

  /// The holiday [item] shows; null if it shows none.
  static Holiday? holidayOf(PlanItem item) {
    if (!item.isHoliday) return null;
    return PhilippineHolidays.inYear(item.firstDate.year)
        .where(
          (holiday) =>
              item.id ==
              '${PlanItem.holidayPrefix}${holiday.id}:${holiday.day}',
        )
        .firstOrNull;
  }

  @override
  bool operator ==(Object other) =>
      other is HolidaySettings &&
      other.on == on &&
      other.asked == asked &&
      other.noClass == noClass &&
      other.color == color &&
      other.hidden.length == hidden.length &&
      other.hidden.containsAll(hidden) &&
      other.dayOff.length == dayOff.length &&
      dayOff.entries.every((entry) => other.dayOff[entry.key] == entry.value);

  @override
  int get hashCode => Object.hash(
    on,
    asked,
    noClass,
    color,
    Object.hashAllUnordered(hidden),
    Object.hashAllUnordered(dayOff.keys),
  );
}
