import 'dart:math' as math;
import 'dart:ui' show Size;

import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/notebook_repository.dart';
import 'package:lockin_z/data/repositories/page_repository.dart';
import 'package:lockin_z/domain/models/notebook_page.dart';
import 'package:lockin_z/domain/models/stroke.dart';
import 'package:lockin_z/domain/models/tool_preferences.dart';
import 'package:lockin_z/ui/editor/view_models/editor_view_model.dart';
import 'package:lockin_z/ui/editor/view_models/ruler_view_model.dart';
import 'package:lockin_z/ui/editor/widgets/page_canvas.dart';
import 'package:lockin_z/ui/editor/widgets/ruler.dart';
import 'package:provider/provider.dart';

import '../../helpers/database.dart';
import '../../helpers/editor.dart';

const _half = RulerViewModel.halfThickness;

Future<void> _toggle(WidgetTester tester) async {
  await tester.tap(find.byTooltip('More options'));
  await tester.pumpAndSettle();
  await tester.ensureVisible(find.text('Ruler'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Ruler'));
  await tester.pumpAndSettle();
}

RulerViewModel _ruler(WidgetTester tester) =>
    tester.widget<RulerOverPages>(find.byType(RulerOverPages)).ruler;

/// The middle of the ruler, on the screen.
Offset _middle(WidgetTester tester) {
  final pages = find.byType(RulerOverPages);
  return tester.getTopLeft(pages) +
      _ruler(tester).centerIn(tester.getSize(pages));
}

/// A wobbly line from [from], [by] further on.
Future<void> _draw(
  WidgetTester tester,
  Offset from,
  Offset by, {
  PointerDeviceKind kind = PointerDeviceKind.stylus,
}) async {
  final pointer = await tester.startGesture(from, kind: kind);
  for (var i = 1; i <= 20; i++) {
    await pointer.moveTo(from + by * (i / 20) + Offset(0, i.isOdd ? 5 : -5));
  }
  await pointer.up();
  await tester.pump();
}

Future<List<Stroke>> _strokes(AppDatabase db, String notebookId) async {
  final page = (await PageRepository(db).getPages(notebookId)).single;
  return PageRepository(db).getStrokes(page.id);
}

EditorViewModel _editor(WidgetTester tester) =>
    tester.element(find.byType(PageCanvas)).read<EditorViewModel>();

void main() {
  testWidgetsWithDatabase('a line near its edge runs along it, others stay as '
      'drawn', (tester, db) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    await pumpEditor(tester, db, notebook.id);
    await _toggle(tester);
    final middle = _middle(tester);
    final page = tester.getRect(find.byType(PageCanvas));
    final scale = page.width / NotebookPage.a4Width;

    // From just above it, from on it, and from far away.
    await _draw(
      tester,
      middle + const Offset(-120, -_half - 10),
      const Offset(200, 0),
    );
    await _draw(tester, middle + const Offset(-120, 20), const Offset(200, 0));
    await _draw(tester, middle + const Offset(-120, 120), const Offset(200, 0));
    final strokes = await _strokes(db, notebook.id);
    expect(strokes, hasLength(3));

    final pen = EditorTool.pen.defaultSize;
    for (final (stroke, side) in [(strokes[0], -1), (strokes[1], 1)]) {
      final edge = (middle.dy + side * _half - page.top) / scale;
      for (final point in stroke.points) {
        expect(point.y, closeTo(edge + side * pen / 2, 0.01));
      }
      final xs = [for (final point in stroke.points) point.x];
      expect((xs.last - xs.first) * scale, closeTo(200, 1));
    }
    final free = [for (final point in strokes[2].points) point.y];
    expect(free.reduce(math.max) - free.reduce(math.min), greaterThan(5));

    // One step each to undo.
    _editor(tester).undo();
    expect(await _strokes(db, notebook.id), hasLength(2));
  });

  testWidgetsWithDatabase('a finger moves it and never draws on it, two turn '
      'it, and the page stays', (tester, db) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    await pumpEditor(tester, db, notebook.id);
    await _toggle(tester);
    final before = _middle(tester);
    final page = tester.getRect(find.byType(PageCanvas));

    await tester.dragFrom(
      before + const Offset(100, 0),
      const Offset(-30, 90),
      touchSlopX: 0,
      touchSlopY: 0,
    );
    await tester.pump();
    expect(_middle(tester), before + const Offset(-30, 90));

    final middle = _middle(tester);
    final left = await tester.startGesture(middle - const Offset(90, 0));
    final right = await tester.startGesture(
      middle + const Offset(90, 0),
      pointer: 7,
    );
    // Both a sixth of a turn round the middle.
    for (var i = 1; i <= 30; i++) {
      final arm = Offset.fromDirection(i * math.pi / 90, 90);
      await left.moveTo(middle - arm);
      await right.moveTo(middle + arm);
    }
    await tester.pump();
    expect(_ruler(tester).angle, closeTo(math.pi / 3, 0.01));
    expect(_ruler(tester).degrees, 120);
    expect((_middle(tester) - middle).distance, lessThan(1));
    // Near upright it goes there.
    for (var i = 31; i <= 44; i++) {
      final arm = Offset.fromDirection(i * math.pi / 90, 90);
      await left.moveTo(middle - arm);
      await right.moveTo(middle + arm);
    }
    expect(_ruler(tester).degrees, 90);
    await left.up();
    await right.up();
    await tester.pump();
    expect(_ruler(tester).degrees, 90);

    expect(tester.getRect(find.byType(PageCanvas)), page);
    expect(await _strokes(db, notebook.id), isEmpty);
  });

  testWidgetsWithDatabase("a tap with two fingers on it doesn't undo", (
    tester,
    db,
  ) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    await pumpEditor(tester, db, notebook.id);
    final viewModel = _editor(tester);
    final middle = tester.getCenter(find.byType(PageCanvas));
    // Not a pen, whose hand may rest on the page.
    await _draw(
      tester,
      middle + const Offset(-60, 100),
      const Offset(60, 0),
      kind: PointerDeviceKind.touch,
    );
    expect(viewModel.canUndo, isTrue);
    await _toggle(tester);

    Future<void> tapWithTwo(Offset at) async {
      final one = await tester.startGesture(at);
      final two = await tester.startGesture(
        at + const Offset(60, 0),
        pointer: 7,
      );
      await tester.pump(const Duration(milliseconds: 50));
      await one.up();
      await two.up();
      await tester.pump(const Duration(milliseconds: 500));
    }

    await tapWithTwo(_middle(tester) + const Offset(60, 0));
    expect(viewModel.canUndo, isTrue);
    await tapWithTwo(_middle(tester) + const Offset(-60, 200));
    expect(viewModel.canUndo, isFalse);
  });

  testWidgetsWithDatabase('its buttons turn it and put it away', (
    tester,
    db,
  ) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    await pumpEditor(tester, db, notebook.id);
    await _toggle(tester);
    for (final degrees in [45, 90, 135, 0, 45]) {
      await tester.tap(find.byTooltip('Turn the ruler'));
      await tester.pump();
      expect(find.text('$degrees°'), findsOne);
    }
    await tester.tap(find.byTooltip('Put the ruler away'));
    await tester.pumpAndSettle();
    expect(find.byType(RulerOverPages), findsNothing);
  });

  test("it can't be lost off the screen, also when that gets smaller", () {
    final ruler = RulerViewModel();
    addTearDown(ruler.dispose);
    expect(ruler.centerIn(const Size(400, 800)), const Offset(200, 400));
    ruler
      ..down(1, const Offset(200, 400))
      ..move(1, const Offset(3000, -900))
      ..up(1);
    expect(ruler.centerIn(const Size(400, 800)), const Offset(400, 0));
    expect(ruler.centerIn(const Size(300, 200)), const Offset(300, 0));
    // A finger that never touched it does nothing.
    ruler
      ..move(5, Offset.zero)
      ..up(5);
    expect(ruler.isHeld, isFalse);
  });

  testWidgetsWithDatabase('the highlighter, tape and the line shape follow it, '
      'other shapes and the eraser not', (tester, db) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    await pumpEditor(tester, db, notebook.id);
    await _toggle(tester);
    await tester.tap(find.byTooltip('Turn the ruler'));
    await tester.pump();
    final viewModel = _editor(tester);
    final middle = _middle(tester);
    // Along the edge at 45°, rising to the right.
    const along = Offset(math.sqrt1_2, -math.sqrt1_2);
    const out = Offset(math.sqrt1_2, math.sqrt1_2);
    final from = middle - along * 120 + out * (_half + 5);
    for (final tool in [
      EditorTool.highlighter,
      EditorTool.tape,
      EditorTool.shapes,
    ]) {
      viewModel.setTool(tool);
      await tester.pump();
      await _draw(tester, from, along * 200);
      final stroke = (await _strokes(db, notebook.id)).last;
      final (first, last) = (stroke.points.first, stroke.points.last);
      expect(last.x - first.x, closeTo(first.y - last.y, 0.1), reason: '$tool');
      expect(last.x - first.x, greaterThan(50), reason: '$tool');
    }
    viewModel.setShape(ShapeKind.rectangle);
    await _draw(tester, from, along * 200);
    final box = (await _strokes(db, notebook.id)).last;
    expect(box.points.length, greaterThan(3));
  });
}
