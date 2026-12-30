import 'package:path/path.dart' as p;

import '../../domain/models/notebook.dart';
import '../../domain/models/page_image.dart';
import '../database/app_database.dart';
import '../database/notebook_data.dart';
import '../services/image_store.dart';
import '../services/pdf_store.dart';
import '../services/picture_files.dart';
import '../services/recording_store.dart';

/// A notebook that's here when the same one comes from a file or a backup.
class NotebookHere {
  const NotebookHere(this.notebook, {required this.isDeleted});

  final Notebook notebook;

  /// Whether it's in Recently deleted.
  final bool isDeleted;

  /// Those of [ids] that are in [db], by ID.
  static Future<Map<String, NotebookHere>> among(
    AppDatabase db,
    Set<String> ids,
  ) async {
    if (ids.isEmpty) return const {};
    final rows = await (db.select(
      db.notebooks,
    )..where((row) => row.id.isIn(ids))).get();
    final deleted = {
      for (final row in await (db.select(
        db.binnedNotebooks,
      )..where((row) => row.notebookId.isIn(ids))).get())
        row.notebookId,
    };
    return {
      for (final row in rows)
        row.id: NotebookHere(
          Notebook(
            id: row.id,
            title: row.title,
            createdAt: row.createdAt,
            updatedAt: row.updatedAt,
          ),
          isDeleted: deleted.contains(row.id),
        ),
    };
  }

  /// Whether it stays beside the one that comes, last changed at
  /// [updatedAt], rather than making room for it: if the user said
  /// [keepBoth]. They aren't asked about one they deleted. That only stays,
  /// in Recently deleted, if it's newer, as something would be lost.
  bool staysBeside(DateTime updatedAt, {required bool keepBoth}) =>
      isDeleted ? notebook.updatedAt.isAfter(updatedAt) : keepBoth;

  /// What the one that comes is called when this one stays, for which
  /// [title] is taken. Nobody sees one in Recently deleted beside it.
  String titleBeside(String title, Set<String> titles) =>
      isDeleted ? title : NotebookData.copyTitle(title, titles);
}

/// Brings notebooks from a backup into the app one at a time, each with its
/// PDFs, images and recordings, wherever the backup has them.
class NotebookRestorer {
  const NotebookRestorer(
    this._db, {
    required this._pdfStore,
    required this._recordingStore,
    required this._imageStore,
    required this._newId,
    this._isPicture = PictureFiles.isKept,
  });

  final AppDatabase _db;
  final PdfStore _pdfStore;
  final RecordingStore _recordingStore;
  final ImageStore _imageStore;

  /// Makes IDs for copies of notebooks that are here already.
  final String Function() _newId;

  /// Whether a file is a picture as the app keeps them.
  final bool Function(String path, ImageFormat format) _isPicture;

  /// Saves the notebook in [data] and returns it, with how many of its files
  /// the backup didn't have. If it's here already, it's replaced, or kept
  /// along with the backup's if [keepBoth]: that one gets new IDs and a
  /// number after its title. In Recently deleted, see
  /// [NotebookHere.staysBeside]. [titles] has the titles taken, and gets this
  /// one.
  ///
  /// Files that aren't here yet are put in [staging] by [fetch], which is
  /// told the ID a file has in the backup, and says whether it's there. That
  /// comes first, as big files take a while, and nothing else can be saved
  /// while the notebook is. [alsoSave] is saved together with it.
  Future<({Notebook notebook, int missing})> restore(
    NotebookData data, {
    required bool keepBoth,
    required Set<String> titles,
    required String staging,
    required Future<bool> Function(String id, String target) fetch,
    Future<void> Function(NotebookRow notebook)? alsoSave,
  }) async {
    final id = data.notebook.id;
    final here = (await NotebookHere.among(_db, {id}))[id];
    final stays =
        here?.staysBeside(data.notebook.updatedAt, keepBoth: keepBoth) ?? false;
    if (stays) {
      data = data.copy(
        newId: _newId,
        title: here!.titleBeside(data.notebook.title, titles),
      );
    }

    // Files never change, so those here already stay. The backup knows them
    // by the IDs they had there.
    final source = data.sourceIds;
    var missing = 0;
    final keptPdfs = await _pdfStore.fileIds();
    final keptAudio = await _recordingStore.finishedIds();
    final pdfs = <String, String>{};
    for (final pdf in data.pdfFiles) {
      if (keptPdfs.contains(pdf.id)) continue;
      final staged = p.join(staging, '${pdf.id}.pdf');
      if (await fetch(source[pdf.id]!, staged)) {
        pdfs[pdf.id] = staged;
      } else {
        missing++;
      }
    }
    final audio = <String, String>{};
    for (final recording in data.recordings) {
      if (keptAudio.contains(recording.id)) continue;
      final staged = p.join(staging, '${recording.id}.m4a');
      if (await fetch(source[recording.id]!, staged)) {
        audio[recording.id] = staged;
      } else {
        missing++;
      }
    }
    Set<String>? keptImages;
    final images = <String, ({ImageFormat format, String path})>{};
    for (final image in data.imageFiles) {
      keptImages ??= await _imageStore.fileIds();
      if (keptImages.contains(image.id)) continue;
      final staged = p.join(
        staging,
        ImageStore.fileName(image.id, image.format),
      );
      if (await fetch(source[image.id]!, staged) &&
          _isPicture(staged, image.format)) {
        images[image.id] = (format: image.format, path: staged);
      } else {
        missing++;
      }
    }

    final notebook = data.notebook;
    await _db.transaction(() async {
      if (here != null && !stays) {
        await (_db.delete(
          _db.notebooks,
        )..where((row) => row.id.equals(id))).go();
      }
      await data.insert(_db, withAudio: {...keptAudio, ...audio.keys});
      await alsoSave?.call(notebook);
    });
    // Only now that the database has their records, so a cleanup in between
    // can't take them for leftovers.
    for (final MapEntry(key: id, value: staged) in pdfs.entries) {
      await _pdfStore.moveIn(id, staged);
    }
    for (final MapEntry(key: id, value: staged) in images.entries) {
      await _imageStore.moveIn(id, staged.format, staged.path);
    }
    for (final MapEntry(key: id, value: staged) in audio.entries) {
      await _recordingStore.moveIn(id, staged);
    }
    titles.add(notebook.title);
    return (
      notebook: Notebook(
        id: notebook.id,
        title: notebook.title,
        createdAt: notebook.createdAt,
        updatedAt: notebook.updatedAt,
      ),
      missing: missing,
    );
  }
}
