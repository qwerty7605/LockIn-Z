import 'dart:async';
import 'dart:convert';

import '../../domain/models/app_look.dart';
import '../../domain/models/days_off.dart';
import '../../domain/models/plan_days.dart';
import '../../domain/models/plan_item.dart';
import '../../domain/models/study_stats.dart';
import '../../domain/models/study_timer.dart';
import '../services/home_screen_widget.dart';
import 'planner_repository.dart';
import 'reminder_repository.dart';
import 'settings_repository.dart';

/// Keeps the home screen widgets up to date: today's planner entries and
/// study time, the study timer, and the exam countdown. They're given what
/// comes next too, so they're right as time goes by before the app opens.
class HomeWidgetRepository {
  HomeWidgetRepository(
    this._planner,
    this._settings,
    this._widget, {
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final PlannerRepository _planner;
  final SettingsRepository _settings;
  final HomeScreenWidget _widget;
  final DateTime Function() _clock;
  StreamSubscription<List<PlanItem>>? _items;
  StreamSubscription<StudyTimer>? _timers;
  StreamSubscription<AppLook>? _looks;
  List<PlanItem>? _lastItems;
  StudyTimer? _lastTimer;
  AppLook? _lastLook;
  Timer? _timer;

  /// How many days ahead the widget is given.
  static const days = 3;

  /// The exam countdown shows at most this many exams, in this many days.
  static const maxExams = 4;
  static const examDays = 200;

  /// How long after a change the widget is redrawn.
  static const delay = Duration(seconds: 1);

  /// Where a widget opened the app, as a link like `lockinz://focus`.
  Stream<Uri> get opened => _widget.opened;

  /// Whether the phone's home screen can add a widget when asked.
  Future<bool> canAdd() => _widget.canAdd();

  /// Asks the home screen to add [kind]; the phone asks the user.
  Future<void> add(HomeScreenWidgetKind kind) => _widget.add(kind);

  /// Starts the study timer, or pauses it, as the timer widget's button
  /// does while the app may be closed, and redraws the widgets.
  Future<void> toggleTimer(ReminderRepository reminders) async {
    final result = await _settings.changeStudyTimer(
      (timer) => timer.toggledAt(_clock().toUtc()),
    );
    await reminders.syncTimer(result.after);
    await _show(
      await _planner.items(),
      result.after,
      await _settings.appLook(),
    );
  }

  /// Redraws the widgets whenever the planner, the study timer or the app's
  /// look changes.
  void startSyncing() {
    _items ??= _planner.watchItems().listen((items) {
      _lastItems = items;
      _showSoon();
    });
    _timers ??= _settings.watchStudyTimer().listen((timer) {
      _lastTimer = timer;
      _showSoon();
    });
    _looks ??= _settings.watchAppLook().listen((look) {
      _lastLook = look;
      _showSoon();
    });
  }

  void _showSoon() {
    final (items, timer, look) = (_lastItems, _lastTimer, _lastLook);
    if (items == null || timer == null || look == null) return;
    _timer?.cancel();
    _timer = Timer(delay, () => unawaited(_show(items, timer, look)));
  }

  Future<void> _show(
    List<PlanItem> items,
    StudyTimer timer,
    AppLook look,
  ) async {
    try {
      await _widget.show({
        ...valuesFor(items, timer, _clock()),
        // They're light or dark as the app is.
        'look': look.dark.name,
      });
    } on Object {
      // A launcher without widgets, or none placed: nothing to show.
    }
  }

  /// What the widget is given for [items] and [timer] at [now].
  static Map<String, Object?> valuesFor(
    List<PlanItem> items,
    StudyTimer timer,
    DateTime now,
  ) {
    final today = DateTime(now.year, now.month, now.day);
    final stats = StudyStats(timer.focusLog);
    final endsAt = timer.endsAt;
    return {
      for (var i = 0; i < days; i++)
        if (StudyStats.addDays(today, i) case final day) ...{
          'plan_${StudyStats.dayKey(day)}': planText(items, day),
          'study_${StudyStats.dayKey(day)}': stats.secondsOn(day) ~/ 60,
        },
      'focus_ends':
          timer.phase == TimerPhase.focus &&
              endsAt != null &&
              endsAt.isAfter(now.toUtc())
          ? endsAt.millisecondsSinceEpoch
          : 0,
      'timer': timerText(timer, now),
      'exams': examsText(items, now),
    };
  }

  /// The timer widget's [timer] at [now], as JSON. `parts` are the parts
  /// running now and those starting by themselves after it, each with its
  /// name `l` and end `e` in milliseconds since 1970. `then` is what shows
  /// once they're over, or now if none runs: the name, the time `left` in
  /// milliseconds, and the button's words `b`. The widget picks what to show
  /// by the time, so it stays right while the app is closed.
  static String timerText(StudyTimer timer, DateTime now) {
    final current = timer.finishedAt(now.toUtc());
    final parts = current.isRunning
        ? [current, ...current.comingParts]
        : const <StudyTimer>[];
    final then = parts.isEmpty
        ? current
        : parts.last.skipped(parts.last.endsAt!);
    return jsonEncode({
      'parts': [
        for (final part in parts)
          {'l': part.partLabel, 'e': part.endsAt!.millisecondsSinceEpoch},
      ],
      'then': {
        'l': then.partLabel,
        'left': then.leftAt(now.toUtc()).inMilliseconds,
        'b': then.isPaused
            ? 'Resume'
            : 'Start ${then.phase.label.toLowerCase()}',
      },
    });
  }

  /// The next exams in [items] from [now]'s day, as JSON: the exam kind's
  /// name `k`, as the user may have renamed it, and up to [maxExams] in the
  /// next [examDays] days, each with its date `d` and title `t`. The widget
  /// counts the days to each itself, so it's right on later days too.
  static String examsText(List<PlanItem> items, DateTime now) {
    final today = DateTime(now.year, now.month, now.day);
    final daysOff = DaysOff(items);
    final exams = [
      for (final item in items)
        if (item.kind.id == PlanKind.exam.id) item,
    ];
    final found = <Map<String, String>>[];
    for (var i = 0; i < examDays && found.length < maxExams; i++) {
      final day = StudyStats.addDays(today, i);
      for (final item in exams) {
        if (item.occursOn(day) && !daysOff.cancels(item, day)) {
          found.add({'d': StudyStats.dayKey(day), 't': item.title});
        }
      }
    }
    return jsonEncode({
      'k': exams.isEmpty ? PlanKind.exam.label : exams.first.kind.label,
      'list': found.take(maxExams).toList(),
    });
  }

  /// [day]'s entries as JSON, all-day ones first and then timed ones in
  /// order, like `{"m": 540, "t": "Class · Cell biology"}` for 9:00. "m" is
  /// minutes after midnight, -1 for all day; the widget writes the time in
  /// the phone's own clock style. Done to-dos are left out, and classes when
  /// there's no class.
  static String planText(List<PlanItem> items, DateTime day) {
    final daysOff = DaysOff(items);
    int minutes(PlanItem item) {
      if (item.allDay) return -1;
      final start = item.startOn(day).toLocal();
      return start.hour * 60 + start.minute;
    }

    return jsonEncode([
      for (final item in PlanDays(items).inOrder(day))
        if (!(item.kind.canBeDone && item.done) && !daysOff.cancels(item, day))
          {'m': minutes(item), 't': item.titleWithKind(' · ')},
    ]);
  }

  void dispose() {
    _timer?.cancel();
    unawaited(_items?.cancel());
    unawaited(_timers?.cancel());
    unawaited(_looks?.cancel());
  }
}
