import 'dart:io';

import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart' show immutable, mapEquals;
import 'package:path/path.dart' as p;

import 'app_database.dart';
import 'notebook_data.dart';

/// A notebook that goes in a backup, as [BackupReader] read it.
class BackupNotebook {
  const BackupNotebook({
    required this.id,
    required this.title,
    required this.updatedAt,
    this.isDeleted = false,
    this.print = '',
    this.path,
  });

  final String id;
  final String title;
  final DateTime updatedAt;

  /// Whether it's in Recently deleted.
  final bool isDeleted;

  /// The same as long as nothing in the notebook changes.
  final String print;

  /// The file its JSON was written to; null if it's the same as in the
  /// backup before.
  final String? path;
}

/// What tells a backup from one made after any change.
@immutable
class BackupPrint {
  const BackupPrint({required this.notebooks, required this.rest});

  /// Reads what [toJson] wrote. Null if [json] isn't that.
  static BackupPrint? fromJson(Object? json) => switch (json) {
    {
      'notebooks': final Map<String, Object?> notebooks,
      'rest': final String rest,
    } =>
      BackupPrint(
        notebooks: {
          for (final MapEntry(:key, :value) in notebooks.entries)
            if (value is String) key: value,
        },
        rest: rest,
      ),
    _ => null,
  };

  /// What tells each notebook in it from the same one after any change, by
  /// ID.
  final Map<String, String> notebooks;

  /// The same for all else: settings, stickers, fonts, which notebooks are
  /// in Recently deleted, and where the copies of files are.
  final String rest;

  /// A short text that's different for other [pieces]. It's for telling
  /// whether something changed, not whether someone meddled with it.
  static String of(Iterable<Uint8List> pieces) {
    // FNV-1a, in 64 bits.
    var hash = 0xcbf29ce484222325;
    var length = 0;
    for (final piece in pieces) {
      for (final byte in piece) {
        hash = (hash ^ byte) * 0x100000001b3;
      }
      // So bytes moving from one piece to the next make a difference.
      hash = (hash ^ 0x100) * 0x100000001b3;
      length += piece.length;
    }
    return '${hash.toUnsigned(64).toRadixString(16)}-$length';
  }

  Map<String, Object?> toJson() => {'notebooks': notebooks, 'rest': rest};

  @override
  bool operator ==(Object other) =>
      other is BackupPrint &&
      other.rest == rest &&
      mapEquals(other.notebooks, notebooks);

  @override
  int get hashCode => Object.hash(rest, notebooks.length);
}

/// Reads every notebook for a backup, but writes out only those that
/// changed since the one before.
///
/// It's apart from NotebookFileRepository so it can run on a thread of its
/// own: a long notebook takes seconds to read. Pages are read one at a time,
/// so what's drawn meanwhile is saved in between, and only one is in memory.
class BackupReader {
  const BackupReader(this._db);

  /// How many times a notebook is read while it keeps changing, before it's
  /// read in one go, which keeps everything else waiting.
  static const _mostTries = 3;

  final AppDatabase _db;

  /// Every notebook, oldest first, those in Recently deleted too. Those whose
  /// [BackupNotebook.print] isn't the one [earlier] has for them are written
  /// to files in [folder], as notebook files hold them. [withAudio] has the
  /// recordings whose audio is on this device.
  Future<List<BackupNotebook>> read({
    required Map<String, String> earlier,
    required String folder,
    required Set<String> withAudio,
  }) async {
    final rows =
        await (_db.select(_db.notebooks)..orderBy([
              (row) => OrderingTerm(expression: row.createdAt),
              (row) => OrderingTerm(expression: row.id),
            ]))
            .get();
    final deleted = {
      for (final row in await _db.select(_db.binnedNotebooks).get())
        row.notebookId,
    };
    final notebooks = <BackupNotebook>[];
    for (final NotebookRow(:id) in rows) {
      final (NotebookData, String)? read = await _readWithoutContent(
        id,
        withAudio,
      );
      // Deleted meanwhile.
      if (read == null) continue;
      var (data, print) = read;
      String? path;
      if (earlier[id] != print) {
        path = p.join(folder, '$id.json');
        final written = await _write(id, path, withAudio);
        if (written == null) continue;
        (data, print) = written;
      }
      notebooks.add(
        BackupNotebook(
          id: id,
          title: data.notebook.title,
          updatedAt: data.notebook.updatedAt,
          isDeleted: deleted.contains(id),
          print: print,
          path: path,
        ),
      );
    }
    return notebooks;
  }

  /// Notebook [id] without what's on its pages, and its print. Null if it's
  /// gone.
  Future<(NotebookData, String)?> _readWithoutContent(
    String id,
    Set<String> withAudio,
  ) async {
    final row = await (_db.select(
      _db.notebooks,
    )..where((row) => row.id.equals(id))).getSingleOrNull();
    if (row == null) return null;
    final data = await NotebookData.read(
      _db,
      row,
      withAudio: withAudio,
      withContent: false,
    );
    return (data, _printOf(data));
  }

  /// Writes notebook [id] to a file at [path], and returns it without what's
  /// on its pages, and its print. Null if it's gone.
  ///
  /// It's all as it was at one moment: ink added in between could go without
  /// the picture it came with, and such a notebook couldn't be brought back.
  /// So if it changed meanwhile, it's written again.
  Future<(NotebookData, String)?> _write(
    String id,
    String path,
    Set<String> withAudio,
  ) async {
    Future<(NotebookData, String)?> once() async {
      final read = await _readWithoutContent(id, withAudio);
      if (read == null) return null;
      final (data, _) = read;
      final sink = File(path).openWrite();
      try {
        await sink.addStream(
          data.toJsonInPieces((pageId) => PageData.read(_db, pageId)),
        );
      } finally {
        await sink.close();
      }
      return read;
    }

    for (var tries = 1; tries < _mostTries; tries++) {
      final written = await once();
      if (written == null) return null;
      final now = await _readWithoutContent(id, withAudio);
      if (now?.$2 == written.$2) return written;
    }
    return _db.transaction(once);
  }

  /// What tells [data] from the same notebook after any change. What's on
  /// its pages isn't read for it: each says when that last changed.
  static String _printOf(NotebookData data) => BackupPrint.of([
    data.toJsonWithoutPages(),
    for (final page in data.pages) page.toJson(),
  ]);
}
