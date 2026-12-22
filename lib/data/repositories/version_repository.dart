import 'dart:async';

import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../domain/models/notebook.dart';
import '../../domain/models/notebook_version.dart';
import '../database/app_database.dart';
import '../database/version_copies.dart';
import '../services/image_store.dart';
import '../services/pdf_store.dart';
import '../services/recording_store.dart';

/// Saves copies of notebooks as they're edited, and brings them back: the
/// notebooks' version history. Copies stay on this device; backups and
/// notebook files leave them out.
///
/// Fewer are kept as they get older: every one from the last day, the
/// newest of each day for a month, then the newest of each week, and never
/// more than [VersionCopies.maxPerNotebook].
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

  /// The least time between two versions saved by themselves.
  static const gap = Duration(minutes: 10);

  final AppDatabase _db;
  final PdfStore _pdfStore;
  final ImageStore _imageStore;
  final RecordingStore _recordingStore;
  final Uuid _uuid;
  final DateTime Function() _clock;

  /// Whether [VersionCopies] works on a thread of its own, so the screen
  /// and the pen keep moving: a long notebook's first version takes seconds.
  /// Widget tests turn it off, as their pretend clock doesn't run other
  /// threads.
  final bool _inBackground;

  /// The last change to the versions, so the next waits for it: two saves
  /// at once could both save the same change, and see [VersionCopies].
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
    return _save(
      _db,
      notebookId,
      await _newVersion(),
      inBackground: _inBackground,
    );
  }

  /// Makes a new notebook from version [versionId], called [title] or, if
  /// that's taken, the first free "[title] (2)", and returns it.
  Future<Notebook> restoreAsCopy(String versionId, {required String title}) =>
      _oneAtATime(() async {
        final copy = await _restoreAsCopy(
          _db,
          versionId,
          title: title,
          uuid: _uuid,
          now: _clock(),
          withAudio: await _recordingStore.fileIds(),
          inBackground: _inBackground,
        );
        // The copy's files have new IDs. Its records are saved already, so a
        // cleanup can't take the files for leftovers.
        await _copyFiles(copy);
        final row = copy.notebook;
        return Notebook(
          id: row.id,
          title: row.title,
          createdAt: row.createdAt,
          updatedAt: row.updatedAt,
        );
      });

  Future<void> _copyFiles(NewCopy copy) async {
    final pdfs = await _pdfStore.fileIds();
    for (final (:id, :from) in copy.pdfs) {
      if (!pdfs.contains(from)) continue;
      await _pdfStore.copyIn(id, await _pdfStore.pathOf(from));
    }
    final images = await _imageStore.fileIds();
    for (final (:id, :from, :format) in copy.images) {
      if (!images.contains(from)) continue;
      await _imageStore.write(id, format, await _imageStore.read(from, format));
    }
    final audio = await _recordingStore.fileIds();
    for (final (:id, :from) in copy.recordings) {
      if (audio.contains(from)) await _recordingStore.copy(from, id);
    }
  }

  /// Puts the notebook back as version [versionId] has it. What it is now is
  /// saved as a version first, so this can be undone too.
  Future<void> restore(String versionId) => _oneAtATime(
    () async => _restore(
      _db,
      versionId,
      await _newVersion(),
      inBackground: _inBackground,
    ),
  );

  /// Deletes version [versionId].
  Future<void> delete(String versionId) =>
      _oneAtATime(() => VersionCopies(_db).delete(versionId));

  /// Deletes every version of notebook [notebookId], or of all notebooks if
  /// it's null.
  Future<void> deleteAll([String? notebookId]) => _oneAtATime(
    () => _db.transaction(() async {
      final versions = _db.delete(_db.notebookVersions);
      final pages = _db.delete(_db.versionPages);
      if (notebookId != null) {
        versions.where((row) => row.notebookId.equals(notebookId));
        pages.where((row) => row.notebookId.equals(notebookId));
      }
      await versions.go();
      await pages.go();
    }),
  );

  // Static, so the other thread is sent only the arguments: this
  // repository can't go there.

  static Future<bool> _save(
    AppDatabase db,
    String notebookId,
    NewVersion version, {
    required bool inBackground,
  }) => _with(
    db,
    (copies) => copies.save(notebookId, version),
    inBackground: inBackground,
  );

  static Future<void> _restore(
    AppDatabase db,
    String versionId,
    NewVersion saveAs, {
    required bool inBackground,
  }) => _with(
    db,
    (copies) => copies.restore(versionId, saveAs: saveAs),
    inBackground: inBackground,
  );

  static Future<NewCopy> _restoreAsCopy(
    AppDatabase db,
    String versionId, {
    required String title,
    required Uuid uuid,
    required DateTime now,
    required Set<String> withAudio,
    required bool inBackground,
  }) => _with(
    db,
    (copies) => copies.restoreAsCopy(
      versionId,
      title: title,
      newId: uuid.v7,
      now: now,
      withAudio: withAudio,
    ),
    inBackground: inBackground,
  );

  /// Does [work], if [inBackground] on a thread of its own with its own
  /// connection to the database.
  static Future<T> _with<T>(
    AppDatabase db,
    Future<T> Function(VersionCopies copies) work, {
    required bool inBackground,
  }) => inBackground
      ? db.computeWithDatabase(
          computation: (db) => work(VersionCopies(db)),
          connect: AppDatabase.new,
        )
      : work(VersionCopies(db));

  Future<NewVersion> _newVersion() async => (
    id: _uuid.v7(),
    now: _clock(),
    withAudio: await _recordingStore.fileIds(),
  );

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

  NotebookVersion _toModel(TypedResult row) => NotebookVersion(
    id: row.read(_db.notebookVersions.id)!,
    notebookId: row.read(_db.notebookVersions.notebookId)!,
    title: row.read(_db.notebookVersions.title)!,
    pageCount: row.read(_db.notebookVersions.pageCount)!,
    savedAt: row.read(_db.notebookVersions.createdAt)!,
    editedAt: row.read(_db.notebookVersions.notebookUpdatedAt)!,
  );
}
