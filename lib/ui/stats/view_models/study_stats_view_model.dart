import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../data/repositories/settings_repository.dart';
import '../../../domain/models/study_stats.dart';

/// How much time a chart covers.
enum StatsPeriod {
  week('Week'),
  month('Month'),
  year('Year');

  const StatsPeriod(this.label);

  final String label;
}

/// One bar of the chart.
typedef StatsBar = ({String label, String name, int seconds, bool isNow});

/// Focus time from the study timer, by day, week, month and year.
class StudyStatsViewModel extends ChangeNotifier {
  StudyStatsViewModel({
    required this._settingsRepository,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now {
    _anchor = _today;
    _subscription = _settingsRepository.watchStudyTimer().listen((timer) {
      _stats = StudyStats(timer.focusLog);
      _isLoading = false;
      notifyListeners();
    }, onError: _report);
  }

  final SettingsRepository _settingsRepository;
  final DateTime Function() _clock;
  late final StreamSubscription<Object?> _subscription;

  StudyStats _stats = const StudyStats({});
  bool _isLoading = true;
  StatsPeriod _period = StatsPeriod.week;

  /// A day in the period shown.
  late DateTime _anchor;

  static const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  static const _months = [
    'January', 'February', 'March', 'April', 'May', 'June', 'July', //
    'August', 'September', 'October', 'November', 'December',
  ];

  bool get isLoading => _isLoading;
  StatsPeriod get period => _period;
  StudyStats get stats => _stats;

  DateTime get _today {
    final now = _clock().toLocal();
    return DateTime(now.year, now.month, now.day);
  }

  void setPeriod(StatsPeriod period) {
    _period = period;
    _anchor = _today;
    notifyListeners();
  }

  /// Shows the period before (-1) or after (1) the one shown.
  void move(int by) {
    _anchor = switch (_period) {
      StatsPeriod.week => StudyStats.addDays(_anchor, 7 * by),
      StatsPeriod.month => DateTime(_anchor.year, _anchor.month + by),
      StatsPeriod.year => DateTime(_anchor.year + by),
    };
    notifyListeners();
  }

  /// Whether the period shown has today, so there's none after it.
  bool get isCurrent => switch (_period) {
    StatsPeriod.week =>
      StudyStats.weekStart(_anchor) == StudyStats.weekStart(_today),
    StatsPeriod.month =>
      _anchor.year == _today.year && _anchor.month == _today.month,
    StatsPeriod.year => _anchor.year == _today.year,
  };

  /// The period shown, such as "Dec 14 – 20, 2026".
  String get title {
    switch (_period) {
      case StatsPeriod.week:
        final monday = StudyStats.weekStart(_anchor);
        final sunday = StudyStats.addDays(monday, 6);
        String short(DateTime d) =>
            '${_months[d.month - 1].substring(0, 3)} '
            '${d.day}';
        return monday.month == sunday.month
            ? '${short(monday)} – ${sunday.day}, ${sunday.year}'
            : '${short(monday)} – ${short(sunday)}, ${sunday.year}';
      case StatsPeriod.month:
        return '${_months[_anchor.month - 1]} ${_anchor.year}';
      case StatsPeriod.year:
        return '${_anchor.year}';
    }
  }

  /// The bars of the period shown.
  List<StatsBar> get bars {
    final today = _today;
    switch (_period) {
      case StatsPeriod.week:
        final monday = StudyStats.weekStart(_anchor);
        return [
          for (var i = 0; i < 7; i++)
            if (StudyStats.addDays(monday, i) case final day)
              (
                label: _weekdays[i],
                name: '${_weekdays[i]} ${day.day}',
                seconds: _stats.secondsOn(day),
                isNow: day == today,
              ),
        ];
      case StatsPeriod.month:
        final days = DateTime(_anchor.year, _anchor.month + 1, 0).day;
        return [
          for (var d = 1; d <= days; d++)
            if (DateTime(_anchor.year, _anchor.month, d) case final day)
              (
                label: d == 1 || d % 5 == 0 ? '$d' : '',
                name: '${_months[day.month - 1]} $d',
                seconds: _stats.secondsOn(day),
                isNow: day == today,
              ),
        ];
      case StatsPeriod.year:
        return [
          for (var m = 1; m <= 12; m++)
            (
              label: _months[m - 1].substring(0, 1),
              name: _months[m - 1],
              seconds: _stats.secondsInMonthOf(DateTime(_anchor.year, m)),
              isNow: _anchor.year == today.year && m == today.month,
            ),
        ];
    }
  }

  /// Seconds of focus in the period shown.
  int get periodSeconds => bars.fold(0, (a, bar) => a + bar.seconds);

  /// Seconds of focus each day in the period shown, on average, counting
  /// the days so far.
  int get dailyAverageSeconds {
    final today = _today;
    final (start, end) = switch (_period) {
      StatsPeriod.week => (
        StudyStats.weekStart(_anchor),
        StudyStats.addDays(StudyStats.weekStart(_anchor), 7),
      ),
      StatsPeriod.month => (
        DateTime(_anchor.year, _anchor.month),
        DateTime(_anchor.year, _anchor.month + 1),
      ),
      StatsPeriod.year => (DateTime(_anchor.year), DateTime(_anchor.year + 1)),
    };
    final last = end.isAfter(today) ? StudyStats.addDays(today, 1) : end;
    final days = last.difference(start).inHours ~/ 24;
    if (days <= 0) return 0;
    return _stats.secondsBetween(start, last) ~/ days;
  }

  int get todaySeconds => _stats.secondsOn(_today);
  int get thisWeekSeconds => _stats.secondsInWeekOf(_today);
  int get thisMonthSeconds => _stats.secondsInMonthOf(_today);
  int get streak => _stats.streakTo(_today);

  void _report(Object error, StackTrace stackTrace) => FlutterError.reportError(
    FlutterErrorDetails(
      exception: error,
      stack: stackTrace,
      library: 'study stats',
    ),
  );

  @override
  void dispose() {
    _subscription.cancel();
    super.dispose();
  }
}

/// [seconds] as "2 h 15 min", "45 min" or "0 min".
String formatStudyTime(int seconds) {
  final minutes = seconds ~/ 60;
  if (minutes < 60) return '$minutes min';
  final rest = minutes % 60;
  return rest == 0 ? '${minutes ~/ 60} h' : '${minutes ~/ 60} h $rest min';
}
