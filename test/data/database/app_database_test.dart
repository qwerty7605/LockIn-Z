import 'dart:io';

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
