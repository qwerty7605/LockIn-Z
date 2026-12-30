import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../data/repositories/reminder_repository.dart';
import '../../../data/repositories/settings_repository.dart';
import '../../../data/repositories/study_sound_repository.dart';
import '../../../data/repositories/subject_repository.dart';
import '../../../domain/models/study_timer.dart';
import '../../../domain/models/subject.dart';

/// State and actions for the study timer, shown on several screens at once;
/// they all show the same saved timer.
class StudyTimerViewModel extends ChangeNotifier {
  StudyTimerViewModel({
    required this._settingsRepository,
    required this._reminderRepository,
    SubjectRepository? subjectRepository,
    this._soundRepository,
    DateTime Function()? clock,
  }) : _clock = clock ?? (() => DateTime.now().toUtc()) {
    _subjectsSubscription = subjectRepository?.watchSubjects().listen((
      subjects,
    ) {
      _subjects = subjects;
      notifyListeners();
    }, onError: _report);
    _subscription = _settingsRepository.watchStudyTimer().listen((timer) {
      _timer = timer;
      _isLoading = false;
      _updateTicker();
      notifyListeners();
    }, onError: _report);
  }

  final SettingsRepository _settingsRepository;
  final ReminderRepository _reminderRepository;
  final StudySoundRepository? _soundRepository;
  final DateTime Function() _clock;
  late final StreamSubscription<StudyTimer> _subscription;
  StreamSubscription<List<Subject>>? _subjectsSubscription;
  List<Subject> _subjects = const [];
  final _finished = StreamController<TimerPhase>.broadcast();
  Timer? _ticker;
  bool _isLoading = true;
  bool _isFinishing = false;
  bool _isDisposed = false;

  StudyTimer _timer = const StudyTimer();

  StudyTimer get timer => _timer;
  bool get isLoading => _isLoading;

  /// What's left of the part shown.
  Duration get left => _timer.leftAt(_clock());

  /// Whether the timer is running or paused, rather than waiting at the
  /// start of a round.
  bool get isActive => !_timer.isWaiting;

  /// Whether there's something to stop, rather than being at the very start.
  bool get canStop => isActive || _timer.round > 1 || _timer.phase.isBreak;

  int get focusMinutesToday => _timer.focusMinutesOn(_clock());

  /// The user's subjects, in their order.
  List<Subject> get subjects => _subjects;

  /// The subject being studied, if any.
  Subject? get subject {
    final id = _timer.subjectId;
    if (id == null) return null;
    for (final subject in _subjects) {
      if (subject.id == id) return subject;
    }
    return null;
  }

  /// Studies the subject with this ID from now on, or none.
  Future<void> setSubject(String? id) =>
      _change((timer) => timer.withSubject(id, _clock()));

  /// The part that just ended, once, on one of the screens showing it.
  Stream<TimerPhase> get finished => _finished.stream;

  Future<void> start() async {
    // The phone tells the user when it ends, even with the app closed.
    try {
      await _reminderRepository.askToNotify();
    } catch (error, stackTrace) {
      _report(error, stackTrace);
    }
    await _change((timer) => timer.started(_clock()));
  }

  Future<void> pause() => _change((timer) => timer.paused(_clock()));
  Future<void> skip() => _change((timer) => timer.skipped(_clock()));
  Future<void> stop() => _change((timer) => timer.stopped(_clock()));

  Future<void> setLengths({
    Duration? focus,
    Duration? shortBreak,
    Duration? longBreak,
    int? rounds,
  }) => _change(
    (timer) => timer.withLengths(
      focus: focus,
      shortBreak: shortBreak,
      longBreak: longBreak,
      rounds: rounds,
    ),
  );

  /// Whether the next part starts by itself when one ends.
  Future<void> setAutoStart(bool autoStart) =>
      _change((timer) => timer.withChoices(autoStart: autoStart));

  /// Picks the sound when a part ends, and plays it once.
  Future<void> setAlarm(TimerAlarm alarm) {
    final sounds = _soundRepository;
    if (sounds != null) unawaited(sounds.tryAlarm(alarm));
    return _change((timer) => timer.withChoices(alarm: alarm));
  }

  /// Picks the calm sound to focus with. When focus isn't running, it
  /// plays for a few seconds, to hear it.
  Future<void> setCalm(CalmSound calm) {
    final timer = _timer.finishedAt(_clock());
    if (!(timer.isRunning && timer.phase == TimerPhase.focus)) {
      _soundRepository?.tryCalm(calm, timer.calmVolume);
    }
    return _change((timer) => timer.withChoices(calm: calm));
  }

  /// The calm sound gets [volume] loud while the user drags its slider.
  void changeCalmVolume(double volume) =>
      _soundRepository?.setCalmVolume(volume);

  /// Keeps [volume] as the calm sound's loudness.
  Future<void> setCalmVolume(double volume) =>
      _change((timer) => timer.withChoices(calmVolume: volume));

  Future<void> _change(StudyTimer Function(StudyTimer) change) async {
    final result = await _settingsRepository.changeStudyTimer(change);
    await _syncReminder(result.after);
    if (_isDisposed) return;
    _timer = result.after;
    _updateTicker();
    notifyListeners();
  }

  void _updateTicker() {
    if (_timer.isRunning) {
      _ticker ??= Timer.periodic(const Duration(seconds: 1), (_) => _tick());
      if (_timer.isOverAt(_clock())) unawaited(_finish());
    } else {
      _ticker?.cancel();
      _ticker = null;
    }
  }

  void _tick() {
    if (_timer.isOverAt(_clock())) {
      unawaited(_finish());
    } else {
      notifyListeners();
    }
  }

  /// Moves on from the part that ended. Only the screen whose change moves
  /// it on tells the user.
  Future<void> _finish() async {
    if (_isFinishing) return;
    _isFinishing = true;
    try {
      final now = _clock();
      final result = await _settingsRepository.changeStudyTimer(
        (timer) => timer.finishedAt(now),
      );
      // The phone's notification has just shown, and stays until the
      // user clears it or starts the next part.
      if (_isDisposed) return;
      if (result.before.isOverAt(now)) _finished.add(result.before.phase);
      _timer = result.after;
      _updateTicker();
      notifyListeners();
    } catch (error, stackTrace) {
      _report(error, stackTrace);
    } finally {
      _isFinishing = false;
    }
  }

  Future<void> _syncReminder(StudyTimer timer) async {
    try {
      await _reminderRepository.syncTimer(timer);
    } catch (error, stackTrace) {
      _report(error, stackTrace);
    }
  }

  static void _report(Object error, StackTrace stackTrace) {
    FlutterError.reportError(
      FlutterErrorDetails(
        exception: error,
        stack: stackTrace,
        library: 'study timer',
      ),
    );
  }

  @override
  void dispose() {
    _isDisposed = true;
    _ticker?.cancel();
    _subscription.cancel();
    _subjectsSubscription?.cancel();
    _finished.close();
    super.dispose();
  }
}
