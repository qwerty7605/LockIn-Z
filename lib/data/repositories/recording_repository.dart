import 'dart:async';

import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../domain/models/recording.dart';
import '../database/app_database.dart';
import '../database/kept_files.dart';
import '../services/background_recording.dart';
import '../services/call_status.dart';
import '../services/device_permissions.dart';
import '../services/m4a_packer.dart';
import '../services/recording_store.dart';
import '../services/voice_player.dart';
import '../services/voice_recorder.dart';

/// Records audio into notebooks, keeps the recordings and plays them.
///
/// Audio is written to a file as it's recorded, and the file is finished
/// when recording stops. A recording cut off by the app being killed keeps
/// what was written, and is finished the next time its notebook opens.
class RecordingRepository {
  RecordingRepository(
    this._db,
    this._store, {
    this._recorder = const VoiceRecorder(),
    this._player = const VoicePlayer(),
    this._packer = const M4aPacker(),
    this._background = const BackgroundRecording(),
    this._calls = const CallStatus(),
    this._permissions = const DevicePermissions(),
    this._uuid = const Uuid(),
    DateTime Function()? clock,
  }) : _clock = clock ?? (() => DateTime.now().toUtc());

  final AppDatabase _db;
  final RecordingStore _store;
  final VoiceRecorder _recorder;
  final VoicePlayer _player;
  final M4aPacker _packer;
  final BackgroundRecording _background;
  final CallStatus _calls;
  final DevicePermissions _permissions;
  final Uuid _uuid;
  final DateTime Function() _clock;

  /// The recordings still recording, whose files cleanups leave alone.
  final _recording = <String>{};

  /// Whether something is being recorded into an open notebook now, or the
  /// recording is paused.
  bool get isRecording => _recording.isNotEmpty;

  /// The notebook being recorded into, paused or not; null if none is.
  /// There's one microphone, so of notebooks open side by side only one
  /// records.
  String? get recordingInto => _recordingInto;
  String? _recordingInto;

  /// Completes once the microphone and the notification are free again,
  /// after a recording is stopped.
  Future<void> _ended = Future.value();

  /// Finishing recordings and cleanups run one at a time, so no two of
  /// them work on the same files.
  Future<void> _busy = Future.value();

  /// Whether the app may use the microphone. Asks the user if it hasn't
  /// yet.
  Future<bool> requestMicrophone() => _recorder.requestPermission();

  /// Asks the user whether the app may show the notification that says it's
  /// recording. Recording works without it.
  Future<void> requestNotifications() => _permissions.requestNotifications();

  /// Opens the device's settings where the user can let the app use the
  /// microphone, after they said no.
  Future<void> openPermissionSettings() => _permissions.openSettings();

  /// The recordings of notebook [notebookId], oldest first, as they change.
  Stream<List<Recording>> watchRecordings(String notebookId) =>
      (_db.select(_db.recordings)
            ..where((row) => row.notebookId.equals(notebookId))
            ..orderBy([(row) => OrderingTerm(expression: row.startedAt)]))
          .watch()
          .map((rows) => [for (final row in rows) _toRecording(row)]);

  /// Starts recording into notebook [notebookId]. Recording goes on in the
  /// background until it's stopped.
  Future<ActiveRecording> startRecording(String notebookId) async {
    if (_recordingInto != null) throw StateError('Already recording');
    final id = _uuid.v7();
    _recording.add(id);
    _recordingInto = notebookId;
    VoiceCapture? capture;
    try {
      await _ended;
      // Or it would be in the recording.
      await _playing?.pause();
      final path = await _store.newCapturePath(id);
      await _background.start();
      capture = await _recorder.start(path);
      final startedAt = _clock();
      await _db
          .into(_db.recordings)
          .insert(
            RecordingsCompanion.insert(
              id: id,
              notebookId: notebookId,
              startedAt: startedAt,
              createdAt: startedAt,
              updatedAt: startedAt,
            ),
          );
      final started = capture;
      return ActiveRecording._(
        Recording(id: id, notebookId: notebookId, startedAt: startedAt),
        started,
        _background,
        _calls,
        () => _stop(id, started),
      );
    } catch (_) {
      try {
        await capture?.stop();
        await _background.stop();
        await _store.delete(id);
      } finally {
        _recording.remove(id);
        _recordingInto = null;
      }
      rethrow;
    }
  }

  /// Opens finished recording [id], to [play]. [close] it when done.
  Future<AudioPlayback> open(String id) async =>
      _player.open(await _store.pathOf(id));

  /// What was played last, if it's still open.
  AudioPlayback? _playing;

  /// Plays [playback]. What plays in a notebook open beside this one pauses:
  /// nobody can follow two at once.
  Future<void> play(AudioPlayback playback) async {
    final before = _playing;
    _playing = playback;
    if (before != null && before != playback) await before.pause();
    await playback.play();
  }

  Future<void> close(AudioPlayback playback) {
    if (_playing == playback) _playing = null;
    return playback.close();
  }

  /// Deletes recording [id] and its audio. Ink written during it stays.
  Future<void> deleteRecording(String id) => _oneAtATime(() async {
    if (_recording.contains(id)) throw StateError('Still recording');
    await _db.transaction(() async {
      final row = await (_db.select(
        _db.recordings,
      )..where((row) => row.id.equals(id))).getSingleOrNull();
      if (row == null) return;
      await (_db.delete(
        _db.recordings,
      )..where((row) => row.id.equals(id))).go();
      if (row.durationMs != null) await _touchNotebook(row.notebookId);
    });
    await _store.delete(id);
  });

  /// Finishes the recordings that were cut off, of notebook [notebookId]
  /// or else of every notebook, and deletes those that hold no audio.
  Future<void> finishCutOff([String? notebookId]) => _oneAtATime(() async {
    final unfinished =
        await (_db.select(_db.recordings)..where(
              (row) => notebookId == null
                  ? row.durationMs.isNull()
                  : row.notebookId.equals(notebookId) & row.durationMs.isNull(),
            ))
            .get();
    for (final row in unfinished) {
      if (!_recording.contains(row.id)) await _finish(row.id);
    }
  });

  /// Deletes the files of recordings that no longer exist, such as those
  /// of deleted notebooks.
  Future<void> deleteUnusedFiles() => _oneAtATime(() async {
    final kept = {
      for (final row in await _db.select(_db.recordings).get()) row.id,
      // Saved versions may still have deleted recordings.
      ...await filesKeptForHistory(_db),
    };
    for (final id in await _store.fileIds()) {
      if (!kept.contains(id) && !_recording.contains(id)) {
        await _store.delete(id);
      }
    }
  });

  Future<Recording?> _stop(String id, VoiceCapture capture) async {
    _recordingInto = null;
    final ended = Completer<void>();
    _ended = ended.future;
    try {
      await capture.stop();
    } finally {
      // If stopping failed, the recording is finished like a cut-off one,
      // the next time its notebook opens.
      _recording.remove(id);
      await _background.stop().whenComplete(ended.complete);
    }
    return _oneAtATime(() => _finish(id));
  }

  /// Repacks recording [id] as M4A and saves how long it is, or deletes it
  /// if it holds no audio. Returns it, or null if it's gone.
  Future<Recording?> _finish(String id) async {
    final row = await (_db.select(
      _db.recordings,
    )..where((row) => row.id.equals(id))).getSingleOrNull();
    if (row == null) {
      await _store.delete(id);
      return null;
    }
    if (row.durationMs != null) {
      await _store.deleteCapture(id);
      return _toRecording(row);
    }
    final duration = await _packer.pack(
      await _store.capturePath(id),
      await _store.pathOf(id),
    );
    if (duration == null) {
      await (_db.delete(
        _db.recordings,
      )..where((row) => row.id.equals(id))).go();
      await _store.delete(id);
      return null;
    }
    final finished = row.copyWith(
      durationMs: Value(duration.inMilliseconds),
      updatedAt: _clock(),
    );
    await _db.transaction(() async {
      await _db.update(_db.recordings).replace(finished);
      await _touchNotebook(row.notebookId);
    });
    // Only now: until the duration is saved, the frames are what counts.
    await _store.deleteCapture(id);
    return _toRecording(finished);
  }

  /// Marks notebook [id] as changed: a finished recording is part of it,
  /// so a backup must take it along.
  Future<void> _touchNotebook(String id) =>
      (_db.update(_db.notebooks)..where((row) => row.id.equals(id))).write(
        NotebooksCompanion(updatedAt: Value(_clock())),
      );

  Future<T> _oneAtATime<T>(Future<T> Function() task) {
    final result = _busy.then((_) => task());
    _busy = result.then<void>((_) {}, onError: (_) {});
    return result;
  }

  static Recording _toRecording(RecordingRow row) => Recording(
    id: row.id,
    notebookId: row.notebookId,
    startedAt: row.startedAt,
    duration: switch (row.durationMs) {
      final ms? => Duration(milliseconds: ms),
      null => null,
    },
  );
}

/// A recording in progress.
class ActiveRecording {
  ActiveRecording._(
    this.recording,
    this._capture,
    this._background,
    this._calls,
    this._stop,
  );

  /// The recording so far, which has no duration yet.
  final Recording recording;
  final VoiceCapture _capture;
  final BackgroundRecording _background;
  final CallStatus _calls;
  final Future<Recording?> Function() _stop;
  late final Future<Recording?> _stopped = _stop();
  var _paused = false;
  var _stopping = false;

  /// Whether recording is paused.
  bool get isPaused => _paused;

  /// Pauses recording until [resume]. The time paused isn't in the
  /// recording.
  Future<void> pause() async {
    if (_paused || _stopping) return;
    await _capture.pause();
    _paused = true;
    await _background.pause();
  }

  /// Goes on recording after a pause. If it fails, such as when no
  /// microphone is left, recording stays paused.
  Future<void> resume() async {
    if (!_paused || _stopping) return;
    await _capture.resume();
    _paused = false;
    await _background.resume();
  }

  /// Why the recording gets no sound right now. Null if it does, if it's
  /// paused, or once it's stopped.
  Future<NoSoundReason?> whyNoSound() async {
    if (_paused || _stopping || !await _capture.isSilent()) return null;
    return await _calls.isOnCall() ? NoSoundReason.call : NoSoundReason.unknown;
  }

  /// Stops recording, paused or not, and finishes the file. Returns the
  /// finished recording, or null if nothing was recorded.
  Future<Recording?> stop() {
    _stopping = true;
    return _stopped;
  }
}
