import 'dart:io';

import 'package:drift/drift.dart' show SqlDialect, Uint8List;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/notebook_repository.dart';
import 'package:lockin_z/data/repositories/planner_repository.dart';
import 'package:lockin_z/domain/models/plan_item.dart';
import 'package:path/path.dart' as p;

void main() {
  test(
    'a database from before text and paper colors keeps its notebooks',
    () async {
      final temp = await Directory.systemTemp.createTemp('database');
      addTearDown(() => temp.delete(recursive: true));
      final file = File(p.join(temp.path, 'lockin_z.sqlite'));
      final older = AppDatabase(NativeDatabase(file));
      await NotebookRepository(older).createNotebook('Biology');
      await older.customStatement('DROP TABLE page_texts');
      for (final column in [
        'paper_spacing',
        'paper_color',
        'paper_line_color',
      ]) {
        await older.customStatement('ALTER TABLE pages DROP COLUMN $column');
      }
      // As it was before the tables were settled.
      await older.customStatement('PRAGMA user_version = 1');
      await older.close();

      final db = AppDatabase(NativeDatabase(file));
      addTearDown(db.close);

      expect((await db.select(db.notebooks).getSingle()).title, 'Biology');
      expect(await db.select(db.pageTexts).get(), isEmpty);
      expect((await db.select(db.pages).getSingle()).paperColor, isNull);
    },
  );

  test('planner entries from before alarms stay, and can get one', () async {
    final temp = await Directory.systemTemp.createTemp('database');
    addTearDown(() => temp.delete(recursive: true));
    final file = File(p.join(temp.path, 'lockin_z.sqlite'));
    final older = AppDatabase(NativeDatabase(file));
    final now = DateTime.utc(2026, 12, 20);
    final exam = PlanItem(
      id: '',
      title: 'Midterm',
      kind: PlanKind.exam,
      startsAt: now,
      remindBefore: const Duration(hours: 1),
      createdAt: now,
      updatedAt: now,
    );
    await PlannerRepository(older).add(exam);
    // As it's in a backup from then too.
    final backup = [
      for (final entry in await PlannerRepository(older).toJson() as List)
        {...(entry as Map<String, Object?>)}..remove('alarm'),
    ];
    await older.customStatement('ALTER TABLE plan_items DROP COLUMN alarm');
    // As it was before the tables were settled.
    await older.customStatement('PRAGMA user_version = 1');
    await older.close();

    for (final alarm in [false, true]) {
      final db = AppDatabase(NativeDatabase(file));
      final planner = PlannerRepository(db);
      final item = (await planner.items()).single;
      expect(item.title, 'Midterm');
      expect(item.remindBefore, const Duration(hours: 1));
      expect(item.alarm, alarm);
      await planner.update(item.copyWith(alarm: true));
      await db.close();
    }

    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    await PlannerRepository(db).restore(backup);
    final restored = (await PlannerRepository(db).items()).single;
    expect((restored.title, restored.alarm), ('Midterm', false));
  });

  test('an older database gains the index of tape, and opens again', () async {
    final temp = await Directory.systemTemp.createTemp('database');
    addTearDown(() => temp.delete(recursive: true));
    final file = File(p.join(temp.path, 'lockin_z.sqlite'));
    final older = AppDatabase(NativeDatabase(file));
    await NotebookRepository(older).createNotebook('Biology');
    await older.customStatement('DROP INDEX strokes_tape');
    // As it was before the tables were settled.
    await older.customStatement('PRAGMA user_version = 1');
    await older.close();

    for (var opening = 0; opening < 2; opening++) {
      final db = AppDatabase(NativeDatabase(file));
      final index = await db
          .customSelect(
            "SELECT sql FROM sqlite_master WHERE name = 'strokes_tape'",
          )
          .getSingle();
      // As in a database made new, down to the letter.
      expect(
        index.read<String>('sql'),
        db.strokesTape.createStatementsByDialect[SqlDialect.sqlite],
      );
      await db.close();
    }
  });

  test(
    'versions from an older database stay, with their pages inside',
    () async {
      final temp = await Directory.systemTemp.createTemp('database');
      addTearDown(() => temp.delete(recursive: true));
      final file = File(p.join(temp.path, 'lockin_z.sqlite'));
      final older = AppDatabase(NativeDatabase(file));
      await older
          .into(older.notebookVersions)
          .insert(
            NotebookVersionsCompanion.insert(
              id: 'version',
              notebookId: 'notebook',
              title: 'Biology',
              pageCount: 1,
              notebookUpdatedAt: DateTime.utc(2026, 12, 20),
              data: Uint8List.fromList([1, 2, 3]),
              files: '[]',
              createdAt: DateTime.utc(2026, 12, 20),
            ),
          );
      await older.customStatement('DROP TABLE version_pages');
      await older.customStatement(
        'ALTER TABLE notebook_versions DROP COLUMN pages',
      );
      // As it was before the tables were settled.
      await older.customStatement('PRAGMA user_version = 1');
      await older.close();

      for (var opening = 0; opening < 2; opening++) {
        final db = AppDatabase(NativeDatabase(file));
        final version = await db.select(db.notebookVersions).getSingle();
        expect(version.data, [1, 2, 3]);
        expect(version.pages, isNull);
        expect(await db.select(db.versionPages).get(), isEmpty);
        expect(
          await db
              .customSelect(
                "SELECT name FROM sqlite_master "
                "WHERE name = 'version_pages_by_notebook'",
              )
              .get(),
          hasLength(1),
        );
        await db.close();
      }
    },
  );

  test('pages read before the places of words were kept are read again, '
      'once', () async {
    final temp = await Directory.systemTemp.createTemp('database');
    addTearDown(() => temp.delete(recursive: true));
    final file = File(p.join(temp.path, 'lockin_z.sqlite'));
    final older = AppDatabase(NativeDatabase(file));
    final notebook = await NotebookRepository(older).createNotebook('Biology');
    final page = await older.select(older.pages).getSingle();
    await older
        .into(older.pageWords)
        .insert(
          PageWordsRow(
            pageId: page.id,
            notebookId: notebook.id,
            words: 'Plant cells',
            pageUpdatedAt: DateTime.utc(2026, 12, 20),
            handwritingRead: true,
          ),
        );
    await older.customStatement(
      'ALTER TABLE page_words DROP COLUMN handwriting',
    );
    await older.customStatement(
      'ALTER TABLE pdf_scan_words DROP COLUMN places',
    );
    // As it was before the tables were settled.
    await older.customStatement('PRAGMA user_version = 1');
    await older.close();

    var db = AppDatabase(NativeDatabase(file));
    expect(await db.select(db.pageWords).get(), isEmpty);
    expect(await db.select(db.pdfScanWords).get(), isEmpty);
    final row = PageWordsRow(
      pageId: page.id,
      notebookId: notebook.id,
      words: 'Plant cells',
      pageUpdatedAt: DateTime.utc(2026, 12, 27),
      handwritingRead: true,
      handwriting: '[]',
    );
    await db.into(db.pageWords).insert(row);
    await db.close();

    db = AppDatabase(NativeDatabase(file));
    expect(await db.select(db.pageWords).get(), [row]);
    await db.close();
  });

  test(
    'a database from before study tools gains them, and opens again',
    () async {
      final temp = await Directory.systemTemp.createTemp('database');
      addTearDown(() => temp.delete(recursive: true));
      final file = File(p.join(temp.path, 'lockin_z.sqlite'));
      final older = AppDatabase(NativeDatabase(file));
      await NotebookRepository(older).createNotebook('Biology');
      await older.customStatement('DROP TABLE summaries');
      await older.customStatement('DROP TABLE flashcards');
      await older.customStatement('DROP TABLE quizzes');
      await older.customStatement('DROP TABLE pdf_scan_words');
      // As it was before the tables were settled.
      await older.customStatement('PRAGMA user_version = 1');
      await older.close();

      for (var opening = 0; opening < 2; opening++) {
        final db = AppDatabase(NativeDatabase(file));
        expect((await db.select(db.notebooks).getSingle()).title, 'Biology');
        expect(await db.select(db.summaries).get(), isEmpty);
        expect(await db.select(db.flashcards).get(), isEmpty);
        expect(await db.select(db.quizzes).get(), isEmpty);
        expect(await db.select(db.pdfScanWords).get(), isEmpty);
        await db.close();
      }
    },
  );
}
