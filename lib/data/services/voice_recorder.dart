import 'dart:io';

import 'package:record/record.dart';

/// Records the microphone.
class VoiceRecorder {
  const VoiceRecorder();

  /// AAC at 64 kbit/s, mono: clear speech at about 29 MB an hour.
  static const _config = RecordConfig(
    encoder: AudioEncoder.aacLc,
    bitRate: 64000,
    sampleRate: 44100,
    numChannels: 1,
  );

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
      final stream = await recorder.startStream(_config);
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
  /// Stops recording, once everything recorded is in the file.
  Future<void> stop();
}

class _RecordCapture implements VoiceCapture {
  _RecordCapture(this._recorder, this._writing);

  final AudioRecorder _recorder;
  final Future<void> _writing;
  late final Future<void> _stopped = _stop();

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
