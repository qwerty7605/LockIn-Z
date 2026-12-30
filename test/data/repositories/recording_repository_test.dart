import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/notebook_repository.dart';
import 'package:lockin_z/data/repositories/recording_repository.dart';
import 'package:lockin_z/domain/models/recording.dart';

import '../../helpers/recording.dart';

void main() {
  late AppDatabase db;
  late FakeRecordingParts parts;
  late RecordingRepository recordings;
  late String notebook;
  late DateTime now;

  setUp(() async {
    now = DateTime.utc(2026, 12, 16, 9);
    db = AppDatabase(NativeDatabase.memory());
    parts = FakeRecordingParts();
    recordings = parts.repository(db, clock: () => now);
    notebook = (await NotebookRepository(db).createNotebook('Biology')).id;
  });

  tearDown(() => db.close());

  Future<List<Recording>> saved([String? notebookId]) =>
      recordings.watchRecordings(notebookId ?? notebook).first;

  test('records into a notebook in the background until stopped', () async {
    expect(recordings.isRecording, isFalse);
    final active = await recordings.startRecording(notebook);

    expect(recordings.isRecording, isTrue);
    expect(active.recording.startedAt, now);
    expect(active.recording.duration, isNull);
    expect(parts.background.running, isTrue);
    final capture = parts.recorder.captures.single;
    expect(capture.path, '/recordings/${active.recording.id}.aac');
    expect((await saved()).single.duration, isNull);

    now = now.add(const Duration(minutes: 2));
    final finished = await active.stop();

    expect(recordings.isRecording, isFalse);
    expect(capture.stopped, isTrue);
    expect(parts.background.running, isFalse);
    expect(finished!.duration, const Duration(seconds: 90));
    expect((await saved()).single.duration, const Duration(seconds: 90));
    expect(parts.store.files, {'/recordings/${active.recording.id}.m4a'});
  });

  test('pauses and resumes, the notification saying so', () async {
    final active = await recordings.startRecording(notebook);
    final capture = parts.recorder.captures.single;

    await active.pause();
    expect((active.isPaused, capture.paused), (true, true));
    expect(parts.background.paused, isTrue);

    await active.resume();
    expect((active.isPaused, capture.paused), (false, false));
    expect(parts.background.paused, isFalse);
  });

  test('stays paused when resuming fails', () async {
    final active = await recordings.startRecording(notebook);
    await active.pause();
    parts.recorder.captures.single.resumeError = Exception('No microphone');

    await expectLater(active.resume(), throwsException);

    expect(active.isPaused, isTrue);
    expect(parts.background.paused, isTrue);
  });

  test('tells why a recording gets no sound', () async {
    final active = await recordings.startRecording(notebook);
    final capture = parts.recorder.captures.single;
    expect(await active.whyNoSound(), isNull);

    capture.silent = true;
    expect(await active.whyNoSound(), NoSoundReason.unknown);

    parts.calls.onCall = true;
    expect(await active.whyNoSound(), NoSoundReason.call);

    // A call doesn't matter while the microphone is heard.
    capture.silent = false;
    expect(await active.whyNoSound(), isNull);

    // Paused, and once stopped, there's nothing to hear.
    capture.silent = true;
    await active.pause();
    expect(await active.whyNoSound(), isNull);
    await active.stop();
    expect(await active.whyNoSound(), isNull);
  });

  test('finishes a recording stopped while paused', () async {
    final active = await recordings.startRecording(notebook);
    await active.pause();

    final finished = await active.stop();
    await active.resume();

    expect(finished?.duration, const Duration(seconds: 90));
    expect(parts.recorder.captures.single.paused, isTrue);
    expect(parts.background.running, isFalse);
  });

  test('lists a notebook’s recordings, oldest first', () async {
    final other = (await NotebookRepository(db).createNotebook('Math')).id;
    final first = await recordings.startRecording(notebook);
    await first.stop();
    now = now.add(const Duration(hours: 1));
    final second = await recordings.startRecording(notebook);
    await second.stop();
    await (await recordings.startRecording(other)).stop();

    expect((await saved()).map((recording) => recording.id), [
      first.recording.id,
      second.recording.id,
    ]);
  });

  test('stopping twice stops once', () async {
    final active = await recordings.startRecording(notebook);

    final results = await Future.wait([active.stop(), active.stop()]);

    expect(results[0], same(results[1]));
  });

  test('drops recordings without audio', () async {
    parts.packer.duration = null;
    final active = await recordings.startRecording(notebook);

    expect(await active.stop(), isNull);
    expect(await saved(), isEmpty);
    expect(parts.store.files, isEmpty);
  });

  test('leaves nothing behind when recording can’t start', () async {
    parts.recorder.startError = Exception('Microphone busy');

    await expectLater(recordings.startRecording(notebook), throwsException);

    expect(await saved(), isEmpty);
    expect(parts.store.files, isEmpty);
    expect(parts.background.running, isFalse);
  });

  test('finishes recordings that were cut off', () async {
    // As left by an app killed while recording.
    await recordings.startRecording(notebook);
    final cutOff = parts.recorder.captures.single.path;
    final restarted = parts.repository(db, clock: () => now);
    now = now.add(const Duration(minutes: 1));
    final stillRecording = await restarted.startRecording(notebook);

    await restarted.finishCutOff(notebook);

    final [finished, recording] = await saved();
    expect(finished.duration, const Duration(seconds: 90));
    expect(recording.id, stillRecording.recording.id);
    expect(recording.duration, isNull);
    expect(parts.store.files, contains(parts.recorder.captures.last.path));
    expect(parts.store.files, isNot(contains(cutOff)));
  });

  test('finishes the cut-off recordings of every notebook', () async {
    final other = (await NotebookRepository(db).createNotebook('Math')).id;
    // Killed while recording, twice.
    await recordings.startRecording(notebook);
    await parts.repository(db, clock: () => now).startRecording(other);
    final restarted = parts.repository(db, clock: () => now);

    await restarted.finishCutOff();

    final rows = await db.select(db.recordings).get();
    expect(rows, hasLength(2));
    expect(rows.map((row) => row.durationMs), everyElement(isNotNull));
  });

  test('finishes a recording later if stopping fails', () async {
    final active = await recordings.startRecording(notebook);
    parts.recorder.captures.single.stopError = Exception('Recorder failed');

    await expectLater(active.stop(), throwsException);
    expect(parts.background.running, isFalse);
    expect((await saved()).single.duration, isNull);

    await recordings.finishCutOff(notebook);

    expect((await saved()).single.duration, const Duration(seconds: 90));
  });

  test('deletes files whose recordings are gone', () async {
    final notebooks = NotebookRepository(db);
    final other = (await notebooks.createNotebook('Math')).id;
    await (await recordings.startRecording(notebook)).stop();
    final kept = await recordings.startRecording(other);
    await kept.stop();
    // Left by an app killed before it saved the recording's record.
    parts.store.files.add('/recordings/lost.aac');
    // A recording starting: its file is in use before its record is
    // saved.
    final hold = parts.recorder.holdStart = Completer();
    final starting = recordings.startRecording(other);
    await pumpEventQueue();

    await notebooks.deleteNotebook(notebook);
    await recordings.deleteUnusedFiles();
    hold.complete();
    final started = await starting;

    expect(parts.store.files, {
      '/recordings/${kept.recording.id}.m4a',
      '/recordings/${started.recording.id}.aac',
    });
  });

  test('opens finished recordings to play', () async {
    final active = await recordings.startRecording(notebook);
    await active.stop();

    final playback = await recordings.open(active.recording.id);

    expect(playback.duration, const Duration(seconds: 90));
    expect(
      parts.player.opened.single.path,
      '/recordings/${active.recording.id}.m4a',
    );
  });

  test('records into one notebook at a time', () async {
    final other = (await NotebookRepository(db).createNotebook('Physics')).id;
    expect(recordings.recordingInto, isNull);
    final active = await recordings.startRecording(notebook);
    expect(recordings.recordingInto, notebook);
    await active.pause();
    expect(recordings.recordingInto, notebook);

    await expectLater(recordings.startRecording(other), throwsStateError);
    expect(parts.recorder.captures, hasLength(1));
    expect(parts.background.running, isTrue);
    expect(await saved(other), isEmpty);

    // The next one waits for the microphone, and keeps its notification.
    final stopping = active.stop();
    expect(recordings.recordingInto, isNull);
    final next = await recordings.startRecording(other);
    await stopping;
    expect(recordings.recordingInto, other);
    expect(parts.recorder.captures.first.stopped, isTrue);
    expect(parts.background.running, isTrue);
    await next.stop();
    expect(recordings.recordingInto, isNull);
    expect(parts.background.running, isFalse);

    // One that can't start leaves the microphone to the next.
    parts.recorder.startError = Exception('No microphone');
    await expectLater(recordings.startRecording(other), throwsException);
    expect(recordings.recordingInto, isNull);
    parts.recorder.startError = null;
    await (await recordings.startRecording(notebook)).stop();
    expect(await saved(), hasLength(2));
  });

  test('plays one recording at a time, and none while it records', () async {
    final active = await recordings.startRecording(notebook);
    await active.stop();
    final first =
        await recordings.open(active.recording.id) as FakeAudioPlayback;
    final second =
        await recordings.open(active.recording.id) as FakeAudioPlayback;

    await recordings.play(first);
    expect((first.isPlaying, second.isPlaying), (true, false));
    await recordings.play(second);
    expect((first.isPlaying, second.isPlaying), (false, true));
    await recordings.play(second);
    expect(second.isPlaying, isTrue);

    // Closed ones are left alone.
    await recordings.close(second);
    expect(second.closed, isTrue);
    await recordings.play(first);
    expect(first.isPlaying, isTrue);

    await (await recordings.startRecording(notebook)).stop();
    expect(first.isPlaying, isFalse);
  });

  test('deletes a recording and its audio', () async {
    final deleted = await recordings.startRecording(notebook);
    await deleted.stop();
    final kept = await recordings.startRecording(notebook);
    await kept.stop();

    await recordings.deleteRecording(deleted.recording.id);

    expect((await saved()).single.id, kept.recording.id);
    expect(parts.store.files, {'/recordings/${kept.recording.id}.m4a'});
  });

  test('finishing or deleting a recording changes its notebook', () async {
    Future<DateTime> changed() async => (await (db.select(
      db.notebooks,
    )..where((row) => row.id.equals(notebook))).getSingle()).updatedAt;
    final active = await recordings.startRecording(notebook);
    final started = await changed();

    now = now.add(const Duration(minutes: 5));
    await active.stop();
    final stopped = await changed();
    now = now.add(const Duration(minutes: 5));
    await recordings.deleteRecording(active.recording.id);

    expect(stopped, isNot(started));
    expect(stopped, now.subtract(const Duration(minutes: 5)));
    expect(await changed(), now);
  });

  test('doesn\'t delete a recording still recording', () async {
    final active = await recordings.startRecording(notebook);

    await expectLater(
      recordings.deleteRecording(active.recording.id),
      throwsStateError,
    );
    expect(await saved(), hasLength(1));
  });
}
