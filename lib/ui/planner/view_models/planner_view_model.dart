import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../data/repositories/notebook_repository.dart';
import '../../../data/repositories/phone_calendar_repository.dart';
import '../../../data/repositories/planner_repository.dart';
import '../../../data/repositories/reminder_repository.dart';
import '../../../data/repositories/subject_repository.dart';
import '../../../data/services/alarms.dart';
import '../../../data/services/phone_calendar_service.dart';
import '../../../data/services/phone_region.dart';
import '../../../domain/models/class_times.dart';
import '../../../domain/models/days_off.dart';
import '../../../domain/models/holiday_settings.dart';
import '../../../domain/models/holidays.dart';
import '../../../domain/models/notebook.dart';
import '../../../domain/models/phone_calendar.dart';
import '../../../domain/models/plan_days.dart';
import '../../../domain/models/plan_item.dart';
import '../../../domain/models/reminder_preferences.dart';
import '../../../domain/models/subject.dart';

/// A deadline coming up, and when.
typedef ComingUp = ({PlanItem item, DateTime start});

/// When an entry reminds, whether it rings then, and whether it only doesn't
/// as that's in the middle of a class.
typedef PlanReminder = ({DateTime at, bool rings, bool inClass});

/// State and actions for the planner.
class PlannerViewModel extends ChangeNotifier {
  PlannerViewModel({
    required this._plannerRepository,
    required this._notebookRepository,
    required this._reminderRepository,
    SubjectRepository? subjectRepository,
    PhoneCalendarRepository? phoneCalendarRepository,
    this._phoneRegion,
    DateTime Function()? clock,
    DateTime? day,
  }) : _phoneCalendar = phoneCalendarRepository,
       _clock = clock ?? DateTime.now {
    final start = day ?? _today;
    _day = DateTime(start.year, start.month, start.day);
    _month = DateTime(start.year, start.month);
    _itemsSubscription = _plannerRepository.watchItems().listen(
      (items) {
        final first = _isLoading;
        _items = items;
        _days = null;
        _daysOff = DaysOff(items);
        _classes = ClassTimes(items, _daysOff);
        _isLoading = false;
        notifyListeners();
        // Weekly reminders go further ahead each time the planner opens.
        if (first) unawaited(_syncReminders());
      },
      onError: (Object error, StackTrace stackTrace) {
        _report(error, stackTrace);
        _isLoading = false;
        _hasError = true;
        notifyListeners();
      },
    );
    _subjectsSubscription = subjectRepository?.watchSubjects().listen((
      subjects,
    ) {
      _subjects = subjects;
      notifyListeners();
    }, onError: _report);
    _kindsSubscription = _plannerRepository.watchKinds().listen((kinds) {
      _kinds = kinds;
      notifyListeners();
    }, onError: _report);
    _holidaysSubscription = _plannerRepository.watchHolidays().listen((
      holidays,
    ) {
      _holidays = holidays;
      _holidaysKnown = true;
      notifyListeners();
    }, onError: _report);
    _notebooksSubscription = _notebookRepository.watchNotebooks().listen((
      notebooks,
    ) {
      _notebooks = notebooks;
      notifyListeners();
    }, onError: _report);
    _preferencesSubscription = _reminderRepository.watchPreferences().listen((
      preferences,
    ) {
      _preferences = preferences;
      notifyListeners();
    }, onError: _report);
    _phoneSettingsSubscription = phoneCalendarRepository
        ?.watchSettings()
        .listen((settings) {
          _phoneSettings = settings;
          notifyListeners();
          unawaited(refreshPhoneCalendar());
        }, onError: _report);
  }

  /// How far ahead "Coming up" looks.
  static const comingUpDays = 14;

  final PlannerRepository _plannerRepository;
  final NotebookRepository _notebookRepository;
  final ReminderRepository _reminderRepository;
  final PhoneCalendarRepository? _phoneCalendar;
  final PhoneRegion? _phoneRegion;
  final DateTime Function() _clock;
  late final StreamSubscription<List<PlanItem>> _itemsSubscription;
  late final StreamSubscription<List<Notebook>> _notebooksSubscription;
  late final StreamSubscription<List<PlanKind>> _kindsSubscription;
  late final StreamSubscription<HolidaySettings> _holidaysSubscription;
  late final StreamSubscription<ReminderPreferences> _preferencesSubscription;
  StreamSubscription<List<Subject>>? _subjectsSubscription;
  StreamSubscription<PhoneCalendarSettings>? _phoneSettingsSubscription;
  List<Subject> _subjects = const [];

  PhoneCalendarSettings _phoneSettings = const PhoneCalendarSettings();
  CalendarAccess? _phoneAccess;
  List<PhoneCalendar> _phoneCalendars = const [];

  /// The phone's events, as entries, for the months from [_phoneFrom] up
  /// to [_phoneTo].
  List<PlanItem> _phoneItems = const [];
  DateTime? _phoneFrom;
  DateTime? _phoneTo;

  /// Counts reads of the phone's calendar, so an older one finishing late
  /// is ignored.
  int _phoneReads = 0;

  List<PlanItem> _items = const [];

  /// All of the entries by their days, once a day asks for them; null when
  /// they have changed since.
  PlanDays? _days;
  DaysOff _daysOff = DaysOff(const []);
  late ClassTimes _classes = ClassTimes(const [], _daysOff);
  ReminderPreferences _preferences = const ReminderPreferences();
  List<PlanKind> _kinds = PlanKind.builtIn;
  HolidaySettings _holidays = const HolidaySettings();
  bool _holidaysKnown = false;
  List<Notebook> _notebooks = const [];
  bool _isLoading = true;
  bool _hasError = false;
  bool _remindersLate = false;
  List<Alarm> _alarms = const [];
  AlarmState _alarmState = const AlarmState();
  bool _isDisposed = false;
  late DateTime _day;
  late DateTime _month;

  bool get isLoading => _isLoading;
  bool get hasError => _hasError;

  /// The time it is.
  DateTime now() => _clock();

  /// Today's date, in local time.
  DateTime get today => _today;
  DateTime get _today {
    final now = _clock().toLocal();
    return DateTime(now.year, now.month, now.day);
  }

  /// The day whose entries are shown.
  DateTime get day => _day;

  /// The first day of the month shown.
  DateTime get month => _month;

  /// The user's subjects, which entries can be for.
  List<Subject> get subjects => _subjects;

  /// The subject [id], if it's still there.
  Subject? subjectOf(String? id) {
    for (final subject in _subjects) {
      if (subject.id == id) return subject;
    }
    return null;
  }

  /// Every kind of entry, in the user's order, hidden ones too.
  List<PlanKind> get kinds => _kinds;

  /// The kinds offered for new entries.
  List<PlanKind> get kindChoices => [
    for (final kind in _kinds)
      if (!kind.hidden) kind,
  ];

  /// Saves [kind], a new one if its ID is empty.
  Future<void> saveKind(PlanKind kind) async {
    await _plannerRepository.saveKind(kind);
    // Reminders say what it's called, and stay quiet on days off by it.
    await _syncReminders();
  }

  /// Deletes a kind the user made; its entries become events.
  Future<void> deleteKind(String id) async {
    await _plannerRepository.deleteKind(id);
    await _syncReminders();
  }

  /// Moves the kind at [oldIndex] to [to] in the order.
  void moveKind(int oldIndex, int to) {
    if (to == oldIndex || oldIndex < 0 || oldIndex >= _kinds.length) return;
    // Shown at once; the stream confirms it.
    final kinds = [..._kinds];
    kinds.insert(to.clamp(0, kinds.length - 1), kinds.removeAt(oldIndex));
    _kinds = kinds;
    notifyListeners();
    unawaited(_plannerRepository.moveKind(oldIndex, to).catchError(_report));
  }

  /// Whether the planner shows holidays, which ones, and whether there's
  /// class on them.
  HolidaySettings get holidays => _holidays;

  /// Whether the menu has the Philippines' holidays: where the phone's clock
  /// says it's there, and for who had them or was asked before. The phone's
  /// calendar has those of most countries.
  bool get hasHolidays =>
      _holidays.on || _holidays.asked || (_phoneRegion?.isPhilippines ?? false);

  /// Whether to ask if the user wants the Philippines' holidays: once, where
  /// the phone's clock says it's there.
  bool get offersHolidays =>
      _holidaysKnown &&
      !_holidays.on &&
      !_holidays.asked &&
      (_phoneRegion?.isPhilippines ?? false);

  /// Changes what the planner does with holidays. Reminders and alarms of
  /// classes follow.
  Future<void> setHolidays(HolidaySettings settings) async {
    final shows = settings.on != _holidays.on;
    // Shown at once; the stream confirms it. Who turned them on or off has
    // answered whether they want them.
    _holidays = shows ? settings.copyWith(asked: true) : settings;
    notifyListeners();
    await _plannerRepository.saveHolidays(_holidays);
    // The phone's calendar may have the same ones.
    if (shows) await refreshPhoneCalendar();
    await _syncReminders();
  }

  /// The holiday [item] shows; null if it shows none.
  Holiday? holidayOf(PlanItem item) => HolidaySettings.holidayOf(item);

  /// The next time each holiday is, soonest first.
  List<Holiday> get comingHolidays => PhilippineHolidays.comingUp(_today);

  /// The next holiday the planner shows, from today on; null if it shows
  /// none.
  Holiday? get nextHoliday =>
      _holidays.on ? comingHolidays.where(_holidays.shows).firstOrNull : null;

  /// Notebooks entries can be linked to, newest edits first.
  List<Notebook> get notebooks => _notebooks;

  /// Whether reminders may come up to an hour late, because the phone
  /// hasn't allowed exact times.
  bool get remindersLate => _remindersLate;

  /// The alarm that rings next; null when none is set.
  Alarm? get nextAlarm {
    final now = _clock();
    return _alarms.where((alarm) => alarm.at.isAfter(now)).firstOrNull;
  }

  /// Whether this device can ring.
  bool get hasAlarms => _reminderRepository.hasAlarms;

  /// Whether new reminders ring.
  bool get newOnesRing => hasAlarms && _preferences.ring;

  /// How [item] reminds of the time it's on [day]; null if it doesn't.
  PlanReminder? reminderOn(PlanItem item, DateTime day) {
    final at = item.remindsAt(item.startOn(day));
    if (at == null) return null;
    final wantsToRing = hasAlarms && item.rings;
    final inClass =
        wantsToRing &&
        !_preferences.ringInClass &&
        _classes.goOnAt(at, except: item);
    return (at: at, rings: wantsToRing && !inClass, inClass: inClass);
  }

  /// Whether alarms are set that can't ring, as the phone hasn't allowed it.
  bool get alarmsBlocked => nextAlarm != null && !_alarmState.canRing;

  /// Whether alarms are set that are easy to miss, as they aren't loud.
  bool get alarmsSoft => nextAlarm != null && _alarmState.isSoft;

  /// Whether the phone kept an alarm from ringing since the user last looked.
  bool get alarmSilenced => _alarmState.silenced != null;

  /// [day]'s entries, with the phone's events if it shows them: all-day
  /// ones first, then by time.
  List<PlanItem> itemsOn(DateTime day) =>
      (_days ??= PlanDays([..._items, ..._phoneItems])).inOrder(day);

  /// Whether [day] has something on it, for a dot on the calendar. Classes
  /// don't count when there's no class.
  bool hasPlansOn(DateTime day) =>
      itemsOn(day).any((item) => !isOff(item, day));

  /// Whether [item], which is on [day], is off then, as there's no class.
  bool isOff(PlanItem item, DateTime day) => _daysOff.cancels(item, day);

  /// Whether there's no class on [day], all day.
  bool isDayOff(DateTime day) => _daysOff.wholeDay(day) != null;

  /// The kind [addDayOff] adds: the first one offered that means there's no
  /// class; null when they're all hidden.
  PlanKind? get _dayOffKind =>
      kindChoices.where((kind) => kind.isDayOff).firstOrNull;

  /// Whether [day] has classes that are still on, for [addDayOff] to stop.
  bool canAddDayOff(DateTime day) =>
      _dayOffKind != null &&
      _items.any(
        (item) =>
            item.kind.stopsOnDaysOff && item.occursOn(day) && !isOff(item, day),
      );

  /// Says there's no class on [day]. Returns the entry that says so.
  Future<PlanItem?> addDayOff(DateTime day) async {
    final kind = _dayOffKind;
    if (kind == null) return null;
    final now = _clock().toUtc();
    return add(
      PlanItem(
        id: '',
        title: kind.label,
        kind: kind,
        startsAt: DateTime(day.year, day.month, day.day).toUtc(),
        allDay: true,
        createdAt: now,
        updatedAt: now,
      ),
    );
  }

  /// Exams and due dates from today on, for [comingUpDays], that aren't
  /// done, soonest first.
  List<ComingUp> get comingUp {
    final from = _today.toUtc();
    final to = DateTime(
      _today.year,
      _today.month,
      _today.day + comingUpDays,
    ).toUtc();
    final soon = <ComingUp>[
      for (final item in _items)
        if (item.kind.isDeadline && !item.done)
          for (final start in item.startsBetween(from, to))
            if (!isOff(item, start.toLocal())) (item: item, start: start),
    ];
    soon.sort((a, b) => a.start.compareTo(b.start));
    return soon;
  }

  /// Whole days from today to [time]'s date.
  int daysUntil(DateTime time) {
    final local = time.toLocal();
    return DateTime(
          local.year,
          local.month,
          local.day,
        ).difference(_today).inHours ~/
        24;
  }

  /// The title of the notebook [id], if it's still in the list.
  String? notebookTitle(String? id) {
    for (final notebook in _notebooks) {
      if (notebook.id == id) return notebook.title;
    }
    return null;
  }

  void selectDay(DateTime day) {
    _day = DateTime(day.year, day.month, day.day);
    if (_day.year != _month.year || _day.month != _month.month) {
      _month = DateTime(_day.year, _day.month);
      _readPhoneIfNeeded();
    }
    notifyListeners();
  }

  /// Shows the month [months] away from the one shown, and a day in it, or
  /// the plans below the calendar would be of another month: today if it's
  /// there, otherwise the 1st.
  void moveMonth(int months) {
    final month = DateTime(_month.year, _month.month + months);
    final today = _today;
    selectDay(DateTime(today.year, today.month) == month ? today : month);
  }

  /// Whether the planner can show the phone's calendar.
  bool get canShowPhoneCalendar => _phoneCalendar != null;

  /// Whether to show the phone's calendar, and which calendars.
  PhoneCalendarSettings get phoneCalendar => _phoneSettings;

  /// Whether the app may read the phone's calendar, once [loadPhoneCalendars]
  /// has asked the phone.
  CalendarAccess? get phoneAccess => _phoneAccess;

  /// The phone's calendars by account, once [loadPhoneCalendars] has read
  /// them.
  List<PhoneAccount> get phoneAccounts => PhoneAccount.of(_phoneCalendars);

  /// Whether the planner shows the phone's [calendar].
  bool showsPhoneCalendar(PhoneCalendar calendar) =>
      _phoneSettings.shows(calendar, ownHolidays: _holidays.on);

  /// Finds out whether the app may read the phone's calendar, and its
  /// calendars, to choose from.
  Future<void> loadPhoneCalendars() async {
    final repository = _phoneCalendar;
    if (repository == null) return;
    try {
      _phoneAccess = await repository.access();
      _phoneCalendars = await repository.calendars();
    } catch (error, stackTrace) {
      _report(error, stackTrace);
    }
    notifyListeners();
  }

  /// Shows the phone's calendar in the planner, asking the user first if
  /// the phone needs that; or stops showing it. Returns whether it shows.
  Future<bool> setPhoneCalendarOn(bool on) async {
    final repository = _phoneCalendar;
    if (repository == null) return false;
    if (on) {
      try {
        _phoneAccess = await repository.askForAccess();
        if (_phoneAccess == CalendarAccess.allowed) {
          _phoneCalendars = await repository.calendars();
        }
      } catch (error, stackTrace) {
        _report(error, stackTrace);
      }
      if (_phoneAccess != CalendarAccess.allowed) {
        notifyListeners();
        return false;
      }
    } else {
      _phoneItems = const [];
      _days = null;
    }
    _phoneSettings = _phoneSettings.copyWith(on: on);
    notifyListeners();
    // The settings coming back read the calendar again.
    await repository.saveSettings(_phoneSettings);
    return on;
  }

  /// Shows or hides [calendars] of the phone in the planner.
  Future<void> setPhoneCalendarsShown(
    Iterable<PhoneCalendar> calendars,
    bool shown,
  ) async {
    final repository = _phoneCalendar;
    if (repository == null) return;
    _phoneSettings = _phoneSettings.copyWith(
      choices: {
        ..._phoneSettings.choices,
        for (final calendar in calendars) calendar.id: shown,
      },
    );
    notifyListeners();
    await repository.saveSettings(_phoneSettings);
  }

  /// Opens the app's page in the phone's settings, to allow the calendar or
  /// take that back.
  Future<void> openPhoneSettings() async {
    try {
      await _phoneCalendar?.openPhoneSettings();
    } catch (error, stackTrace) {
      _report(error, stackTrace);
    }
  }

  /// Opens the event [item] shows in the phone's calendar app. Returns
  /// whether it could.
  Future<bool> openPhoneEvent(PlanItem item) async {
    try {
      await _phoneCalendar?.open(item);
      return true;
    } catch (error, stackTrace) {
      _report(error, stackTrace);
      return false;
    }
  }

  /// Reads the phone's calendar again for the months around the one
  /// shown, as it may have changed, such as when the app comes back.
  Future<void> refreshPhoneCalendar() async {
    final repository = _phoneCalendar;
    if (repository == null || _isDisposed) return;
    final read = ++_phoneReads;
    final from = DateTime(_month.year, _month.month - 1);
    final to = DateTime(_month.year, _month.month + 3);
    try {
      final items = _phoneSettings.on
          ? await repository.items(from, to, settings: _phoneSettings)
          : const <PlanItem>[];
      if (_isDisposed || read != _phoneReads) return;
      _phoneItems = items;
      _days = null;
      _phoneFrom = from;
      _phoneTo = to;
      notifyListeners();
    } catch (error, stackTrace) {
      _report(error, stackTrace);
    }
  }

  /// Reads the phone's calendar when the month shown, with the weeks around
  /// it, isn't read yet.
  void _readPhoneIfNeeded() {
    if (!_phoneSettings.on) return;
    final from = _phoneFrom;
    final to = _phoneTo;
    if (from != null &&
        to != null &&
        !_month.isBefore(DateTime(from.year, from.month + 1)) &&
        !_month.isAfter(DateTime(to.year, to.month - 2))) {
      return;
    }
    unawaited(refreshPhoneCalendar());
  }

  void goToToday() => selectDay(_today);

  Future<PlanItem> add(PlanItem item) async {
    if (item.remindBefore != null) await _askToNotify();
    final added = await _plannerRepository.add(item);
    await _syncReminders();
    return added;
  }

  Future<void> update(PlanItem item) async {
    if (item.remindBefore != null) await _askToNotify();
    await _plannerRepository.update(item);
    await _syncReminders();
  }

  Future<void> delete(String id) async {
    await _plannerRepository.delete(id);
    await _syncReminders();
  }

  /// Puts [item], which was deleted, back as it was, with its reminder.
  Future<void> putBack(PlanItem item) async {
    await _plannerRepository.putBack(item);
    await _syncReminders();
  }

  Future<void> setDone(String id, bool done) async {
    await _plannerRepository.setDone(id, done);
    await _syncReminders();
  }

  /// Opens the phone's setting for reminders at the exact minute.
  Future<void> allowExactReminders() async {
    await _reminderRepository.askForExact();
    // Sets the reminders again, now on the minute.
    await _syncReminders();
  }

  Future<void> _askToNotify() async {
    try {
      await _reminderRepository.askToNotify();
    } catch (error, stackTrace) {
      _report(error, stackTrace);
    }
  }

  Future<void> _syncReminders() async {
    try {
      _alarms = await _reminderRepository.syncPlanner(
        await _plannerRepository.items(),
      );
      notifyListeners();
    } catch (error, stackTrace) {
      // Entries still save; their reminders are set the next time.
      _report(error, stackTrace);
    }
    await checkPhone();
  }

  /// Asks the phone what it lets reminders and alarms do, as the user may
  /// have changed that in its settings.
  Future<void> checkPhone() async {
    try {
      await _checkExact();
      final state = await _reminderRepository.alarmState();
      if (_isDisposed || state == _alarmState) return;
      _alarmState = state;
      notifyListeners();
    } catch (error, stackTrace) {
      _report(error, stackTrace);
    }
  }

  Future<void> _checkExact() async {
    final late =
        _items.any((item) => item.remindBefore != null) &&
        !await _reminderRepository.canBeExact();
    if (_isDisposed || late == _remindersLate) return;
    _remindersLate = late;
    notifyListeners();
  }

  static void _report(Object error, StackTrace stackTrace) {
    FlutterError.reportError(
      FlutterErrorDetails(
        exception: error,
        stack: stackTrace,
        library: 'planner',
      ),
    );
  }

  @override
  void notifyListeners() {
    // The phone's calendar can answer after the planner closed.
    if (!_isDisposed) super.notifyListeners();
  }

  @override
  void dispose() {
    _isDisposed = true;
    _itemsSubscription.cancel();
    _notebooksSubscription.cancel();
    _kindsSubscription.cancel();
    _holidaysSubscription.cancel();
    _preferencesSubscription.cancel();
    _subjectsSubscription?.cancel();
    _phoneSettingsSubscription?.cancel();
    super.dispose();
  }
}
