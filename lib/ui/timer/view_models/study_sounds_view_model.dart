import 'dart:async';

import 'package:flutter/widgets.dart';

import '../../../data/repositories/settings_repository.dart';
import '../../../data/repositories/study_sound_repository.dart';
import '../../../domain/models/study_timer.dart';

/// Plays the calm sound the user picked while focus runs and the app is
/// open, for the whole app, whichever screen shows. The sound pauses while
/// the app is away, as the phone may stop it then anyway.
class StudySoundsViewModel extends ChangeNotifier {
  StudySoundsViewModel({
    required this._settingsRepository,
    required this._soundRepository,
    DateTime Function()? clock,
  }) : _clock = clock ?? (() => DateTime.now().toUtc()) {
    _subscription = _settingsRepository.watchStudyTimer().listen((timer) {
      _timer = timer;
      _update();
    }, onError: _report);
    _lifecycle = AppLifecycleListener(
      onStateChange: (state) {
        // Inactive is the app still showing, under the notification shade
        // or a notice from the phone.
        _inFront = switch (state) {
          AppLifecycleState.resumed || AppLifecycleState.inactive => true,
          _ => false,
        };
        _update();
      },
    );
  }

  final SettingsRepository _settingsRepository;
  final StudySoundRepository _soundRepository;
  final DateTime Function() _clock;
  late final StreamSubscription<StudyTimer> _subscription;
  late final AppLifecycleListener _lifecycle;
  StudyTimer? _timer;
  bool _inFront = true;
  Timer? _partEnd;

  /// The calm sound playing now, or none.
  BackgroundSound get playing => _soundRepository.playing;

  void _update() {
    _partEnd?.cancel();
    _partEnd = null;
    final saved = _timer;
    if (saved == null) return;
    final now = _clock();
    // The part that runs now, even if no screen has moved the timer on.
    final timer = saved.finishedAt(now);
    final focusing = timer.isRunning && timer.phase == TimerPhase.focus;
    final before = playing;
    _soundRepository.setCalm(
      focusing ? timer.calm : CalmSound.none,
      timer.calmVolume,
      isAway: !_inFront,
    );
    if (timer.endsAt case final endsAt? when _inFront) {
      // Looks again when the part ends: a break needs quiet.
      _partEnd = Timer(endsAt.difference(now), _update);
    }
    if (playing != before) notifyListeners();
  }

  static void _report(Object error, StackTrace stackTrace) {
    FlutterError.reportError(
      FlutterErrorDetails(
        exception: error,
        stack: stackTrace,
        library: 'study timer sounds',
      ),
    );
  }

  @override
  void dispose() {
    _partEnd?.cancel();
    _lifecycle.dispose();
    unawaited(_subscription.cancel());
    _soundRepository.setCalm(CalmSound.none, 0);
    super.dispose();
  }
}
