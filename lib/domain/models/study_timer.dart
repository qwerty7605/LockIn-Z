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
    );
  }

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

  /// Counts the focus done so far in the part shown.
  StudyTimer _logged(DateTime now) {
    if (phase != TimerPhase.focus) return this;
    final seconds = (focus - leftAt(now)).inSeconds;
    if (seconds <= 0) return this;
    final today = _dayKey(now);
    final oldest = _dayKey(now.subtract(const Duration(days: logDays)));
    return _copy(
      focusLog: {
        for (final MapEntry(:key, :value) in focusLog.entries)
          if (key.compareTo(oldest) > 0) key: value,
        today: (focusLog[today] ?? 0) + seconds,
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
  };
}
