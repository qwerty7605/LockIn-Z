import 'package:drift/native.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/notebook_repository.dart';
import 'package:lockin_z/data/repositories/page_repository.dart';
import 'package:lockin_z/data/repositories/settings_repository.dart';
import 'package:lockin_z/domain/models/stroke.dart';
import 'package:lockin_z/domain/models/tool_preferences.dart';
import 'package:lockin_z/ui/editor/ink/ink_pointer.dart';
import 'package:lockin_z/ui/editor/view_models/editor_view_model.dart';

InkPointer _finger(double x, double y, {int pointer = 1, int ms = 0}) =>
    InkPointer(
      pointer: pointer,
      kind: PointerDeviceKind.touch,
      x: x,
      y: y,
      timeStamp: Duration(milliseconds: ms),
    );

InkPointer _pen(
  double x,
  double y, {
  int pointer = 9,
  int ms = 0,
  double pressure = 0.8,
}) => InkPointer(
  pointer: pointer,
  kind: PointerDeviceKind.stylus,
  x: x,
  y: y,
  pressure: pressure,
  timeStamp: Duration(milliseconds: ms),
);

void main() {
  late AppDatabase db;
  late PageRepository pages;
  late SettingsRepository settings;
  late String notebookId;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    pages = PageRepository(db);
    settings = SettingsRepository(db);
    notebookId = (await NotebookRepository(db).createNotebook('Biology')).id;
  });

  tearDown(() => db.close());

  Future<EditorViewModel> openEditor() async {
    final viewModel = EditorViewModel(
      notebookRepository: NotebookRepository(db),
      pageRepository: pages,
      settingsRepository: settings,
      notebookId: notebookId,
    );
    addTearDown(viewModel.dispose);
    await viewModel.ready;
    return viewModel;
  }

  /// Draws a short line from (10, 10) to (30, 30) with [pointer].
  void drawLine(
    EditorViewModel viewModel,
    InkPointer Function(double x, double y, int ms) pointer,
  ) {
    viewModel
      ..pointerDown(viewModel.pages.single, pointer(10, 10, 0))
      ..pointerMove(pointer(20, 20, 8))
      ..pointerUp(pointer(30, 30, 16));
  }

  Future<int> savedStrokeCount(EditorViewModel viewModel) async {
    await viewModel.saved;
    return (await pages.getStrokes(viewModel.pages.single.pageId)).length;
  }

  test('a finger stroke is shown and saved', () async {
    final viewModel = await openEditor();

    drawLine(viewModel, (x, y, ms) => _finger(x, y, ms: ms));
    await viewModel.saved;

    final stroke = (await pages.getStrokes(viewModel.pages.single.pageId))
        .single;
    expect(stroke.points.map((p) => p.x), [10, 20, 30]);
    expect(stroke.points.map((p) => p.time), [0, 8, 16]);
    expect(stroke.points.first.pressure, 0.5);
    expect(viewModel.pages.single.strokes.value, hasLength(1));
    expect(viewModel.pages.single.active.value, isEmpty);
  });

  test('pen strokes keep their pressure, even at lift-off', () async {
    final viewModel = await openEditor();
    final page = viewModel.pages.single;

    viewModel
      ..pointerDown(page, _pen(10, 10, pressure: 0.3))
      ..pointerMove(_pen(20, 20, ms: 8, pressure: 0.9))
      ..pointerUp(_pen(30, 30, ms: 16, pressure: 0));
    await viewModel.saved;

    final stroke = (await pages.getStrokes(page.pageId)).single;
    expect(stroke.points.map((p) => p.pressure), [
      closeTo(0.3, 1e-6),
      closeTo(0.9, 1e-6),
      closeTo(0.9, 1e-6),
    ]);
  });

  test('fingers do nothing while finger drawing is off', () async {
    final viewModel = await openEditor();
    await viewModel.setDrawWithFinger(false);

    drawLine(viewModel, (x, y, ms) => _finger(x, y, ms: ms));

    expect(await savedStrokeCount(viewModel), 0);
  });

  test('a pen landing during a finger stroke cancels it', () async {
    final viewModel = await openEditor();
    final page = viewModel.pages.single;

    viewModel
      ..pointerDown(page, _finger(50, 50)) // the side of the hand
      ..pointerDown(page, _pen(10, 10))
      ..pointerMove(_finger(60, 60, ms: 8))
      ..pointerMove(_pen(20, 20, ms: 8))
      ..pointerUp(_pen(30, 30, ms: 16))
      ..pointerUp(_finger(60, 60, ms: 20));
    await viewModel.saved;

    final stroke = (await pages.getStrokes(page.pageId)).single;
    expect(stroke.points.first.x, 10);
  });

  test('a second finger cancels a finger stroke', () async {
    final viewModel = await openEditor();
    final page = viewModel.pages.single;

    viewModel
      ..pointerDown(page, _finger(10, 10))
      ..pointerMove(_finger(20, 20, ms: 8))
      ..pointerDown(page, _finger(80, 80, pointer: 2))
      ..pointerUp(_finger(30, 30, ms: 16))
      ..pointerUp(_finger(80, 80, pointer: 2, ms: 16));

    expect(await savedStrokeCount(viewModel), 0);
    expect(page.active.value, isEmpty);
  });

  test('the first pen turns finger drawing off, and says so once', () async {
    final viewModel = await openEditor();
    var announcements = 0;
    viewModel.onPenFirstUsed.listen((_) => announcements++);

    drawLine(viewModel, (x, y, ms) => _pen(x, y, ms: ms));
    drawLine(viewModel, (x, y, ms) => _pen(x, y, ms: ms));
    await viewModel.saved;
    await pumpEventQueue();

    expect(viewModel.drawWithFinger, isFalse);
    expect(await settings.drawWithFinger(), isFalse);
    expect(await settings.penDetected(), isTrue);
    expect(announcements, 1);
  });

  test('a cancelled pointer leaves no stroke', () async {
    final viewModel = await openEditor();
    final page = viewModel.pages.single;

    viewModel
      ..pointerDown(page, _finger(10, 10))
      ..pointerMove(_finger(20, 20, ms: 8))
      ..pointerCancel(1);

    expect(await savedStrokeCount(viewModel), 0);
    expect(page.active.value, isEmpty);
  });

  test('reopening the notebook shows its ink', () async {
    final first = await openEditor();
    drawLine(first, (x, y, ms) => _finger(x, y, ms: ms));
    await first.saved;

    final reopened = await openEditor();

    expect(reopened.pages.single.strokes.value, hasLength(1));
  });

  test('undo removes the last stroke and redo brings it back', () async {
    final viewModel = await openEditor();
    drawLine(viewModel, (x, y, ms) => _finger(x, y, ms: ms));
    expect(viewModel.canUndo, isTrue);

    viewModel.undo();
    expect(await savedStrokeCount(viewModel), 0);
    expect(viewModel.pages.single.strokes.value, isEmpty);
    expect(viewModel.canRedo, isTrue);

    viewModel.redo();
    expect(await savedStrokeCount(viewModel), 1);
    expect(viewModel.pages.single.strokes.value, hasLength(1));
  });

  test('drawing after an undo clears redo', () async {
    final viewModel = await openEditor();
    drawLine(viewModel, (x, y, ms) => _finger(x, y, ms: ms));
    viewModel.undo();

    drawLine(viewModel, (x, y, ms) => _finger(x, y, ms: ms));

    expect(viewModel.canRedo, isFalse);
    expect(await savedStrokeCount(viewModel), 1);
  });

  test('draws with the picked tool, size and color', () async {
    final viewModel = await openEditor();
    viewModel
      ..setTool(EditorTool.highlighter)
      ..setToolSize(20);

    drawLine(viewModel, (x, y, ms) => _finger(x, y, ms: ms));
    await viewModel.saved;

    final stroke = (await pages.getStrokes(viewModel.pages.single.pageId))
        .single;
    expect(stroke.tool, StrokeTool.highlighter);
    expect(stroke.width, 20);
    expect(stroke.color, EditorTool.highlighter.defaultColor);
  });

  test('a stroke keeps its tool when the tool changes mid-stroke', () async {
    final viewModel = await openEditor();
    final page = viewModel.pages.single;

    viewModel
      ..pointerDown(page, _finger(10, 10))
      ..setTool(EditorTool.brush)
      ..setToolSize(12)
      ..pointerMove(_finger(20, 20, ms: 8))
      ..pointerUp(_finger(30, 30, ms: 16));
    await viewModel.saved;

    final stroke = (await pages.getStrokes(page.pageId)).single;
    expect(stroke.tool, StrokeTool.pen);
    expect(stroke.width, EditorTool.pen.defaultSize);
  });

  test('remembers the picked tool and its size', () async {
    final first = await openEditor();
    first
      ..setTool(EditorTool.brush)
      ..setToolSize(9)
      ..setToolSize(10);
    await first.saved;

    final reopened = await openEditor();

    expect(reopened.tool, EditorTool.brush);
    expect(reopened.toolSize, 10);
  });
}
