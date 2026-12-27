import 'dart:io';

import 'package:drift/drift.dart' show Migrator;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/database/safe_upgrade.dart';
import 'package:lockin_z/data/repositories/notebook_repository.dart';
import 'package:path/path.dart' as p;

/// The app one version later.
class _LaterDatabase extends AppDatabase {
  _LaterDatabase(super.executor, {this.versions = 1, required this.step});

  final int versions;
  final UpgradeStep step;

  @override
  int get schemaVersion => super.schemaVersion + versions;

  @override
  Map<int, UpgradeStep> get upgradeSteps => {
    ...super.upgradeSteps,
    for (var i = 1; i <= versions; i++) super.schemaVersion + i: step,
  };
}

/// What the database is made of, as SQL, in an order that stays the same.
Future<List<String>> _madeOf(AppDatabase db) async => [
  for (final row
      in await db
          .customSelect(
            'SELECT sql FROM sqlite_master WHERE sql IS NOT NULL '
            "AND name NOT LIKE 'sqlite_%' ORDER BY type DESC, name",
          )
          .get())
    row.read<String>('sql').replaceAll(RegExp(r'\s+'), ' '),
];

/// The columns of each table, whatever their order: a column added later
/// comes last.
Future<Map<String, Set<String>>> _columns(AppDatabase db) async => {
  for (final table in db.allTables)
    table.actualTableName: {
      for (final row
          in await db
              .customSelect('PRAGMA table_info(${table.actualTableName})')
              .get())
        '${row.read<String>('name')} ${row.read<String>('type')} '
            '${row.read<int>('notnull')} ${row.read<int>('pk')}',
    },
};

File _tablesOf(int version) =>
    File('test/data/database/schema/version_$version.sql');

void main() {
  late File file;

  setUp(() async {
    final temp = await Directory.systemTemp.createTemp('upgrade');
    addTearDown(() => temp.delete(recursive: true));
    file = File(p.join(temp.path, 'lockin_z.sqlite'));
  });

  File copy() => File('${file.path}.before-update');

  Future<int> versionOf(AppDatabase db) async =>
      (await db.customSelect('PRAGMA user_version').getSingle()).read<int>(
        'user_version',
      );

  Future<void> withBiology() async {
    final db = AppDatabase(NativeDatabase(file));
    await NotebookRepository(db).createNotebook('Biology');
    await db.close();
  }

  Future<List<String>> titles() async {
    final db = AppDatabase(NativeDatabase(file));
    final notebooks = await db.select(db.notebooks).get();
    await db.close();
    return [for (final notebook in notebooks) notebook.title];
  }

  test('the tables only change together with their version', () async {
    final db = AppDatabase(NativeDatabase(file));
    addTearDown(db.close);
    final now = '${(await _madeOf(db)).join(';\n')};\n';
    final saved = _tablesOf(db.schemaVersion);
    if (!saved.existsSync()) {
      fail('${saved.path} is missing. Write this into it:\n$now');
    }
    expect(
      now,
      saved.readAsStringSync(),
      reason:
          'The tables changed. People have notes in the old ones: raise '
          'schemaVersion, add a step to upgradeSteps, and save the new '
          'tables in ${_tablesOf(db.schemaVersion + 1).path}.',
    );
  });

  test('notes of every version so far open with this one', () async {
    final latest = AppDatabase(NativeDatabase.memory());
    addTearDown(latest.close);
    final wanted = await _columns(latest);
    for (var version = 1; version <= latest.schemaVersion; version++) {
      if (file.existsSync()) file.deleteSync();
      final old = NativeDatabase(
        file,
        setup: (raw) {
          if (raw.userVersion != 0) return;
          for (final statement
              in _tablesOf(version)
                  .readAsStringSync()
                  .split(';\n')
                  .where((statement) => statement.trim().isNotEmpty)) {
            raw.execute(statement);
          }
          raw.execute(
            'INSERT INTO notebooks (id, title, created_at, updated_at) '
            "VALUES ('n', 'Biology', '2026-12-27T00:00:00.000Z', "
            "'2026-12-27T00:00:00.000Z')",
          );
          raw.userVersion = version;
        },
      );
      final db = AppDatabase(old);
      expect((await db.select(db.notebooks).getSingle()).title, 'Biology');
      expect(await _columns(db), wanted, reason: 'From version $version');
      await db.close();
    }
  });

  test('an update keeps the notes, and a copy from before', () async {
    await withBiology();
    var steps = 0;
    Future<void> step(AppDatabase db, Migrator migrator) async {
      steps++;
      await db.customStatement('ALTER TABLE notebooks ADD COLUMN new_$steps');
      await db.customStatement("UPDATE notebooks SET title = 'Biology $steps'");
    }

    for (var opening = 0; opening < 2; opening++) {
      final db = _LaterDatabase(NativeDatabase(file), versions: 2, step: step);
      expect((await db.select(db.notebooks).getSingle()).title, 'Biology 2');
      expect(await versionOf(db), db.schemaVersion);
      await db.close();
    }
    expect(steps, 2, reason: 'Each step once');

    // The copy is whole, and from before.
    await file.delete();
    await copy().rename(file.path);
    expect(await titles(), ['Biology']);
  });

  test(
    'an update that fails changes nothing, and can be tried again',
    () async {
      await withBiology();
      final broken = _LaterDatabase(
        NativeDatabase(file),
        step: (db, migrator) async {
          await db.customStatement('DELETE FROM notebooks');
          await db.customStatement('ALTER TABLE notebooks ADD COLUMN extra');
          throw StateError('Cut off');
        },
      );
      await expectLater(
        broken.select(broken.notebooks).get(),
        throwsStateError,
      );
      await broken.close();
      expect(await titles(), ['Biology']);

      final fixed = _LaterDatabase(
        NativeDatabase(file),
        step: (db, migrator) =>
            db.customStatement('ALTER TABLE notebooks ADD COLUMN extra'),
      );
      expect(await fixed.select(fixed.notebooks).get(), hasLength(1));
      await fixed.close();
    },
  );

  test(
    "an update that would leave pages without a notebook isn't made",
    () async {
      await withBiology();
      final db = _LaterDatabase(
        NativeDatabase(file),
        step: (db, migrator) => db.customStatement('DELETE FROM notebooks'),
      );
      await expectLater(db.select(db.notebooks).get(), throwsStateError);
      await db.close();
      expect(await titles(), ['Biology']);
    },
  );

  test("an older app leaves a newer one's notes alone", () async {
    await withBiology();
    Future<void> step(AppDatabase db, Migrator migrator) async {}
    final newer = _LaterDatabase(NativeDatabase(file), step: step);
    await newer.select(newer.notebooks).get();
    await newer.close();

    final older = AppDatabase(NativeDatabase(file));
    await expectLater(
      older.select(older.notebooks).get(),
      throwsA(isA<NewerNotesException>()),
    );
    await older.close();

    final again = _LaterDatabase(NativeDatabase(file), step: step);
    expect(await again.select(again.notebooks).get(), hasLength(1));
    expect(await versionOf(again), again.schemaVersion);
    await again.close();
  });

  test('the copy from before goes after two weeks', () async {
    await withBiology();
    await copy().writeAsString('old notes');
    final db = AppDatabase(NativeDatabase(file));
    addTearDown(db.close);
    await db.select(db.notebooks).get();
    expect(copy().existsSync(), isTrue);

    final now = DateTime.now();
    await SafeUpgrade(db).forgetOldCopy(now: now.add(const Duration(days: 13)));
    expect(copy().existsSync(), isTrue);
    await SafeUpgrade(db).forgetOldCopy(now: now.add(const Duration(days: 15)));
    expect(copy().existsSync(), isFalse);
  });
}
