import 'package:path/path.dart' as p;

import '../../domain/models/storage_use.dart';
import '../database/app_database.dart';
import '../database/kept_files.dart';
import '../services/app_files.dart';
import '../services/phone_folder.dart';

/// Measures the room the app takes on the device, and makes some.
class StorageRepository {
  StorageRepository(this._db, {AppFiles? files, PhoneFolder? phoneFolder})
    : _files = files ?? AppFiles(),
      _phoneFolder = phoneFolder ?? PhoneFolder();

  final AppDatabase _db;
  final AppFiles _files;
  final PhoneFolder _phoneFolder;

  /// What the files in the stores' folders are.
  static const _folders = {
    'recordings': StorageKind.recordings,
    'pdfs': StorageKind.pdfs,
    'images': StorageKind.pictures,
  };

  /// What takes room now. First gives back what deleted things took.
  Future<StorageUse> measure() async {
    final unused = await _shrink();
    final sizes = <String, Map<StorageKind, int>>{};
    void add(String notebookId, StorageKind kind, int size) {
      final kinds = sizes[notebookId] ??= {};
      kinds[kind] = (kinds[kind] ?? 0) + size;
    }

    for (final (id, size) in await _writing()) {
      add(id, StorageKind.writing, size);
    }
    for (final (id, size) in await _versions()) {
      add(id, StorageKind.versions, size);
    }
    final owners = await _fileOwners();
    final keptForVersions = await _filesOfVersions();
    var total = -unused;
    for (final MapEntry(key: path, value: size)
        in (await _files.sizes()).entries) {
      total += size;
      final kind = _folders[p.basename(p.dirname(path))];
      if (kind == null) continue;
      final id = p.basenameWithoutExtension(path);
      if (owners[id] case final notebookId?) {
        add(notebookId, kind, size);
      } else if (keptForVersions[id] case final notebookId?) {
        add(notebookId, StorageKind.versions, size);
      }
    }

    final binned = {
      for (final row in await _db.select(_db.binnedNotebooks).get())
        row.notebookId,
    };
    final notebooks = [
      for (final row in await _db.select(_db.notebooks).get())
        NotebookStorage(
          id: row.id,
          title: row.title,
          sizes: sizes[row.id] ?? const {},
          isDeleted: binned.contains(row.id),
        ),
    ]..sort((a, b) => b.total.compareTo(a.total));
    final inNotebooks = notebooks.fold(0, (sum, it) => sum + it.total);
    return StorageUse(
      notebooks: notebooks,
      other: total > inNotebooks ? total - inNotebooks : 0,
      shared: await _files.sharedSize(),
      copies: await _phoneFolder.size(),
    );
  }

  /// Deletes the files made to share or save.
  Future<void> deleteShared() => _files.deleteShared();

  /// What was deleted leaves empty room in the database's file, which the
  /// app uses again for what comes next. Gives it back to the device if it's
  /// a good part of the file, and returns how much is left, in bytes.
  Future<int> _shrink() async {
    final pageSize = await _pragma('page_size');
    final all = await _pragma('page_count');
    final unused = await _pragma('freelist_count');
    if (unused * pageSize < _worthShrinking || unused * 10 < all) {
      return unused * pageSize;
    }
    try {
      // Writes the whole file anew.
      await _db.customStatement('VACUUM');
    } on Exception {
      // Most likely the device is too full for a second file meanwhile.
    }
    return await _pragma('freelist_count') * pageSize;
  }

  static const _worthShrinking = 1000 * 1000;

  Future<int> _pragma(String name) async {
    final row = await _db.customSelect('PRAGMA $name').getSingle();
    return row.data.values.single as int;
  }

  /// The room each notebook's pages, ink, text and undo steps take. The
  /// database doesn't say, so it's worked out: a stroke takes about 300
  /// bytes besides its points, and there are gaps between them.
  Future<List<(String, int)>> _writing() => _sizesById('''
SELECT id, SUM(size) AS size FROM (
  SELECT pages.notebook_id AS id,
    SUM(LENGTH(strokes.points) + 300) * 115 / 100 AS size
    FROM pages JOIN strokes ON strokes.page_id = pages.id
    GROUP BY pages.notebook_id
  UNION ALL
  SELECT pages.notebook_id, SUM(LENGTH(page_texts.content) + 400)
    FROM pages JOIN page_texts ON page_texts.page_id = pages.id
    GROUP BY pages.notebook_id
  UNION ALL
  SELECT notebook_id, SUM(COALESCE(LENGTH(paper_template), 0) + 400)
    FROM pages GROUP BY notebook_id
  UNION ALL
  SELECT notebook_id, LENGTH(data) FROM undo_histories
) GROUP BY id''');

  Future<List<(String, int)>> _versions() => _sizesById('''
SELECT id, SUM(size) AS size FROM (
  SELECT notebook_id AS id, LENGTH(data) AS size FROM notebook_versions
  UNION ALL
  SELECT notebook_id, LENGTH(data) FROM version_pages
) GROUP BY id''');

  Future<List<(String, int)>> _sizesById(String sql) async => [
    for (final row in await _db.customSelect(sql).get())
      (row.read<String>('id'), row.read<int>('size')),
  ];

  /// Which notebook each PDF, picture and recording is in, by its ID.
  Future<Map<String, String>> _fileOwners() async => {
    for (final row in await _db.customSelect('''
SELECT id, notebook_id FROM pdf_files
UNION ALL SELECT id, notebook_id FROM image_files
UNION ALL SELECT id, notebook_id FROM recordings''').get())
      row.read<String>('id'): row.read<String>('notebook_id'),
  };

  /// The notebooks whose versions show a file, by the file's ID.
  Future<Map<String, String>> _filesOfVersions() async {
    final table = _db.notebookVersions;
    final query = _db.selectOnly(table)
      ..addColumns([table.notebookId, table.files]);
    return {
      for (final row in await query.get())
        for (final id in fileIdsIn(row.read(table.files)!))
          id: row.read(table.notebookId)!,
    };
  }
}
