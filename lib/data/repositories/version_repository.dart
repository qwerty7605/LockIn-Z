import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../domain/models/notebook.dart';
import '../../domain/models/notebook_version.dart';
import '../database/app_database.dart';
import '../database/notebook_data.dart';
import '../services/image_store.dart';
import '../services/pdf_store.dart';
import '../services/recording_store.dart';

/// Saves copies of notebooks as they're edited, and brings them back: the
/// notebooks' version history. Copies stay on this device; backups and
/// notebook files leave them out.
///
/// Fewer are kept as they get older: every one from the last day, the
/// newest of each day for a month, then the newest of each week, and never
/// more than [maxPerNotebook].
class VersionRepository {
  VersionRepository(
    this._db,
    this._pdfStore,
    this._imageStore,
    this._recordingStore, {
    this._uuid = const Uuid(),
    DateTime Function()? clock,
    this._inBackground = true,
  }) : _clock = clock ?? (() => DateTime.now().toUtc());

  /// The most versions kept of one notebook.
  static const maxPerNotebook = 60;

  /// The least time between two versions saved by themselves.
  static const gap = Duration(minutes: 10);

  final AppDatabase _db;
  final PdfStore _pdfStore;
  final ImageStore _imageStore;
  final RecordingStore _recordingStore;
  final Uuid _uuid;
  final DateTime Function() _clock;

  /// Whether [saveIfChanged] makes its copy on a thread of its own, so the
  /// screen and the pen keep moving: a long notebook takes seconds to copy.
  /// Widget tests turn it off, as their pretend clock doesn't run other
  /// threads.
  final bool _inBackground;

  /// The last save or restore, so the next waits for it: two at once could
  /// both save the same change.
  Future<void> _busy = Future.value();

  Future<T> _oneAtATime<T>(Future<T> Function() work) {
    final done = _busy.then((_) => work());
    _busy = done.then((_) {}, onError: (_) {});
    return done;
  }

  /// Notebook [notebookId]'s versions, newest first. Emits again after
  /// each change.
  Stream<List<NotebookVersion>> watchVersions(String notebookId) {
    final query = _db.selectOnly(_db.notebookVersions)
      ..addColumns(_listed)
      ..where(_db.notebookVersions.notebookId.equals(notebookId))
      ..orderBy([OrderingTerm.desc(_db.notebookVersions.createdAt)]);
    return query.watch().map((rows) => rows.map(_toModel).toList());
  }

  /// Saves a copy of notebook [notebookId] if it changed since the last
  /// one, and if that's at least [gap] old, unless [always]. Returns
  /// whether it saved one.
  Future<bool> saveIfChanged(String notebookId, {bool always = false}) =>
      _oneAtATime(() => _saveIfChanged(notebookId, always: always));

  Future<bool> _saveIfChanged(String notebookId, {required bool always}) async {
    final notebook = await (_db.select(
      _db.notebooks,
    )..where((row) => row.id.equals(notebookId))).getSingleOrNull();
    if (notebook == null) return false;
    final latest = await _latest(notebookId);
    if (latest != null) {
      final unchanged = !notebook.updatedAt.isAfter(
        latest.read(_db.notebookVersions.notebookUpdatedAt)!,
      );
      final recent =
          _clock()
              .difference(latest.read(_db.notebookVersions.createdAt)!)
              .compareTo(gap) <
          0;
      if (unchanged || (recent && !always)) return false;
    }
    final withAudio = await _recordingStore.fileIds();
    final copy = _inBackground
        ? await _copyInBackground(_db, notebookId, withAudio)
        : await _copy(_db, notebookId, withAudio: withAudio);
    if (copy == null) return false;
    await _db.transaction(() async {
      await _keep(copy);
      await _thinOut(notebookId);
    });
    return true;
  }

  /// Makes a new notebook from version [versionId], called [title] or, if
  /// that's taken, the first free "[title] (2)", and returns it.
  Future<Notebook> restoreAsCopy(
    String versionId, {
    required String title,
  }) async {
    final copy = await _db.transaction(() async {
      final row = await _version(versionId);
      final titles = {
        for (final notebook in await _db.select(_db.notebooks).get())
          notebook.title,
      };
      final now = _clock();
      final copy = _withTimes(
        _decode(row).copy(
          newId: _uuid.v7,
          title: titles.contains(title)
              ? NotebookData.copyTitle(title, titles)
              : title,
        ),
        createdAt: now,
        updatedAt: now,
      );
      // Its recordings have new IDs; their audio is copied below.
      final audio = await _recordingStore.fileIds();
      await copy.insert(
        _db,
        withAudio: {
          for (final recording in copy.recordings)
            if (audio.contains(copy.sourceIds[recording.id])) recording.id,
        },
      );
      return copy;
    });
    // The copy's files have new IDs. Its records are saved already, so a
    // cleanup can't take the files for leftovers.
    await _copyFiles(copy);
    return _notebook(copy.notebook);
  }

  Future<void> _copyFiles(NotebookData copy) async {
    final source = copy.sourceIds;
    final pdfs = await _pdfStore.fileIds();
    for (final pdf in copy.pdfFiles) {
      final from = source[pdf.id];
      if (from == null || !pdfs.contains(from)) continue;
      await _pdfStore.copyIn(pdf.id, await _pdfStore.pathOf(from));
    }
    final images = await _imageStore.fileIds();
    for (final image in copy.imageFiles) {
      final from = source[image.id];
      if (from == null || !images.contains(from)) continue;
      await _imageStore.write(
        image.id,
        image.format,
        await _imageStore.read(from, image.format),
      );
    }
    final audio = await _recordingStore.fileIds();
    for (final recording in copy.recordings) {
      final from = source[recording.id];
      if (from == null || !audio.contains(from)) continue;
      await _recordingStore.copy(from, recording.id);
    }
  }

  /// Puts the notebook back as version [versionId] has it. What it is now is
  /// saved as a version first, so this can be undone too.
  Future<void> restore(String versionId) =>
      _oneAtATime(() => _db.transaction(() => _restore(versionId)));

  Future<void> _restore(String versionId) async {
    final row = await _version(versionId);
    final current =
        await (_db.select(_db.notebooks)
              ..where((notebook) => notebook.id.equals(row.notebookId)))
            .getSingleOrNull();
    if (current != null) {
      final copy = await _copy(
        _db,
        current.id,
        withAudio: await _recordingStore.fileIds(),
      );
      await _keep(copy!);
      // Its pages, ink and the rest go with it.
      await (_db.delete(
        _db.notebooks,
      )..where((notebook) => notebook.id.equals(row.notebookId))).go();
    }
    final data = _decode(row);
    await _withTimes(
      data,
      createdAt: current?.createdAt ?? data.notebook.createdAt,
      updatedAt: _clock(),
    ).insert(_db, withAudio: await _recordingStore.fileIds());
    await _thinOut(row.notebookId);
  }

  /// Deletes version [versionId].
  Future<void> delete(String versionId) => (_db.delete(
    _db.notebookVersions,
  )..where((row) => row.id.equals(versionId))).go();

  late final _listed = [
    _db.notebookVersions.id,
    _db.notebookVersions.notebookId,
    _db.notebookVersions.title,
    _db.notebookVersions.pageCount,
    _db.notebookVersions.createdAt,
    _db.notebookVersions.notebookUpdatedAt,
  ];

  Future<TypedResult?> _latest(String notebookId) =>
      (_db.selectOnly(_db.notebookVersions)
            ..addColumns(_listed)
            ..where(_db.notebookVersions.notebookId.equals(notebookId))
            ..orderBy([OrderingTerm.desc(_db.notebookVersions.createdAt)])
            ..limit(1))
          .getSingleOrNull();

  Future<NotebookVersionRow> _version(String id) async {
    final row = await (_db.select(
      _db.notebookVersions,
    )..where((version) => version.id.equals(id))).getSingleOrNull();
    if (row == null) throw StateError('Version $id is gone');
    return row;
  }

  /// [_copy] on a thread of its own, with its own connection to the
  /// database.
  static Future<_Copy?> _copyInBackground(
    AppDatabase db,
    String notebookId,
    Set<String> withAudio,
  ) => db.computeWithDatabase(
    computation: (db) => _copy(db, notebookId, withAudio: withAudio),
    connect: AppDatabase.new,
  );

  /// Copies notebook [notebookId] as it is, or gives null if it's gone.
  static Future<_Copy?> _copy(
    AppDatabase db,
    String notebookId, {
    required Set<String> withAudio,
  }) async {
    // Read as it was at one moment, then packed up after, so edits made in
    // the meantime needn't wait.
    final read = await db.transaction(() async {
      final notebook = await (db.select(
        db.notebooks,
      )..where((row) => row.id.equals(notebookId))).getSingleOrNull();
      if (notebook == null) return null;
      return (
        notebook,
        await NotebookData.read(db, notebook, withAudio: withAudio),
      );
    });
    if (read == null) return null;
    final (notebook, data) = read;
    return (
      notebookId: notebook.id,
      title: notebook.title,
      updatedAt: notebook.updatedAt,
      pageCount: data.pages.length,
      data: Uint8List.fromList(gzip.encode(data.toJson())),
      files: jsonEncode([
        for (final pdf in data.pdfFiles) pdf.id,
        for (final image in data.imageFiles) image.id,
        for (final recording in data.recordings) recording.id,
      ]),
    );
  }

  /// Keeps [copy] as a version.
  Future<void> _keep(_Copy copy) => _db
      .into(_db.notebookVersions)
      .insert(
        NotebookVersionRow(
          id: _uuid.v7(),
          notebookId: copy.notebookId,
          title: copy.title,
          pageCount: copy.pageCount,
          notebookUpdatedAt: copy.updatedAt,
          data: copy.data,
          files: copy.files,
          createdAt: _clock(),
        ),
      );

  /// Keeps every version from the last day, the newest of each day for a
  /// month, the newest of each week after that, and no more than
  /// [maxPerNotebook].
  Future<void> _thinOut(String notebookId) async {
    final query = _db.selectOnly(_db.notebookVersions)
      ..addColumns([_db.notebookVersions.id, _db.notebookVersions.createdAt])
      ..where(_db.notebookVersions.notebookId.equals(notebookId))
      ..orderBy([OrderingTerm.desc(_db.notebookVersions.createdAt)]);
    final now = _clock();
    final buckets = <String>{};
    final drop = <String>[];
    var kept = 0;
    for (final row in await query.get()) {
      final id = row.read(_db.notebookVersions.id)!;
      final age = now.difference(row.read(_db.notebookVersions.createdAt)!);
      final String? bucket = switch (age.inDays) {
        < 1 => null,
        < 30 => 'day ${age.inDays}',
        _ => 'week ${age.inDays ~/ 7}',
      };
      final keep =
          kept < maxPerNotebook && (bucket == null || buckets.add(bucket));
      if (keep) {
        kept++;
      } else {
        drop.add(id);
      }
    }
    if (drop.isEmpty) return;
    await (_db.delete(
      _db.notebookVersions,
    )..where((row) => row.id.isIn(drop))).go();
  }

  static NotebookData _decode(NotebookVersionRow row) {
    return NotebookData.fromJson(
      Uint8List.fromList(gzip.decode(row.data)),
      row.notebookId,
    );
  }

  static NotebookData _withTimes(
    NotebookData data, {
    required DateTime createdAt,
    required DateTime updatedAt,
  }) => NotebookData(
    notebook: data.notebook.copyWith(
      createdAt: createdAt,
      updatedAt: updatedAt,
    ),
    pdfFiles: data.pdfFiles,
    pages: data.pages,
    strokes: data.strokes,
    imageFiles: data.imageFiles,
    pageImages: data.pageImages,
    pageTexts: data.pageTexts,
    recordings: data.recordings,
    summary: data.summary,
    flashcards: data.flashcards,
    quiz: data.quiz,
    sourceIds: data.sourceIds,
  );

  static Notebook _notebook(NotebookRow row) => Notebook(
    id: row.id,
    title: row.title,
    createdAt: row.createdAt,
    updatedAt: row.updatedAt,
  );

  NotebookVersion _toModel(TypedResult row) => NotebookVersion(
    id: row.read(_db.notebookVersions.id)!,
    notebookId: row.read(_db.notebookVersions.notebookId)!,
    title: row.read(_db.notebookVersions.title)!,
    pageCount: row.read(_db.notebookVersions.pageCount)!,
    savedAt: row.read(_db.notebookVersions.createdAt)!,
    editedAt: row.read(_db.notebookVersions.notebookUpdatedAt)!,
  );
}

/// A notebook packed up to keep as a version.
typedef _Copy = ({
  String notebookId,
  String title,
  DateTime updatedAt,
  int pageCount,
  Uint8List data,
  String files,
});
