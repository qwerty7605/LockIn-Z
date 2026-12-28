import 'package:device_calendar_plus/device_calendar_plus.dart';

import '../../domain/models/phone_calendar.dart';

/// Whether the app may read the phone's calendar.
enum CalendarAccess {
  /// It may.
  allowed,

  /// Not asked yet, or turned down in a way the phone can ask again.
  notAsked,

  /// Turned down for good, or not allowed on this phone: only the phone's
  /// settings can allow it now.
  denied,
}

/// Reads the phone's calendars and their events. It never changes them.
abstract interface class PhoneCalendarService {
  Future<CalendarAccess> access();

  /// Asks the user to let the app read the calendar.
  Future<CalendarAccess> ask();

  /// Opens the app's page in the phone's settings.
  Future<void> openSettings();

  Future<List<PhoneCalendar>> calendars();

  /// The events in [calendarIds] that overlap [from] up to [to], once for
  /// each time they happen, cancelled ones left out.
  Future<List<PhoneEvent>> events(
    DateTime from,
    DateTime to,
    List<String> calendarIds,
  );

  /// Opens the event [id] in the phone's calendar app.
  Future<void> show(String id);
}

/// [PhoneCalendarService] on the phone's own calendar: Android's calendar
/// provider, or iOS's EventKit.
class DevicePhoneCalendarService implements PhoneCalendarService {
  const DevicePhoneCalendarService();

  /// For calendars without a color of their own.
  static const _gray = 0xFF546E7A;

  DeviceCalendar get _plugin => DeviceCalendar.instance;

  @override
  Future<CalendarAccess> access() async =>
      _accessOf(await _plugin.hasPermissions());

  @override
  Future<CalendarAccess> ask() async =>
      _accessOf(await _plugin.requestPermissions());

  @override
  Future<void> openSettings() => _plugin.openAppSettings();

  @override
  Future<List<PhoneCalendar>> calendars() async => [
    for (final calendar in await _plugin.listCalendars())
      PhoneCalendar(
        id: calendar.id,
        name: calendar.name.trim().isEmpty ? 'Calendar' : calendar.name.trim(),
        account: calendar.accountName,
        color: (calendar.color?.toARGB32() ?? _gray) | 0xFF000000,
        hiddenOnPhone: calendar.hidden,
        // "LOCAL" on Android, and "local" on iOS.
        isLocal: calendar.accountType?.toLowerCase() == 'local',
      ),
  ];

  @override
  Future<List<PhoneEvent>> events(
    DateTime from,
    DateTime to,
    List<String> calendarIds,
  ) async {
    if (calendarIds.isEmpty || !to.isAfter(from)) return const [];
    return [
      for (final event in await _plugin.listEvents(
        from,
        to,
        calendarIds: calendarIds,
      ))
        if (event.status != EventStatus.canceled)
          PhoneEvent(
            id: event.instanceId,
            calendarId: event.calendarId,
            title: event.title,
            start: event.startDate,
            end: event.endDate,
            allDay: event.isAllDay,
            location: event.location ?? '',
          ),
    ];
  }

  @override
  Future<void> show(String id) => _plugin.showEventModal(id);

  static CalendarAccess _accessOf(CalendarPermissionStatus status) =>
      switch (status) {
        CalendarPermissionStatus.granted => CalendarAccess.allowed,
        CalendarPermissionStatus.writeOnly ||
        CalendarPermissionStatus.notDetermined => CalendarAccess.notAsked,
        CalendarPermissionStatus.denied ||
        CalendarPermissionStatus.restricted => CalendarAccess.denied,
      };
}
