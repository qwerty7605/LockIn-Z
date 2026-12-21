import 'dart:async';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/database/notebook_data.dart';
import 'package:lockin_z/data/repositories/notebook_repository.dart';
import 'package:lockin_z/data/repositories/page_repository.dart';
import 'package:lockin_z/domain/models/notebook_page.dart';
import 'package:lockin_z/domain/models/page_change.dart';
import 'package:lockin_z/domain/models/stroke.dart';

/// Starts [write] when strokes are first read, as the notebook screen can
/// write while a backup reads the notebook, and lets it finish first unless
/// something holds it back.
class _WritesWhileReading extends QueryInterceptor {
  Future<void> Function()? write;
  Future<void>? written;

  /// Where the write starts: not within the read, like the screen's writes.
  final _outside = Zone.current;

  @override
  Future<List<Map<String, Object?>>> runSelect(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) async {
    if (write case final write? when statement.contains('"strokes"')) {
      this.write = null;
      final written = _outside.run(write);
      this.written = written;
      await Future.any([
        written,
        Future<void>.delayed(const Duration(milliseconds: 100)),
      ]);
    }
    return executor.runSelect(statement, args);
  }
}

void main() {
  test('reads a notebook as it was at one moment', () async {
    final interceptor = _WritesWhileReading();
    final db = AppDatabase(NativeDatabase.memory().interceptWith(interceptor));
    addTearDown(db.close);
    final pages = PageRepository(db);
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    final row = await (db.select(
      db.notebooks,
    )..where((row) => row.id.equals(notebook.id))).getSingle();
    Future<void> addPageWithInk() async {
      await pages.insertPage(
        NotebookPage(id: 'new page', notebookId: notebook.id, position: 1),
      );
      await pages.applyChange(
        PageChange(
          addedStrokes: [
            Stroke(
              id: 'ink',
              pageId: 'new page',
              tool: StrokeTool.pen,
              color: 0xFF000000,
              width: 2,
              points: const [StrokePoint(x: 1, y: 1), StrokePoint(x: 9, y: 9)],
              startedAt: DateTime.utc(2026, 12, 21),
            ),
          ],
        ),
      );
    }

    interceptor.write = addPageWithInk;
    final data = await NotebookData.read(db, row, withAudio: const {});

    // Ink on a page it doesn't have couldn't be put back: restoring the
    // notebook would fail.
    final pageIds = {for (final page in data.pages) page.id};
    expect(
      data.strokes.where((stroke) => !pageIds.contains(stroke.pageId)),
      isEmpty,
    );
    // The page and its ink came after.
    await interceptor.written;
    expect(await pages.getPages(notebook.id), hasLength(2));
  });
}
