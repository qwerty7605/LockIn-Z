import 'dart:math' as math;
import 'dart:ui' show Size;

import 'package:flutter/gestures.dart';
import 'package:flutter/semantics.dart' show SemanticsData;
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
import 'package:lockin_z/ui/editor/widgets/ruler_angle.dart';
import 'package:provider/provider.dart';

import '../../helpers/database.dart';
import '../../helpers/editor.dart';

const _half = RulerViewModel.halfThickness;

Future<void> _toggle(WidgetTester tester) async {
  await pickInMenu(tester, 'Ruler');
}

RulerViewModel _ruler(WidgetTester tester) =>
    tester.widget<RulerOverPages>(find.byType(RulerOverPages)).ruler;

/// The middle of the ruler, on the screen.
Offset _middle(WidgetTester tester) {
  final pages = find.byType(RulerOverPages);
  return tester.getTopLeft(pages) +
      _ruler(tester).centerIn(tester.getSize(pages));
}

/// Where the edge of a level ruler is that's [side] of its middle, on a page
/// [width] points wide.
double _edge(WidgetTester tester, int side, {int page = 0}) {
  final shown = tester.getRect(find.byType(PageCanvas).at(page));
  final scale = shown.width / NotebookPage.a4Width;
  return (_middle(tester).dy + side * _half - shown.top) / scale;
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

  testWidgetsWithDatabase('nothing is drawn through it, with any tool, by a '
      'pen or a finger', (tester, db) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    await pumpEditor(tester, db, notebook.id);
    await _toggle(tester);
    final viewModel = _editor(tester);
    final middle = _middle(tester);
    for (final kind in [PointerDeviceKind.touch, PointerDeviceKind.stylus]) {
      for (final (tool, shape) in [
        for (final tool in [
          EditorTool.pen,
          EditorTool.pencil,
          EditorTool.brush,
          EditorTool.highlighter,
          EditorTool.tape,
        ])
          (tool, null),
        for (final shape in [
          ShapeKind.line,
          ShapeKind.arrow,
          ShapeKind.rectangle,
          ShapeKind.ellipse,
        ])
          (EditorTool.shapes, shape),
      ]) {
        for (final side in [-1, 1]) {
          viewModel.setTool(tool);
          if (shape != null) viewModel.setShape(shape);
          await tester.pump();
          final reason = '$tool, $shape, $kind, $side';
          // From beside it, over it, to far on its other side.
          await _draw(
            tester,
            middle + Offset(-120, side * 160),
            Offset(200, side * -340),
            kind: kind,
          );
          final stroke = (await _strokes(db, notebook.id)).last;
          final edge = _edge(tester, side) + side * viewModel.toolSize / 2;
          final past = [
            for (final point in stroke.points)
              if ((point.y - edge) * side < -0.01) point.y,
          ];
          // An arrow's head is wider than its line.
          if (shape != ShapeKind.arrow) expect(past, isEmpty, reason: reason);
          // It came as far as the edge, and went on along it.
          final nearest = stroke.points
              .map((point) => (point.y - edge) * side)
              .reduce(math.min);
          expect(nearest, lessThan(1), reason: reason);
          // Let go of it, as the next line starts where it is.
          viewModel.clearSelection();
        }
      }
      expect(viewModel.drawsByRuler, isFalse);
    }
  });

  testWidgetsWithDatabase('a finger on its marks draws along them, and lines '
      'can come to it and leave it', (tester, db) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    await pumpEditor(tester, db, notebook.id);
    await _toggle(tester);
    final before = _middle(tester);
    final pen = EditorTool.pen.defaultSize;

    await _draw(
      tester,
      before + const Offset(-120, -_half + 6),
      const Offset(200, 0),
      kind: PointerDeviceKind.touch,
    );
    expect(_middle(tester), before);
    final along = (await _strokes(db, notebook.id)).single;
    final edge = _edge(tester, -1) - pen / 2;
    for (final point in along.points) {
      expect(point.y, closeTo(edge, 0.01));
    }

    // From far away onto it, along it, and away again.
    final finger = await tester.startGesture(before + const Offset(-150, -200));
    for (final to in const [
      Offset(-140, -100),
      Offset(-130, -20),
      Offset(-60, 10),
      Offset(20, -20),
      Offset(60, -100),
      Offset(70, -150),
      Offset(80, -200),
    ]) {
      await finger.moveTo(before + to);
    }
    await finger.up();
    await tester.pump();
    final drawn = [
      for (final point in (await _strokes(db, notebook.id)).last.points)
        point.y,
    ];
    expect(drawn.where((y) => (y - edge).abs() < 0.01), hasLength(3));
    expect(drawn.reduce(math.max), closeTo(edge, 0.01));
    expect(drawn.last, closeTo(drawn.first, 0.01));
  });

  testWidgetsWithDatabase('a line along it goes on on the next page', (
    tester,
    db,
  ) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    await pumpEditor(tester, db, notebook.id, size: const Size(412, 1300));
    _editor(tester).addPage();
    await tester.pumpAndSettle();
    await _toggle(tester);
    _ruler(tester).turnTo(90);
    await tester.pump();
    final middle = _middle(tester);
    final next = tester.getRect(find.byType(PageCanvas).at(1));
    final x = middle.dx + _half + 6;
    // The hand wanders over the ruler on its way down.
    final pen = await tester.startGesture(
      Offset(x, next.top - 200),
      kind: PointerDeviceKind.stylus,
    );
    for (var y = -190; y <= 200; y += 10) {
      await pen.moveTo(Offset(x + (y % 40 == 0 ? -30 : 8), next.top + y));
    }
    await pen.up();
    await tester.pump();
    final pages = await PageRepository(db).getPages(notebook.id);
    final scale = next.width / NotebookPage.a4Width;
    final wanted =
        (middle.dx + _half - next.left) / scale +
        EditorTool.pen.defaultSize / 2;
    for (final page in pages) {
      final stroke = (await PageRepository(db).getStrokes(page.id)).single;
      for (final point in stroke.points) {
        expect(point.x, closeTo(wanted, 0.01));
      }
      expect(stroke.points.length, greaterThan(10));
    }
  });

  testWidgetsWithDatabase('it lies still under a pen: neither its hand nor '
      'the finger that holds the ruler moves it', (tester, db) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    await pumpEditor(tester, db, notebook.id);
    await _toggle(tester);
    final before = _middle(tester);
    Duration ms(int time) => Duration(milliseconds: time);

    // The hand comes down on it just before its pen, and pushes it a little.
    final hand = await tester.createGesture(pointer: 11);
    await hand.down(before + const Offset(80, 10), timeStamp: ms(10000));
    await hand.moveBy(const Offset(3, 9), timeStamp: ms(10100));
    await tester.pump();
    expect(_middle(tester), isNot(before));
    final pen = await tester.createGesture(
      pointer: 12,
      kind: PointerDeviceKind.stylus,
    );
    await pen.down(
      before + const Offset(-100, -_half - 4),
      timeStamp: ms(10300),
    );
    await tester.pump();
    expect(_middle(tester), before);
    await hand.moveBy(const Offset(20, 30), timeStamp: ms(10400));
    await pen.moveBy(const Offset(150, 4), timeStamp: ms(10500));
    await pen.up(timeStamp: ms(10600));
    // It rests on, for the next line.
    await hand.moveBy(const Offset(5, 5), timeStamp: ms(12000));
    await hand.up(timeStamp: ms(12100));
    await tester.pump();
    expect(_middle(tester), before);
    expect(await _strokes(db, notebook.id), hasLength(1));

    // Later a finger moves it again.
    final finger = await tester.createGesture(pointer: 13);
    await finger.down(before + const Offset(80, 0), timeStamp: ms(20000));
    await finger.moveBy(const Offset(0, 50), timeStamp: ms(20100));
    await finger.up(timeStamp: ms(20200));
    await tester.pump();
    expect(_middle(tester), before + const Offset(0, 50));
  });

  testWidgetsWithDatabase('one finger holds it still while another draws', (
    tester,
    db,
  ) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    await pumpEditor(tester, db, notebook.id);
    await _toggle(tester);
    final before = _middle(tester);
    final holds = await tester.startGesture(before + const Offset(120, 0));
    final draws = await tester.startGesture(
      before + const Offset(-120, -_half - 5),
      pointer: 7,
    );
    await draws.moveBy(const Offset(60, 0));
    await holds.moveBy(const Offset(4, 12));
    await draws.moveBy(const Offset(60, 3));
    await draws.up();
    await tester.pump();
    expect(_middle(tester), before);
    expect(await _strokes(db, notebook.id), hasLength(1));
    // And moves it once that's done.
    await holds.moveBy(const Offset(0, 20));
    await holds.up();
    await tester.pump();
    expect(_middle(tester), before + const Offset(0, 20));
  });

  testWidgetsWithDatabase('two fingers turn it to every degree, also when '
      'they come down on its marks', (tester, db) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    await pumpEditor(tester, db, notebook.id);
    await _toggle(tester);
    final middle = _middle(tester);
    final page = tester.getRect(find.byType(PageCanvas).first);
    // On its marks, where one alone would draw.
    const down = Offset(0, _half - 4);
    final left = await tester.startGesture(
      middle + down - const Offset(150, 0),
    );
    final right = await tester.startGesture(
      middle + down + const Offset(150, 0),
      pointer: 7,
    );
    final seen = <int>[];
    for (var i = 1; i <= 100; i++) {
      // A tenth of a degree at a time.
      final arm = Offset.fromDirection(-i * math.pi / 1800, 150);
      await left.moveTo(middle + down - arm);
      await right.moveTo(middle + down + arm);
      if (seen.lastOrNull != _ruler(tester).degrees) {
        seen.add(_ruler(tester).degrees);
      }
    }
    await tester.pump();
    expect(seen, [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10]);
    expect(find.text('10°'), findsOne);
    await left.up();
    await right.up();
    await tester.pump();
    expect(await _strokes(db, notebook.id), isEmpty);
    expect(_editor(tester).canUndo, isFalse);
    expect(tester.getRect(find.byType(PageCanvas).first), page);
  });

  test('a finger that slips as it lifts leaves it at the degree it was', () {
    Duration ms(int time) => Duration(milliseconds: time);
    for (final (lift, wanted) in [(1040, 30), (1500, 31)]) {
      final ruler = RulerViewModel()
        ..centerIn(const Size(400, 800))
        ..turnTo(30)
        ..down(1, const Offset(100, 400), ms(0))
        ..down(2, const Offset(300, 400), ms(10))
        // A degree and a bit more, all at once.
        ..move(2, const Offset(300, 396), ms(1000))
        ..up(2, ms(lift));
      addTearDown(ruler.dispose);
      expect(ruler.degrees, wanted);
      expect(ruler.angle, closeTo(-wanted * math.pi / 180, 1e-9));
    }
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
    for (var i = 31; i <= 45; i++) {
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

  testWidgetsWithDatabase('its number opens a card that turns it to any '
      'degree', (tester, db) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    await pumpEditor(tester, db, notebook.id);
    await _toggle(tester);
    final viewModel = _editor(tester);
    final middle = _middle(tester);
    int degrees() => _ruler(tester).degrees;
    await tester.tap(find.byTooltip('Set the angle'));
    await tester.pumpAndSettle();
    final card = tester.getRect(find.byType(RulerAngle));

    // A degree at a time, and on past both ends.
    final more = find.bySemanticsLabel('One degree more');
    final less = find.bySemanticsLabel('One degree less');
    for (final wanted in [1, 2, 3]) {
      await tester.tap(more);
      await tester.pump();
      expect(degrees(), wanted);
    }
    for (final wanted in [2, 1, 0, 179, 178]) {
      await tester.tap(less);
      await tester.pump();
      expect(degrees(), wanted);
    }
    // For as long as it's held.
    final held = await tester.startGesture(tester.getCenter(more));
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(const Duration(milliseconds: 450));
    await held.up();
    await tester.pump();
    expect(degrees(), inInclusiveRange(1, 6));
    final now = degrees();
    await tester.pump(const Duration(seconds: 1));
    expect(degrees(), now);

    // The usual ones.
    for (final wanted in [45, 90, 135, 0]) {
      await tester.tap(find.text('$wanted°').last);
      await tester.pump();
      expect(degrees(), wanted);
    }

    // The dial stops at each degree on its way.
    final seen = <int>[];
    final dial = await tester.startGesture(
      tester.getCenter(find.byType(AngleDial)),
    );
    await dial.moveBy(const Offset(-20, 0));
    for (var i = 0; i < 10 * AngleDial.step; i++) {
      await dial.moveBy(const Offset(-1, 0));
      await tester.pump(const Duration(milliseconds: 16));
      if (seen.lastOrNull != degrees()) seen.add(degrees());
    }
    // Still, so that it doesn't go on.
    await tester.pump(const Duration(milliseconds: 200));
    await dial.up();
    await tester.pumpAndSettle();
    expect(seen, [for (var i = seen.first; i <= seen.last; i++) i]);
    expect(seen.length, greaterThanOrEqualTo(10));
    expect(degrees(), seen.last);
    expect(_ruler(tester).angle, closeTo(-degrees() * math.pi / 180, 1e-9));

    // A flick goes on, and ends at a whole degree.
    await tester.fling(find.byType(AngleDial), const Offset(-60, 0), 900);
    await tester.pumpAndSettle();
    expect(degrees(), greaterThan(seen.last + 7));

    // It stays open and in place while the ruler turns and moves.
    expect(tester.getRect(find.byType(RulerAngle)), card);
    expect(_middle(tester), middle);
    _ruler(tester).turnTo(0);
    await tester.pump();
    await tester.dragFrom(
      middle + const Offset(100, 0),
      const Offset(0, -30),
      touchSlopY: 0,
    );
    await tester.pumpAndSettle();
    expect(_middle(tester), middle - const Offset(0, 30));
    expect(find.byType(RulerAngle), findsOne);

    // A touch on the page only closes it.
    await _draw(
      tester,
      middle + const Offset(-60, 260),
      const Offset(60, 0),
      kind: PointerDeviceKind.touch,
    );
    await tester.pumpAndSettle();
    expect(find.byType(RulerAngle), findsNothing);
    expect(await _strokes(db, notebook.id), isEmpty);
    await _draw(
      tester,
      middle + const Offset(-60, 260),
      const Offset(60, 0),
      kind: PointerDeviceKind.touch,
    );
    expect(await _strokes(db, notebook.id), hasLength(1));

    // Putting the ruler away puts the card away too.
    await tester.tap(find.byTooltip('Set the angle'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Put the ruler away'));
    await tester.pumpAndSettle();
    expect(find.byType(RulerOverPages), findsNothing);
    expect(find.byType(RulerAngle), findsNothing);
    viewModel.undo();
    await _draw(
      tester,
      middle + const Offset(-60, 0),
      const Offset(60, 0),
      kind: PointerDeviceKind.touch,
    );
    expect(await _strokes(db, notebook.id), hasLength(1));
  });

  testWidgetsWithDatabase('its angle can be set without seeing it', (
    tester,
    db,
  ) async {
    final handle = tester.ensureSemantics();
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    await pumpEditor(tester, db, notebook.id);
    await _toggle(tester);
    await tester.tap(find.byTooltip('Set the angle'));
    await tester.pumpAndSettle();
    final dial = find.semantics.byLabel('Angle');
    SemanticsData said() => dial.evaluate().single.getSemanticsData();
    expect(said().flagsCollection.isSlider, isTrue);
    expect(said().value, '0 degrees');
    expect(said().increasedValue, '1 degree');
    expect(said().decreasedValue, '179 degrees');
    tester.semantics.decrease(dial);
    await tester.pump();
    expect(_ruler(tester).degrees, 179);
    for (final wanted in [0, 1]) {
      tester.semantics.increase(dial);
      await tester.pump();
      expect(_ruler(tester).degrees, wanted);
    }
    expect(said().value, '1 degree');
    handle.dispose();
  });

  test("it can't be lost off the screen, also when that gets smaller", () {
    final ruler = RulerViewModel();
    addTearDown(ruler.dispose);
    expect(ruler.centerIn(const Size(400, 800)), const Offset(200, 400));
    ruler
      ..down(1, const Offset(200, 400), Duration.zero)
      ..move(1, const Offset(3000, -900), Duration.zero)
      ..up(1, Duration.zero);
    expect(ruler.centerIn(const Size(400, 800)), const Offset(400, 0));
    expect(ruler.centerIn(const Size(300, 200)), const Offset(300, 0));
    // A finger that never touched it does nothing.
    ruler
      ..move(5, Offset.zero, Duration.zero)
      ..up(5, Duration.zero);
    expect(ruler.isHeld, isFalse);
  });

  testWidgetsWithDatabase('the highlighter, tape and the line shape follow it '
      'at an angle too', (tester, db) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    await pumpEditor(tester, db, notebook.id);
    await _toggle(tester);
    _ruler(tester).turnTo(45);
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
    // A box that would reach under it is as big as fits beside it.
    viewModel.setShape(ShapeKind.rectangle);
    await _draw(tester, from + out * 40, along * 200);
    final shown = tester.getRect(find.byType(PageCanvas).first);
    final scale = shown.width / NotebookPage.a4Width;
    final box = (await _strokes(db, notebook.id)).last;
    final away = [
      for (final point in box.points)
        if (Offset(point.x, point.y) * scale + shown.topLeft - middle
            case final at)
          at.dx * out.dx + at.dy * out.dy - _half,
    ];
    final ink = viewModel.toolSize / 2 * scale;
    expect(away.reduce(math.min), closeTo(ink, 0.5));
  });

  testWidgetsWithDatabase('the eraser and the lasso work under it', (
    tester,
    db,
  ) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    await pumpEditor(tester, db, notebook.id);
    final viewModel = _editor(tester);
    final middle = tester.getCenter(find.byType(PageCanvas).first);
    // Upright lines, which the ruler will lie over.
    for (final x in [-60.0, 60.0]) {
      await _draw(tester, middle + Offset(x, -80), const Offset(0, 160));
    }
    await _toggle(tester);
    viewModel.setTool(EditorTool.lasso);
    await tester.pump();
    final lasso = await tester.startGesture(
      middle + const Offset(20, -100),
      kind: PointerDeviceKind.stylus,
    );
    for (final to in const [
      Offset(100, -100),
      Offset(100, 100),
      Offset(20, 100),
      Offset(20, -90),
    ]) {
      await lasso.moveTo(middle + to);
      expect(viewModel.drawsByRuler, isFalse);
    }
    await lasso.up();
    await tester.pump();
    expect(viewModel.pages.single.selection.value?.strokes, hasLength(1));
    viewModel
      ..clearSelection()
      ..setTool(EditorTool.eraser);
    await tester.pump();
    // Right through the first line, where the ruler covers it.
    await _draw(
      tester,
      _middle(tester) - const Offset(90, 0),
      const Offset(50, 0),
    );
    // That cut it in two.
    expect(await _strokes(db, notebook.id), hasLength(3));
  });
}
