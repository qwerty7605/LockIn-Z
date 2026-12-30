import 'dart:async';

import '../../domain/models/study_timer.dart';
import '../services/study_sound_player.dart';

/// The study timer's sounds in the app: the calm sound that goes with
/// focus, which may be a file of the user's, a few seconds of one to hear it,
/// and the alarm sounds.
class StudySoundRepository {
  StudySoundRepository([StudySoundPlayer? player])
    : _player = player ?? StudySoundPlayer();

  final StudySoundPlayer _player;

  /// How long a calm sound plays when picked while focus isn't running.
  static const previewLength = Duration(seconds: 6);

  BackgroundSound _wanted = CalmSound.none;
  double _wantedVolume = StudyTimer.defaultCalmVolume;
  BackgroundSound? _preview;
  double _previewVolume = StudyTimer.defaultCalmVolume;
  Timer? _previewEnd;
  BackgroundSound _playing = CalmSound.none;
  double _playingVolume = StudyTimer.defaultCalmVolume;

  /// The calm sound playing now, or none.
  BackgroundSound get playing => _playing;

  /// Plays [sound] at [volume] from now on, or none, as focus starts and
  /// stops. A sound being tried keeps playing until its time is up.
  void setCalm(BackgroundSound sound, double volume) {
    _wanted = sound;
    _wantedVolume = volume;
    _update();
  }

  /// Plays [sound] at [volume] for [previewLength], to hear it, unless
  /// it's what plays anyway.
  void tryCalm(BackgroundSound sound, double volume) {
    _previewEnd?.cancel();
    if (sound == CalmSound.none || sound == _wanted) {
      _preview = null;
      _update();
      return;
    }
    _preview = sound;
    _previewVolume = volume;
    _previewEnd = Timer(previewLength, () {
      _preview = null;
      _update();
    });
    _update();
  }

  /// Changes how loud the calm sound is, while the user picks it.
  void setCalmVolume(double volume) {
    if (_preview != null) {
      _previewVolume = volume;
    } else {
      _wantedVolume = volume;
    }
    if (_playing == CalmSound.none) return;
    _playingVolume = volume;
    _player.setCalmVolume(volume);
  }

  /// Plays [alarm] once, to hear it.
  Future<void> tryAlarm(TimerAlarm alarm) => _player.playAlarm(alarm);

  void _update() {
    final sound = _preview ?? _wanted;
    final volume = _preview != null ? _previewVolume : _wantedVolume;
    if (sound == CalmSound.none) {
      if (_playing == CalmSound.none) return;
      _playing = CalmSound.none;
      unawaited(_player.stopCalm());
      return;
    }
    if (sound == _playing && volume == _playingVolume) return;
    _playing = sound;
    _playingVolume = volume;
    unawaited(_player.playCalm(sound, volume));
  }

  /// Stops every sound.
  Future<void> close() {
    _previewEnd?.cancel();
    _preview = null;
    _wanted = CalmSound.none;
    _playing = CalmSound.none;
    return _player.close();
  }
}
