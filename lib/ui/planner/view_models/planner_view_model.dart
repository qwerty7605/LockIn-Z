import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../data/repositories/notebook_repository.dart';
import '../../../data/repositories/planner_repository.dart';
import '../../../data/repositories/reminder_repository.dart';
import '../../../data/repositories/subject_repository.dart';
import '../../../domain/models/notebook.dart';
import '../../../domain/models/plan_item.dart';
import '../../../domain/models/subject.dart';

/// A deadline coming up, and when.
typedef ComingUp = ({PlanItem item, DateTime start});

/// State and actions for the planner.
class PlannerViewModel extends ChangeNotifier {
  PlannerViewModel({
    required this._plannerRepository,
    required this._notebookRepository,
    required this._reminderRepository,
    SubjectRepository? subjectRepository,
    DateTime Function()? clock,
    DateTime? day,
  }) : _clock = clock ?? DateTime.now {
    final start = day ?? _today;
    _day = DateTime(start.year, start.month, start.day);
    _month = DateTime(start.year, start.month);
    _itemsSubscription = _plannerRepository.watchItems().listen(
      (items) {
        final first = _isLoading;
        _items = items;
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
    _notebooksSubscription = _notebookRepository.watchNotebooks().listen((
      notebooks,
    ) {
      _notebooks = notebooks;
      notifyListeners();
    }, onError: _report);
  }

  /// How far ahead "Coming up" looks.
  static const comingUpDays = 14;

  final PlannerRepository _plannerRepository;
  final NotebookRepository _notebookRepository;
  final ReminderRepository _reminderRepository;
  final DateTime Function() _clock;
  late final StreamSubscription<List<PlanItem>> _itemsSubscription;
  late final StreamSubscription<List<Notebook>> _notebooksSubscription;
  late final StreamSubscription<List<PlanKind>> _kindsSubscription;
  StreamSubscription<List<Subject>>? _subjectsSubscription;
  List<Subject> _subjects = const [];

  List<PlanItem> _items = const [];
  List<PlanKind> _kinds = PlanKind.builtIn;
  List<Notebook> _notebooks = const [];
  bool _isLoading = true;
  bool _hasError = false;
  bool _remindersLate = false;
  bool _isDisposed = false;
  late DateTime _day;
  late DateTime _month;

  bool get isLoading => _isLoading;
  bool get hasError => _hasError;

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
  Future<void> saveKind(PlanKind kind) => _plannerRepository.saveKind(kind);

  /// Deletes a kind the user made; its entries become events.
  Future<void> deleteKind(String id) => _plannerRepository.deleteKind(id);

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

  /// Notebooks entries can be linked to, newest edits first.
  List<Notebook> get notebooks => _notebooks;

  /// Whether reminders may come a few minutes late, because the phone
  /// hasn't allowed exact times.
  bool get remindersLate => _remindersLate;

  /// [day]'s entries: all-day ones first, then by time.
  List<PlanItem> itemsOn(DateTime day) {
    final items = [
      for (final item in _items)
        if (item.occursOn(day)) item,
    ];
    items.sort((a, b) {
      if (a.allDay != b.allDay) return a.allDay ? -1 : 1;
      return a.startOn(day).compareTo(b.startOn(day));
    });
    return items;
  }

  /// The colors of the kinds of entry on [day], for dots on the calendar.
  List<int> colorsOn(DateTime day) =>
      {for (final item in itemsOn(day)) item.kind.color}.take(3).toList();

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
            (item: item, start: start),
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
    }
    notifyListeners();
  }

  /// Shows the month [months] away from the one shown.
  void moveMonth(int months) {
    _month = DateTime(_month.year, _month.month + months);
    notifyListeners();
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
      await _reminderRepository.syncPlanner(await _plannerRepository.items());
      await _checkExact();
    } catch (error, stackTrace) {
      // Entries still save; their reminders are set the next time.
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
  void dispose() {
    _isDisposed = true;
    _itemsSubscription.cancel();
    _notebooksSubscription.cancel();
    _kindsSubscription.cancel();
    _subjectsSubscription?.cancel();
    super.dispose();
  }
}
