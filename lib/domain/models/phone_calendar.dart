import 'plan_item.dart';

/// A calendar on the phone, like a Google account's or a holidays one.
class PhoneCalendar {
  const PhoneCalendar({
    required this.id,
    required this.name,
    this.account,
    required this.color,
    this.hiddenOnPhone = false,
    this.isLocal = false,
  });

  /// The phone's ID for it.
  final String id;

  /// What the phone calls it. [label] is for people.
  final String name;

  /// The account it belongs to, like an email address, if the phone says.
  final String? account;

  /// 32-bit ARGB.
  final int color;

  /// Whether the phone's own calendar app hides it.
  final bool hiddenOnPhone;

  /// Whether it's the phone's own, rather than an account's.
  final bool isLocal;

  /// Its name to show. Xiaomi's phones have codes for names, such as
  /// "calendar_displayname_birthday", which this puts in words.
  String get label => !_code.hasMatch(name)
      ? name
      : name.contains('birthday')
      ? 'Birthdays'
      : name.contains('holiday')
      ? 'Holidays'
      : 'Calendar';

  /// A code where there should be a name: small letters in parts with lines
  /// between them.
  static final _code = RegExp(r'^[a-z0-9]+(_[a-z0-9]+)+$');

  /// Whether it has the Philippines' holidays, like Google Calendar's
  /// "Holidays in Philippines", by its name.
  bool get isPhilippineHolidays =>
      _holidays.hasMatch(name) && _philippines.hasMatch(name);

  static final _holidays = RegExp('holiday|pista', caseSensitive: false);
  static final _philippines = RegExp(
    'philippine|pilipinas|pilipino',
    caseSensitive: false,
  );
}

/// The calendars of one of the accounts on a phone.
class PhoneAccount {
  const PhoneAccount({required this.name, required this.calendars});

  /// The account, like an email address; null for the phone's own calendars.
  final String? name;
  final List<PhoneCalendar> calendars;

  /// What to call [calendar], which is one of its own. The main one of an
  /// account has the account's name, which is said already.
  String labelOf(PhoneCalendar calendar) =>
      calendar.name == name ? 'Main calendar' : calendar.label;

  /// [calendars] by account, in the phone's order, with the phone's own at
  /// the end.
  static List<PhoneAccount> of(Iterable<PhoneCalendar> calendars) {
    final byAccount = <String?, List<PhoneCalendar>>{};
    for (final calendar in calendars) {
      final account = calendar.account?.trim() ?? '';
      final isOwn =
          calendar.isLocal ||
          account.isEmpty ||
          PhoneCalendar._code.hasMatch(account);
      (byAccount[isOwn ? null : account] ??= []).add(calendar);
    }
    return [
      for (final MapEntry(key: name, value: calendars) in byAccount.entries)
        if (name != null) PhoneAccount(name: name, calendars: calendars),
      if (byAccount[null] case final own?)
        PhoneAccount(name: null, calendars: own),
    ];
  }
}

/// An event in one of the phone's calendars, once: an event that repeats
/// comes once for each time.
class PhoneEvent {
  const PhoneEvent({
    required this.id,
    required this.calendarId,
    required this.title,
    required this.start,
    required this.end,
    this.allDay = false,
    this.location = '',
  });

  /// The phone's ID for this one time, to open it in the calendar app.
  final String id;
  final String calendarId;
  final String title;

  /// When it starts. For an all-day event, its first day, whatever the
  /// time zone.
  final DateTime start;

  /// When it ends, not included. For an all-day event, the day after its
  /// last.
  final DateTime end;
  final bool allDay;
  final String location;
}

/// Whether the planner shows the phone's calendar, and which of its
/// calendars. It belongs to the phone, so backups leave it out.
class PhoneCalendarSettings {
  const PhoneCalendarSettings({this.on = false, this.choices = const {}});

  /// Whether the planner shows the phone's calendar.
  final bool on;

  /// The user's choice for each calendar, by ID: shown or not. One without
  /// a choice shows unless the phone's own calendar app hides it.
  final Map<String, bool> choices;

  /// Whether the planner shows [calendar]. When it shows the holidays by
  /// itself, as [ownHolidays] says, a calendar with the same ones doesn't
  /// show unless the user wants it to, or they'd all be there twice.
  bool shows(PhoneCalendar calendar, {bool ownHolidays = false}) =>
      choices[calendar.id] ??
      !(calendar.hiddenOnPhone || ownHolidays && calendar.isPhilippineHolidays);

  PhoneCalendarSettings copyWith({bool? on, Map<String, bool>? choices}) =>
      PhoneCalendarSettings(
        on: on ?? this.on,
        choices: choices ?? this.choices,
      );

  Map<String, Object?> toJson() => {'on': on, 'choices': choices};

  /// The settings saved as [json]; the defaults if it isn't them.
  static PhoneCalendarSettings fromJson(Object? json) {
    if (json is! Map<String, Object?>) return const PhoneCalendarSettings();
    final choices = json['choices'];
    return PhoneCalendarSettings(
      on: json['on'] == true,
      choices: {
        if (choices is Map<String, Object?>)
          for (final MapEntry(:key, :value) in choices.entries)
            if (value is bool) key: value,
      },
    );
  }
}

/// The planner entries that show [events] from [calendars]: one for each
/// day an event is on, all day on the days it fills. Events from calendars
/// not in [calendars] are left out.
List<PlanItem> phonePlanItems(
  Iterable<PhoneEvent> events,
  Map<String, PhoneCalendar> calendars,
) {
  final never = DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
  final items = <PlanItem>[];
  for (final event in events) {
    final calendar = calendars[event.calendarId];
    if (calendar == null) continue;
    final kind = PlanKind(
      id: '${PlanKind.phonePrefix}${calendar.id}',
      label: calendar.label,
      color: calendar.color,
    );
    final title = event.title.trim().isEmpty
        ? '(No title)'
        : event.title.trim();
    // An all-day event's days are the same anywhere; a timed one's are the
    // phone's.
    final start = event.allDay ? event.start : event.start.toLocal();
    final end = event.allDay ? event.end : event.end.toLocal();
    var day = DateTime(start.year, start.month, start.day);
    // At most a year of days, so a very long event can't fill the planner.
    for (var count = 0; count < 366; count++) {
      final next = DateTime(day.year, day.month, day.day + 1);
      if (count > 0 && !day.isBefore(event.allDay ? _dateOf(end) : end)) {
        break;
      }
      final from = start.isAfter(day) ? start : day;
      final to = end.isBefore(next) ? end : next;
      final wholeDay =
          event.allDay || (!from.isAfter(day) && !to.isBefore(next));
      items.add(
        PlanItem(
          id:
              '${PlanItem.phonePrefix}${event.id}:'
              '${day.year}${_two(day.month)}${_two(day.day)}',
          title: title,
          kind: kind,
          startsAt: (wholeDay ? day : from).toUtc(),
          endsAt: wholeDay || !to.isAfter(from) ? null : to.toUtc(),
          allDay: wholeDay,
          note: event.location.trim(),
          createdAt: never,
          updatedAt: never,
        ),
      );
      day = next;
    }
  }
  return items;
}

DateTime _dateOf(DateTime time) => DateTime(time.year, time.month, time.day);

String _two(int number) => number.toString().padLeft(2, '0');
