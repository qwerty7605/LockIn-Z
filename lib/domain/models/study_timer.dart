/// A part of a study round: focus, then a break.
enum TimerPhase {
  focus('Focus'),
  shortBreak('Break'),
  longBreak('Long break');

  const TimerPhase(this.label);

  final String label;

  bool get isBreak => this != focus;
}

/// A focus timer: a stretch of focus, then a short break, and a long break
/// after a set number of rounds. Each part waits to be started. It's saved
/// with its end time, so it keeps counting while the app is closed.
class StudyTimer {
  const StudyTimer({
    this.focus = defaultFocus,
    this.shortBreak = defaultShortBreak,
    this.longBreak = defaultLongBreak,
    this.rounds = defaultRounds,
    this.phase = TimerPhase.focus,
    this.round = 1,
    this.endsAt,
    this.pausedLeft,
    this.focusLog = const {},
    this.subjectId,
    this.counted = Duration.zero,
    this.subjectLog = const {},
  });

  factory StudyTimer.fromJson(Object? json) {
    if (json is! Map<String, Object?>) return const StudyTimer();
    Duration minutes(String key, Duration fallback, int max) =>
        switch (json[key]) {
          final int value when value >= 1 && value <= max => Duration(
            minutes: value,
          ),
          _ => fallback,
        };
    final rounds = json['rounds'];
    final round = json['round'];
    final left = json['pausedLeft'];
    final counted = json['counted'];
    return StudyTimer(
      focus: minutes('focus', defaultFocus, maxMinutes),
      shortBreak: minutes('shortBreak', defaultShortBreak, maxMinutes),
      longBreak: minutes('longBreak', defaultLongBreak, maxMinutes),
      rounds: rounds is int && rounds >= 1 && rounds <= maxRounds
          ? rounds
          : defaultRounds,
      phase: TimerPhase.values.asNameMap()[json['phase']] ?? TimerPhase.focus,
      round: round is int && round >= 1 ? round : 1,
      endsAt: switch (json['endsAt']) {
        final String value => DateTime.tryParse(value)?.toUtc(),
        _ => null,
      },
      pausedLeft: left is int && left >= 0 ? Duration(seconds: left) : null,
      focusLog: {
        if (json['focusLog'] case final Map<String, Object?> log)
          for (final MapEntry(:key, :value) in log.entries)
            if (value is int && value > 0) key: value,
      },
      subjectId: switch (json['subject']) {
        final String id when id.isNotEmpty => id,
        _ => null,
      },
      counted: counted is int && counted > 0
          ? Duration(seconds: counted)
          : Duration.zero,
      subjectLog: subjectLogFromJson(json['subjectLog']),
    );
  }

  /// Reads a [subjectLog] kept as JSON; damaged parts are left out.
  static Map<String, Map<String, int>> subjectLogFromJson(Object? json) => {
    if (json case final Map<String, Object?> log)
      for (final MapEntry(:key, :value) in log.entries)
        if (value case final Map<String, Object?> subjects)
          key: {
            for (final MapEntry(key: id, value: seconds) in subjects.entries)
              if (seconds is int && seconds > 0) id: seconds,
          },
  };

  static const defaultFocus = Duration(minutes: 25);
  static const defaultShortBreak = Duration(minutes: 5);
  static const defaultLongBreak = Duration(minutes: 15);
  static const defaultRounds = 4;
  static const maxMinutes = 180;
  static const maxRounds = 12;

  /// How many days of focus time are kept.
  static const logDays = 800;

  final Duration focus;
  final Duration shortBreak;
  final Duration longBreak;

  /// Focus stretches before a long break.
  final int rounds;

  final TimerPhase phase;

  /// Which focus stretch this is, from 1 to [rounds].
  final int round;

  /// When the running part ends; null unless it's running.
  final DateTime? endsAt;

  /// What was left when it was paused; null unless it's paused.
  final Duration? pausedLeft;

  /// Seconds of focus by day, as `yyyy-mm-dd` in local time.
  final Map<String, int> focusLog;

  /// The subject being studied, a `Subject.id`; null for none.
  final String? subjectId;

  /// How much of the focus shown is in [focusLog] already, because the
  /// subject changed part way through it.
  final Duration counted;

  /// Seconds of focus by day, as in [focusLog], then by subject ID. Focus
  /// without a subject is only in [focusLog].
  final Map<String, Map<String, int>> subjectLog;

  bool get isRunning => endsAt != null;
  bool get isPaused => pausedLeft != null;

  /// Whether the part shown hasn't started.
  bool get isWaiting => !isRunning && !isPaused;

  Duration lengthOf(TimerPhase phase) => switch (phase) {
    TimerPhase.focus => focus,
    TimerPhase.shortBreak => shortBreak,
    TimerPhase.longBreak => longBreak,
  };

  /// What's left of the part shown at [now].
  Duration leftAt(DateTime now) {
    if (endsAt case final endsAt?) {
      final left = endsAt.difference(now);
      return left.isNegative ? Duration.zero : left;
    }
    return pausedLeft ?? lengthOf(phase);
  }

  /// Whether the running part is over at [now].
  bool isOverAt(DateTime now) => isRunning && leftAt(now) == Duration.zero;

  /// What's next after the part shown.
  TimerPhase get nextPhase => switch (phase) {
    TimerPhase.focus =>
      round >= rounds ? TimerPhase.longBreak : TimerPhase.shortBreak,
    _ => TimerPhase.focus,
  };

  StudyTimer started(DateTime now) =>
      isRunning ? this : _copy(endsAt: now.add(leftAt(now)), pausedLeft: null);

  StudyTimer paused(DateTime now) =>
      isRunning ? _copy(endsAt: null, pausedLeft: leftAt(now)) : this;

  /// Moves on to the next part, waiting to start, counting the focus done.
  StudyTimer skipped(DateTime now) {
    final next = nextPhase;
    return _logged(now)._copy(
      phase: next,
      round: switch (phase) {
        TimerPhase.focus => round,
        TimerPhase.shortBreak => round + 1,
        TimerPhase.longBreak => 1,
      },
      endsAt: null,
      pausedLeft: null,
    );
  }

  /// Studying [subjectId] from [now] on, or no subject. Focus done so far
  /// counts for the subject studied until now.
  StudyTimer withSubject(String? subjectId, DateTime now) {
    if (subjectId == this.subjectId) return this;
    return _logged(now, goingOn: true)._copy(subjectId: () => subjectId);
  }

  /// Moves on if the running part is over at [now].
  StudyTimer finishedAt(DateTime now) => isOverAt(now) ? skipped(now) : this;

  /// Back to the first focus stretch, counting the focus done.
  StudyTimer stopped(DateTime now) => _logged(now)
      ._copy(phase: TimerPhase.focus, round: 1, endsAt: null, pausedLeft: null);

  /// New lengths; a part that hasn't started takes its new length.
  /// This timer with [log] as its focus time per day.
  StudyTimer withFocusLog(Map<String, int> log) => _copy(focusLog: log);

  StudyTimer withLengths({
    Duration? focus,
    Duration? shortBreak,
    Duration? longBreak,
    int? rounds,
  }) => _copy(
    focus: focus,
    shortBreak: shortBreak,
    longBreak: longBreak,
    rounds: rounds,
    round: rounds != null && round > rounds ? rounds : null,
  );

  /// Minutes of focus on [day]'s date, in local time.
  int focusMinutesOn(DateTime day) => (focusLog[_dayKey(day)] ?? 0) ~/ 60;

  /// This timer with [log] as its focus time per day and subject.
  StudyTimer withSubjectLog(Map<String, Map<String, int>> log) =>
      _copy(subjectLog: log);

  /// Counts the focus done so far in the part shown and not counted yet.
  /// [goingOn], the part goes on, so what's counted is remembered.
  StudyTimer _logged(DateTime now, {bool goingOn = false}) {
    if (phase != TimerPhase.focus) return this;
    final done = focus - leftAt(now);
    final seconds = (done - counted).inSeconds;
    final after = goingOn ? done : Duration.zero;
    if (seconds <= 0) return _copy(counted: after);
    final today = _dayKey(now);
    final oldest = _dayKey(now.subtract(const Duration(days: logDays)));
    final subject = subjectId;
    return _copy(
      counted: after,
      focusLog: {
        for (final MapEntry(:key, :value) in focusLog.entries)
          if (key.compareTo(oldest) > 0) key: value,
        today: (focusLog[today] ?? 0) + seconds,
      },
      subjectLog: subject == null
          ? null
          : {
              for (final MapEntry(:key, :value) in subjectLog.entries)
                if (key.compareTo(oldest) > 0) key: value,
              today: {
                ...?subjectLog[today],
                subject: (subjectLog[today]?[subject] ?? 0) + seconds,
              },
            },
    );
  }

  static String _dayKey(DateTime time) {
    final local = time.toLocal();
    String two(int n) => n.toString().padLeft(2, '0');
    return '${local.year}-${two(local.month)}-${two(local.day)}';
  }

  StudyTimer _copy({
    Duration? focus,
    Duration? shortBreak,
    Duration? longBreak,
    int? rounds,
    TimerPhase? phase,
    int? round,
    Object? endsAt = _keep,
    Object? pausedLeft = _keep,
    Map<String, int>? focusLog,
    String? Function()? subjectId,
    Duration? counted,
    Map<String, Map<String, int>>? subjectLog,
  }) => StudyTimer(
    focus: focus ?? this.focus,
    shortBreak: shortBreak ?? this.shortBreak,
    longBreak: longBreak ?? this.longBreak,
    rounds: rounds ?? this.rounds,
    phase: phase ?? this.phase,
    round: round ?? this.round,
    endsAt: endsAt == _keep ? this.endsAt : endsAt as DateTime?,
    pausedLeft: pausedLeft == _keep ? this.pausedLeft : pausedLeft as Duration?,
    focusLog: focusLog ?? this.focusLog,
    subjectId: subjectId == null ? this.subjectId : subjectId(),
    counted: counted ?? this.counted,
    subjectLog: subjectLog ?? this.subjectLog,
  );

  static const _keep = Object();

  Map<String, Object?> toJson() => {
    'focus': focus.inMinutes,
    'shortBreak': shortBreak.inMinutes,
    'longBreak': longBreak.inMinutes,
    'rounds': rounds,
    'phase': phase.name,
    'round': round,
    'endsAt': endsAt?.toUtc().toIso8601String(),
    'pausedLeft': pausedLeft?.inSeconds,
    'focusLog': focusLog,
    'subject': subjectId,
    'counted': counted.inSeconds,
    'subjectLog': subjectLog,
  };
}
