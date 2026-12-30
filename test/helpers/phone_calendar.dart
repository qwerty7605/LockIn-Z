import 'package:lockin_z/data/services/phone_calendar_service.dart';
import 'package:lockin_z/domain/models/phone_calendar.dart';

/// A phone's calendar in memory.
class FakePhoneCalendar implements PhoneCalendarService {
  FakePhoneCalendar({
    this.allowed = CalendarAccess.notAsked,
    this.answer = CalendarAccess.allowed,
    List<PhoneCalendar>? calendars,
    List<PhoneEvent>? events,
  }) : calendarList = calendars ?? [],
       eventList = events ?? [];

  /// Whether the app may read it now.
  CalendarAccess allowed;

  /// What the user says when asked.
  CalendarAccess answer;
  final List<PhoneCalendar> calendarList;
  final List<PhoneEvent> eventList;
  int asked = 0;
  int settingsOpened = 0;
  final shown = <String>[];

  /// The ranges events were read for.
  final reads = <(DateTime, DateTime)>[];

  @override
  Future<CalendarAccess> access() async => allowed;

  @override
  Future<CalendarAccess> ask() async {
    asked++;
    return allowed = answer;
  }

  @override
  Future<void> openSettings() async => settingsOpened++;

  @override
  Future<List<PhoneCalendar>> calendars() async {
    if (allowed != CalendarAccess.allowed) throw StateError('Not allowed');
    return calendarList;
  }

  @override
  Future<List<PhoneEvent>> events(
    DateTime from,
    DateTime to,
    List<String> calendarIds,
  ) async {
    if (allowed != CalendarAccess.allowed) throw StateError('Not allowed');
    reads.add((from, to));
    return [
      for (final event in eventList)
        if (calendarIds.contains(event.calendarId) &&
            event.start.isBefore(to) &&
            event.end.isAfter(from))
          event,
    ];
  }

  @override
  Future<void> show(String id) async => shown.add(id);
}
