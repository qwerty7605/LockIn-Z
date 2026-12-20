import 'dart:async';

import '../../domain/models/plan_item.dart';
import '../../domain/models/study_stats.dart';
import '../../domain/models/study_timer.dart';
import '../services/home_screen_widget.dart';
import 'planner_repository.dart';
import 'settings_repository.dart';

/// Keeps the home screen widget showing today's planner entries and study
/// time. It's given the next days too, each under its date, so it's right
/// after midnight before the app opens.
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
  List<PlanItem>? _lastItems;
  StudyTimer? _lastTimer;
  Timer? _timer;

  /// How many days ahead the widget is given.
  static const days = 3;

  /// How long after a change the widget is redrawn.
  static const delay = Duration(seconds: 1);

  /// Redraws the widget whenever the planner or the study timer changes.
  void startSyncing() {
    _items ??= _planner.watchItems().listen((items) {
      _lastItems = items;
      _showSoon();
    });
    _timers ??= _settings.watchStudyTimer().listen((timer) {
      _lastTimer = timer;
      _showSoon();
    });
  }

  void _showSoon() {
    final (items, timer) = (_lastItems, _lastTimer);
    if (items == null || timer == null) return;
    _timer?.cancel();
    _timer = Timer(delay, () => unawaited(_show(items, timer)));
  }

  Future<void> _show(List<PlanItem> items, StudyTimer timer) async {
    try {
      await _widget.show(valuesFor(items, timer, _clock()));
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
    };
  }

  /// [day]'s entries, one a line, timed ones in order after all-day ones,
  /// like "9:00 Class · Cell biology". Done to-dos are left out.
  static String planText(List<PlanItem> items, DateTime day) {
    final today = [
      for (final item in items)
        if (item.occursOn(day) && !(item.kind.canBeDone && item.done)) item,
    ];
    int minutes(PlanItem item) {
      if (item.allDay) return -1;
      final start = item.startOn(day).toLocal();
      return start.hour * 60 + start.minute;
    }

    today.sort((a, b) => minutes(a).compareTo(minutes(b)));
    String time(PlanItem item) {
      final start = item.startOn(day).toLocal();
      return '${start.hour}:${start.minute.toString().padLeft(2, '0')}';
    }

    return [
      for (final item in today)
        '${item.allDay ? '' : '${time(item)} '}${item.kind.label} · '
            '${item.title}',
    ].join('\n');
  }

  void dispose() {
    _timer?.cancel();
    unawaited(_items?.cancel());
    unawaited(_timers?.cancel());
  }
}
