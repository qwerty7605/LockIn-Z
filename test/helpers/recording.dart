import 'dart:async';

import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/recording_repository.dart';
import 'package:lockin_z/data/services/background_recording.dart';
import 'package:lockin_z/data/services/call_status.dart';
import 'package:lockin_z/data/services/m4a_packer.dart';
import 'package:lockin_z/data/services/recording_store.dart';
import 'package:lockin_z/data/services/voice_player.dart';
import 'package:lockin_z/data/services/voice_recorder.dart';
import 'package:path/path.dart' as p;

import 'device_permissions.dart';

/// Keeps the recordings' files as paths only.
class MemoryRecordingStore implements RecordingStore {
  final files = <String>{};

  @override
  Future<String> capturePath(String id) async => '/recordings/$id.aac';

  @override
  Future<String> pathOf(String id) async => '/recordings/$id.m4a';

  @override
  Future<String> newCapturePath(String id) => capturePath(id);

  @override
  Future<void> moveIn(String id, String sourcePath) async =>
      files.add(await pathOf(id));

  @override
  Future<void> copy(String fromId, String toId) async {
    if (files.contains(await pathOf(fromId))) files.add(await pathOf(toId));
  }

  @override
  Future<void> deleteCapture(String id) async =>
      files.remove(await capturePath(id));

  @override
  Future<void> delete(String id) async {
    files
      ..remove(await capturePath(id))
      ..remove(await pathOf(id));
  }

  @override
  Future<Set<String>> fileIds() async => {
    for (final path in files) p.basenameWithoutExtension(path),
  };

  @override
  Future<Set<String>> finishedIds() async => {
    for (final path in files)
      if (p.extension(path) == '.m4a') p.basenameWithoutExtension(path),
  };
}

/// Records nothing, but makes each capture's file in [store].
class FakeVoiceRecorder implements VoiceRecorder {
  FakeVoiceRecorder(this.store);

  final MemoryRecordingStore store;

  /// Whether the user lets the app use the microphone.
  var allowed = true;

  /// What starting throws, if anything.
  Object? startError;

  /// Holds each start, once its file is made, until it completes.
  Completer<void>? holdStart;

  final captures = <FakeVoiceCapture>[];

  /// How often the user was asked, or would have been.
  var timesAsked = 0;

  /// What asking throws, if anything.
  Object? askError;

  @override
  Future<bool> requestPermission() async {
    timesAsked++;
    if (askError case final error?) throw error;
    return allowed;
  }

  @override
  Future<VoiceCapture> start(String path) async {
    if (startError case final error?) throw error;
    store.files.add(path);
    await holdStart?.future;
    final capture = FakeVoiceCapture(path);
    captures.add(capture);
    return capture;
  }
}

class FakeVoiceCapture implements VoiceCapture {
  FakeVoiceCapture(this.path);

  final String path;
  var paused = false;
  var stopped = false;

  /// Whether the microphone gives no sound.
  var silent = false;

  /// What checking for sound throws, if anything.
  Object? silenceError;

  /// What resuming throws, if anything.
  Object? resumeError;

  /// What stopping throws, if anything.
  Object? stopError;

  @override
  Future<void> pause() async => paused = true;

  @override
  Future<void> resume() async {
    if (resumeError case final error?) throw error;
    paused = false;
  }

  @override
  Future<bool> isSilent() async {
    if (silenceError case final error?) throw error;
    return silent;
  }

  @override
  Future<void> stop() async {
    stopped = true;
    if (stopError case final error?) throw error;
  }
}

/// Makes the M4A file in [store] if the recorded file is there, and says
/// it's [duration] long. A null [duration] means nothing was recorded.
class FakeM4aPacker implements M4aPacker {
  FakeM4aPacker(this.store);

  final MemoryRecordingStore store;
  Duration? duration = const Duration(seconds: 90);

  @override
  Future<Duration?> pack(String aacPath, String m4aPath) async {
    if (duration == null || !store.files.contains(aacPath)) return null;
    store.files.add(m4aPath);
    return duration;
  }
}

/// Opens recordings that play only when told to.
class FakeVoicePlayer implements VoicePlayer {
  /// How long the opened recordings are.
  var duration = const Duration(seconds: 90);

  /// What opening throws, if anything.
  Object? openError;

  final opened = <FakeAudioPlayback>[];

  @override
  Future<AudioPlayback> open(String path) async {
    if (openError case final error?) throw error;
    final playback = FakeAudioPlayback(path, duration);
    opened.add(playback);
    return playback;
  }
}

class FakeAudioPlayback implements AudioPlayback {
  FakeAudioPlayback(this.path, this.duration);

  final String path;

  @override
  final Duration duration;

  final _positions = StreamController<Duration>.broadcast();
  final _playing = StreamController<bool>.broadcast();
  var position = Duration.zero;
  var isPlaying = false;
  var speed = 1.0;
  var closed = false;

  @override
  Stream<Duration> get positions => _positions.stream;

  @override
  Stream<bool> get playing => _playing.stream;

  @override
  Future<void> play() async => _playing.add(isPlaying = true);

  @override
  Future<void> pause() async => _playing.add(isPlaying = false);

  @override
  Future<void> seek(Duration position) async => playTo(position);

  @override
  Future<void> setSpeed(double speed) async => this.speed = speed;

  @override
  Future<void> close() async {
    closed = true;
    await _positions.close();
    await _playing.close();
  }

  /// Moves to [position], as playing does.
  void playTo(Duration position) => _positions.add(this.position = position);
}

class FakeBackgroundRecording implements BackgroundRecording {
  var running = false;

  /// Whether the notification says recording is paused.
  var paused = false;

  @override
  Future<void> start() async => running = true;

  @override
  Future<void> pause() async => paused = true;

  @override
  Future<void> resume() async => paused = false;

  @override
  Future<void> stop() async => running = false;
}

class FakeCallStatus implements CallStatus {
  var onCall = false;

  @override
  Future<bool> isOnCall() async => onCall;
}

/// Fakes of everything [RecordingRepository] uses outside the database.
class FakeRecordingParts {
  final store = MemoryRecordingStore();
  late final recorder = FakeVoiceRecorder(store);
  late final packer = FakeM4aPacker(store);
  final player = FakeVoicePlayer();
  final background = FakeBackgroundRecording();
  final calls = FakeCallStatus();
  final permissions = FakeDevicePermissions();

  RecordingRepository repository(
    AppDatabase db, {
    DateTime Function()? clock,
  }) => RecordingRepository(
    db,
    store,
    recorder: recorder,
    player: player,
    packer: packer,
    background: background,
    calls: calls,
    permissions: permissions,
    clock: clock,
  );
}
