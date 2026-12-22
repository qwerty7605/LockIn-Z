import 'dart:io';

import 'package:drift/drift.dart' show SqlDialect, Uint8List;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/notebook_repository.dart';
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
      await older.close();

      final db = AppDatabase(NativeDatabase(file));
      addTearDown(db.close);

      expect((await db.select(db.notebooks).getSingle()).title, 'Biology');
      expect(await db.select(db.pageTexts).get(), isEmpty);
      expect((await db.select(db.pages).getSingle()).paperColor, isNull);
    },
  );

  test('an older database gains the index of tape, and opens again', () async {
    final temp = await Directory.systemTemp.createTemp('database');
    addTearDown(() => temp.delete(recursive: true));
    final file = File(p.join(temp.path, 'lockin_z.sqlite'));
    final older = AppDatabase(NativeDatabase(file));
    await NotebookRepository(older).createNotebook('Biology');
    await older.customStatement('DROP INDEX strokes_tape');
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
      await older.close();

      for (var opening = 0; opening < 2; opening++) {
        final db = AppDatabase(NativeDatabase(file));
        expect((await db.select(db.notebooks).getSingle()).title, 'Biology');
        expect(await db.select(db.summaries).get(), isEmpty);
        expect(await db.select(db.flashcards).get(), isEmpty);
        expect(await db.select(db.quizzes).get(), isEmpty);
        await db.close();
      }
    },
  );
}
