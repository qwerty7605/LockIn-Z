import 'dart:convert';

import 'package:drift/drift.dart';

import '../../domain/models/phone_calendar.dart';
import '../../domain/models/plan_item.dart';
import '../database/app_database.dart';
import '../services/phone_calendar_service.dart';
import 'planner_repository.dart';

/// Shows the phone's calendar in the planner, if the user wants: reads its
/// events on the phone, and keeps which calendars to show. Nothing from the
/// phone's calendar is saved or sent anywhere.
class PhoneCalendarRepository {
  PhoneCalendarRepository(this._db, {PhoneCalendarService? service})
    : _service = service ?? const DevicePhoneCalendarService();

  final AppDatabase _db;
  final PhoneCalendarService _service;

  /// The setting the choices are kept in. Backups leave it out, as the
  /// calendars belong to this phone.
  static const key = 'phone_calendar';

  /// Whether to show the phone's calendar, and which calendars. Emits
  /// again when they change.
  Stream<PhoneCalendarSettings> watchSettings() => _row()
      .watchSingleOrNull()
      .map((row) => row?.value)
      .distinct()
      .map(_settingsFrom);

  Future<PhoneCalendarSettings> settings() async =>
      _settingsFrom((await _row().getSingleOrNull())?.value);

  Future<void> saveSettings(PhoneCalendarSettings settings) => _db
      .into(_db.settings)
      .insertOnConflictUpdate(
        SettingRow(key: key, value: jsonEncode(settings.toJson())),
      );

  Future<CalendarAccess> access() => _service.access();

  /// Asks the user to let the app read the calendar, unless they already
  /// did or turned it down for good.
  Future<CalendarAccess> askForAccess() async {
    final access = await _service.access();
    return access == CalendarAccess.notAsked ? _service.ask() : access;
  }

  /// Opens the app's page in the phone's settings, where the user can
  /// allow the calendar or take that back.
  Future<void> openPhoneSettings() => _service.openSettings();

  /// The phone's calendars; none if the app may not read them.
  Future<List<PhoneCalendar>> calendars() async =>
      await _service.access() == CalendarAccess.allowed
      ? _service.calendars()
      : const [];

  /// Planner entries for the events from [from] up to [to] in the
  /// calendars shown, as [settings] (or the saved settings) say. None
  /// when the planner doesn't show the phone's calendar, or the app may
  /// not read it.
  Future<List<PlanItem>> items(
    DateTime from,
    DateTime to, {
    PhoneCalendarSettings? settings,
  }) async {
    final chosen = settings ?? await this.settings();
    if (!chosen.on) return const [];
    final ownHolidays = (await PlannerRepository(_db).holidays()).on;
    final calendars = {
      for (final calendar in await this.calendars())
        if (chosen.shows(calendar, ownHolidays: ownHolidays))
          calendar.id: calendar,
    };
    if (calendars.isEmpty) return const [];
    return phonePlanItems(
      await _service.events(from, to, [...calendars.keys]),
      calendars,
    );
  }

  /// Opens [item]'s event in the phone's calendar app.
  Future<void> open(PlanItem item) async {
    if (item.phoneEventId case final id?) await _service.show(id);
  }

  SimpleSelectStatement<$SettingsTable, SettingRow> _row() =>
      _db.select(_db.settings)..where((row) => row.key.equals(key));

  static PhoneCalendarSettings _settingsFrom(String? value) {
    if (value == null) return const PhoneCalendarSettings();
    try {
      return PhoneCalendarSettings.fromJson(jsonDecode(value));
    } on FormatException {
      return const PhoneCalendarSettings();
    }
  }
}
