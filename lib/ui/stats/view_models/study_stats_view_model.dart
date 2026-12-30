import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../data/repositories/settings_repository.dart';
import '../../../data/repositories/subject_repository.dart';
import '../../../domain/models/month_names.dart';
import '../../../domain/models/study_stats.dart';
import '../../../domain/models/subject.dart';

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

/// Time studied on one subject in the period shown; [subject] is null for
/// focus without a subject.
typedef SubjectTime = ({Subject? subject, String name, int color, int seconds});

/// Focus time from the study timer, by day, week, month and year.
class StudyStatsViewModel extends ChangeNotifier {
  StudyStatsViewModel({
    required this._settingsRepository,
    SubjectRepository? subjectRepository,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now {
    _anchor = _today;
    _subscription = _settingsRepository.watchStudyTimer().listen((timer) {
      _stats = StudyStats(timer.focusLog, subjectLog: timer.subjectLog);
      _isLoading = false;
      notifyListeners();
    }, onError: _report);
    _subjectsSubscription = subjectRepository?.watchSubjects().listen((
      subjects,
    ) {
      _subjects = subjects;
      notifyListeners();
    }, onError: _report);
  }

  final SettingsRepository _settingsRepository;
  final DateTime Function() _clock;
  late final StreamSubscription<Object?> _subscription;
  StreamSubscription<Object?>? _subjectsSubscription;
  List<Subject> _subjects = const [];

  StudyStats _stats = const StudyStats({});
  bool _isLoading = true;
  StatsPeriod _period = StatsPeriod.week;

  /// A day in the period shown.
  late DateTime _anchor;

  static const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

  bool get isLoading => _isLoading;

  /// Whether the study timer never counted any focus.
  bool get hasNoTime => _stats.totalSeconds == 0;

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
            '${monthNames[d.month - 1].substring(0, 3)} '
            '${d.day}';
        return monday.month == sunday.month
            ? '${short(monday)} – ${sunday.day}, ${sunday.year}'
            : '${short(monday)} – ${short(sunday)}, ${sunday.year}';
      case StatsPeriod.month:
        return '${monthNames[_anchor.month - 1]} ${_anchor.year}';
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
                name: '${monthNames[day.month - 1]} $d',
                seconds: _stats.secondsOn(day),
                isNow: day == today,
              ),
        ];
      case StatsPeriod.year:
        return [
          for (var m = 1; m <= 12; m++)
            (
              label: monthNames[m - 1].substring(0, 1),
              name: monthNames[m - 1],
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
    final (start, end) = _range;
    final last = end.isAfter(today) ? StudyStats.addDays(today, 1) : end;
    final days = last.difference(start).inHours ~/ 24;
    if (days <= 0) return 0;
    return _stats.secondsBetween(start, last) ~/ days;
  }

  /// The first day of the period shown, and the day after its last.
  (DateTime, DateTime) get _range => switch (_period) {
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

  /// Time studied on each subject in the period shown, most first, then
  /// focus without a subject. Empty if no time had a subject.
  List<SubjectTime> get bySubject {
    final (start, end) = _range;
    final seconds = _stats.subjectSecondsBetween(start, end);
    if (seconds.isEmpty) return const [];
    final byId = {for (final subject in _subjects) subject.id: subject};
    final times = <SubjectTime>[
      for (final MapEntry(key: id, value: time) in seconds.entries)
        if (byId[id] case final subject?)
          (
            subject: subject,
            name: subject.name,
            color: subject.color,
            seconds: time,
          )
        else
          (
            subject: null,
            name: 'Deleted subject',
            color: 0xFF9E9E9E,
            seconds: time,
          ),
    ];
    // Deleted subjects go together.
    final deleted = times.where((time) => time.subject == null).toList();
    times.removeWhere((time) => time.subject == null);
    if (deleted.isNotEmpty) {
      times.add((
        subject: null,
        name: 'Deleted subjects',
        color: 0xFF9E9E9E,
        seconds: deleted.fold<int>(0, (a, time) => a + time.seconds),
      ));
    }
    times.sort((a, b) => b.seconds.compareTo(a.seconds));
    final rest =
        _stats.secondsBetween(start, end) -
        seconds.values.fold<int>(0, (a, b) => a + b);
    if (rest >= 60) {
      times.add((
        subject: null,
        name: 'No subject',
        color: 0xFFBDBDBD,
        seconds: rest,
      ));
    }
    return times;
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
    _subjectsSubscription?.cancel();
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
