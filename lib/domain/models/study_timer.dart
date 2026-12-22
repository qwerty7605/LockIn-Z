/// A part of a study round: focus, then a break.
enum TimerPhase {
  focus('Focus'),
  shortBreak('Break'),
  longBreak('Long break');

  const TimerPhase(this.label);

  final String label;

  bool get isBreak => this != focus;
}

/// The sound when a part of the study timer ends.
enum TimerAlarm {
  phone("The phone's sound"),
  chime('Chime'),
  bell('Bell'),
  wood('Wood'),
  beeps('Beeps'),
  silent('No sound');

  const TimerAlarm(this.label);

  final String label;
}

/// A calm sound to study with, which plays while focus runs.
enum CalmSound {
  none('None'),
  rain('Rain'),
  waves('Waves'),
  fire('Fireplace'),
  fan('Fan'),
  hum('Soft hum');

  const CalmSound(this.label);

  final String label;
}

/// A focus timer: a stretch of focus, then a short break, and a long break
/// after a set number of rounds. Each part waits to be started, unless
/// [autoStart]. It's saved with its end time, so it keeps counting while the
/// app is closed.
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
    this.autoStart = false,
    this.alarm = TimerAlarm.phone,
    this.calm = CalmSound.none,
    this.calmVolume = defaultCalmVolume,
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
    final calmVolume = json['calmVolume'];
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
      autoStart: json['autoStart'] == true,
      alarm: TimerAlarm.values.asNameMap()[json['alarm']] ?? TimerAlarm.phone,
      calm: CalmSound.values.asNameMap()[json['calm']] ?? CalmSound.none,
      calmVolume: calmVolume is num
          ? calmVolume.toDouble().clamp(0.05, 1)
          : defaultCalmVolume,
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
  static const defaultCalmVolume = 0.5;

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

  /// Whether the next part starts by itself when one ends, up to the end
  /// of the long break.
  final bool autoStart;

  /// The sound when a part ends.
  final TimerAlarm alarm;

  /// The calm sound that plays while focus runs, and how loud, from 0 to 1.
  final CalmSound calm;
  final double calmVolume;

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

  /// Moves on if the running part is over at [now]: to the next part,
  /// waiting, or started when it ended if [autoStart], as many parts as
  /// ended while the app was closed, until the long break's end.
  StudyTimer finishedAt(DateTime now) {
    var timer = this;
    // A set's parts at most, for a timer left for days.
    for (var i = 0; i <= rounds * 2 && timer.isOverAt(now); i++) {
      final end = timer.endsAt!;
      final setDone = timer.phase == TimerPhase.longBreak;
      timer = timer.skipped(end);
      if (!autoStart || setDone) break;
      timer = timer.started(end);
    }
    return timer;
  }

  /// Starts the part shown, or pauses it if it runs, at [now]; a part that
  /// ended moves on first. What the timer widget's one button does.
  StudyTimer toggledAt(DateTime now) {
    final current = finishedAt(now);
    return current.isRunning ? current.paused(now) : current.started(now);
  }

  /// The part shown, as the user sees it: "Focus · round 1 of 4", or which
  /// break.
  String get partLabel => phase == TimerPhase.focus
      ? 'Focus · round $round of $rounds'
      : phase.label;

  /// The parts that start by themselves after the running one, each with
  /// when it ends; none unless [autoStart].
  List<StudyTimer> get comingParts {
    final parts = <StudyTimer>[];
    var timer = this;
    while (autoStart && timer.phase != TimerPhase.longBreak) {
      final end = timer.endsAt;
      if (end == null || parts.length >= rounds * 2) break;
      timer = timer.skipped(end).started(end);
      parts.add(timer);
    }
    return parts;
  }

  /// This timer with other choices of how it goes on and sounds.
  StudyTimer withChoices({
    bool? autoStart,
    TimerAlarm? alarm,
    CalmSound? calm,
    double? calmVolume,
  }) => _copy(
    autoStart: autoStart,
    alarm: alarm,
    calm: calm,
    calmVolume: calmVolume?.clamp(0.05, 1),
  );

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
    bool? autoStart,
    TimerAlarm? alarm,
    CalmSound? calm,
    double? calmVolume,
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
    autoStart: autoStart ?? this.autoStart,
    alarm: alarm ?? this.alarm,
    calm: calm ?? this.calm,
    calmVolume: calmVolume ?? this.calmVolume,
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
    if (autoStart) 'autoStart': true,
    if (alarm != TimerAlarm.phone) 'alarm': alarm.name,
    if (calm != CalmSound.none) 'calm': calm.name,
    if (calmVolume != defaultCalmVolume) 'calmVolume': calmVolume,
  };
}
