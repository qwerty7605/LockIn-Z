import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/database/kept_files.dart';
import 'package:lockin_z/data/repositories/notebook_repository.dart';
import 'package:lockin_z/data/repositories/page_repository.dart';
import 'package:lockin_z/data/repositories/undo_repository.dart';
import 'package:lockin_z/domain/models/page_change.dart';
import 'package:lockin_z/domain/models/page_image.dart';
import 'package:lockin_z/domain/models/page_text.dart';
import 'package:lockin_z/domain/models/stroke.dart';

void main() {
  late AppDatabase db;
  late UndoRepository undo;
  late String notebookId;
  late String pageId;

  Stroke stroke(String id, {String? page}) => Stroke(
    id: id,
    pageId: page ?? pageId,
    tool: StrokeTool.highlighter,
    color: 0x80FFEB3B,
    width: 12,
    points: const [
      StrokePoint(x: 1, y: 2, pressure: 0.25, tilt: 0.5, orientation: 1),
      StrokePoint(x: 3, y: 4, pressure: 0.75, time: 8),
    ],
    startedAt: DateTime.utc(2026, 12, 20, 9),
  );

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    undo = UndoRepository(db);
    notebookId = (await NotebookRepository(db).createNotebook('Biology')).id;
    pageId = (await PageRepository(db).getPages(notebookId)).single.id;
  });

  tearDown(() => db.close());

  test('saves steps and reads them back as they were', () async {
    final image = PageImage(
      id: 'image',
      pageId: pageId,
      fileId: 'file',
      x: 10,
      y: 20,
      width: 100,
      height: 50,
      crop: const ImageCrop(0.1, 0, 1, 0.9),
      rotation: 0.5,
      addedAt: DateTime.utc(2026, 12, 20, 10),
    );
    final text = PageText(
      id: 'text',
      pageId: pageId,
      content: 'Cells',
      fontSize: 16,
      color: 0xFF000000,
      x: 5,
      y: 6,
      width: 80,
      height: 20,
      rotation: 0,
      addedAt: DateTime.utc(2026, 12, 20, 11),
    );
    await undo.save(
      notebookId,
      undoable: [
        PageChange(addedStrokes: [stroke('a')]),
        PageChange(removedImages: [image], addedTexts: [text]),
      ],
      redoable: [
        PageChange(removedStrokes: [stroke('b')]),
      ],
    );

    final saved = (await undo.load(notebookId))!;
    expect(saved.undoable, hasLength(2));
    final drawn = saved.undoable.first.addedStrokes.single;
    expect(drawn.tool, StrokeTool.highlighter);
    expect(drawn.points.first.tilt, 0.5);
    expect(drawn.points.last.time, 8);
    final back = saved.undoable.last.removedImages.single;
    expect(back.crop.left, closeTo(0.1, 1e-9));
    expect(back.rotation, 0.5);
    expect(saved.undoable.last.addedTexts.single.content, 'Cells');
    expect(saved.redoable.single.removedStrokes.single.id, 'b');
    // The deleted image's file stays, for undo to bring it back.
    expect(await filesKeptForHistory(db), {'file'});
  });

  test('leaves out pages that are gone', () async {
    await undo.save(
      notebookId,
      undoable: [
        PageChange(
          addedStrokes: [
            stroke('a'),
            stroke('b', page: 'gone'),
          ],
        ),
        PageChange(addedStrokes: [stroke('c', page: 'gone')]),
      ],
      redoable: const [],
    );

    final saved = (await undo.load(notebookId))!;
    expect(saved.undoable.single.addedStrokes.single.id, 'a');
  });

  test('keeps the newest steps, and goes with the notebook', () async {
    await undo.save(
      notebookId,
      undoable: [
        for (var i = 0; i < UndoRepository.maxSteps + 5; i++)
          PageChange(addedStrokes: [stroke('$i')]),
      ],
      redoable: const [],
    );
    final saved = (await undo.load(notebookId))!;
    expect(saved.undoable, hasLength(UndoRepository.maxSteps));
    expect(saved.undoable.last.addedStrokes.single.id, '104');

    await NotebookRepository(db).deleteNotebook(notebookId);
    expect(await undo.load(notebookId), isNull);
    // Saving for a deleted notebook does nothing.
    await undo.save(
      notebookId,
      undoable: [
        PageChange(addedStrokes: [stroke('a')]),
      ],
      redoable: const [],
    );
    expect(await db.select(db.undoHistories).get(), isEmpty);
  });
}
