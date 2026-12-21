import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:record/record.dart';

/// Records the microphone.
class VoiceRecorder {
  const VoiceRecorder();

  /// AAC at 64 kbit/s, mono: clear speech at about 29 MB an hour.
  ///
  /// Recording never pauses by itself. By default `record` pauses when
  /// another sound takes the audio focus (a call, a notification sound,
  /// a video in another app) or the microphone goes away (a headset
  /// unplugged), and waits for the app to resume, so a lecture would stop
  /// being recorded at the first ping. Ink is matched to the audio by
  /// time, so the audio must not have gaps either: it keeps going through
  /// interruptions (during a call Android records silence), and moves to
  /// the phone's own microphone when a headset's goes away.
  @visibleForTesting
  static const config = RecordConfig(
    encoder: AudioEncoder.aacLc,
    bitRate: 64000,
    sampleRate: 44100,
    numChannels: 1,
    audioInterruption: AudioInterruptionMode.none,
    audioRouteChange: AudioRouteChangeMode.follow,
  );

  /// How loud a moment with no sound at all is at most, in decibels: its
  /// samples are 0, or 1 of 32767. A microphone that hears anything is
  /// louder, even in a quiet room, from its own noise.
  @visibleForTesting
  static const noSound = -90.0;

  /// Whether the app may use the microphone. Asks the user if it hasn't
  /// yet.
  Future<bool> requestPermission() async {
    final recorder = AudioRecorder();
    try {
      return await recorder.hasPermission();
    } finally {
      await recorder.dispose();
    }
  }

  /// Starts recording into a new file at [path], as AAC frames with ADTS
  /// headers. Each frame is written as soon as it's encoded, so the file
  /// stays playable if the app is killed while recording.
  Future<VoiceCapture> start(String path) async {
    final recorder = AudioRecorder();
    try {
      final stream = await recorder.startStream(config);
      final file = File(path).openWrite();
      // Listening at once: the recorder drops audio no one listens to.
      final writing = file.addStream(stream).whenComplete(file.close)
        // Reported when stopping, not as soon as it happens.
        ..ignore();
      return _RecordCapture(recorder, writing);
    } catch (_) {
      await recorder.dispose();
      rethrow;
    }
  }
}

/// A recording in progress.
abstract interface class VoiceCapture {
  /// Stops taking in sound until [resume]. The file just goes on after
  /// the pause, with no gap.
  Future<void> pause();

  Future<void> resume();

  /// Whether the microphone gives no sound at all right now, as when
  /// Android keeps it for a call. Not just quiet.
  Future<bool> isSilent();

  /// Stops recording, paused or not, once everything recorded is in the
  /// file.
  Future<void> stop();
}

class _RecordCapture implements VoiceCapture {
  _RecordCapture(this._recorder, this._writing);

  final AudioRecorder _recorder;
  final Future<void> _writing;
  late final Future<void> _stopped = _stop();

  @override
  Future<void> pause() => _recorder.pause();

  @override
  Future<void> resume() => _recorder.resume();

  @override
  Future<bool> isSilent() async =>
      (await _recorder.getAmplitude()).current <= VoiceRecorder.noSound;

  @override
  Future<void> stop() => _stopped;

  Future<void> _stop() async {
    try {
      // Ends the stream once the last audio is in it.
      await _recorder.stop();
      await _writing;
    } finally {
      await _recorder.dispose();
    }
  }
}
