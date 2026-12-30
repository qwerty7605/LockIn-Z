import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/semantics.dart' show SemanticsData;
import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/repositories/notebook_repository.dart';
import 'package:lockin_z/domain/models/ruler_unit.dart';
import 'package:lockin_z/domain/models/stroke.dart';
import 'package:lockin_z/domain/models/tool_preferences.dart';
import 'package:lockin_z/ui/editor/ink/protractor_on_page.dart';
import 'package:lockin_z/ui/editor/view_models/protractor_view_model.dart';
import 'package:lockin_z/ui/editor/widgets/options_card.dart';
import 'package:lockin_z/ui/editor/widgets/page_canvas.dart';
import 'package:lockin_z/ui/editor/widgets/protractor.dart';
import 'package:lockin_z/ui/editor/widgets/ruler.dart';
import 'package:lockin_z/ui/editor/widgets/strip_dial.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/database.dart';
import '../../helpers/drawing_tools.dart';
import '../../helpers/editor.dart';

final _armEnd = find.byTooltip('Set the angle');
final _turn = find.byTooltip('Turn the protractor');
final _away = find.byTooltip('Put the protractor away');

ProtractorViewModel _protractor(WidgetTester tester) => toolOut(tester);

Finder _inCard(Finder what) =>
    find.descendant(of: find.byType(OptionsCard), matching: what);

Offset _way(num degrees, [double far = 1]) =>
    Offset.fromDirection(-degrees * math.pi / 180, far);

/// A shaky line from about its corner, [far] at [degrees].
List<Offset> _shaky(Offset corner, num degrees, double far) => [
  corner + const Offset(3, 4),
  for (var i = 1; i <= 20; i++)
    corner + _way(degrees, far * i / 20) + _way(degrees + 90, i.isOdd ? 4 : -4),
];

/// All that [stroke] passes, from the protractor's corner.
List<Offset> _passed(WidgetTester tester, Stroke stroke) {
  final place = (toolOnPage(tester) as ProtractorOnPage).place;
  final points = [
    for (final point in stroke.points) place.fromTool(Offset(point.x, point.y)),
  ];
  return [
    points.first,
    for (var i = 1; i < points.length; i++)
      for (var share = 1; share <= 10; share++)
        Offset.lerp(points[i - 1], points[i], share / 10)!,
  ];
}

void main() {
  testWidgetsWithDatabase('lines from its corner run along its arm or its base '
      'line, at exactly that angle', (tester, db) async {
    final notebook = await NotebookRepository(db).createNotebook('Geometry');
    await pumpEditor(tester, db, notebook.id);
    await tapTool(tester, 'Protractor');
    _protractor(tester).moveArm(37);
    await tester.pump();
    final corner = middleOfTool(tester);
    const lines = [37, 0, 180];
    for (final degrees in lines) {
      await drawThrough(tester, _shaky(corner, degrees, 150));
    }
    final strokes = await strokesOf(db, notebook.id);
    expect(strokes, hasLength(lines.length));
    for (final (i, degrees) in lines.indexed) {
      final line = _passed(tester, strokes[i]);
      expect(line.first.distance, lessThan(0.02));
      expect(line.last.distance, closeTo(150, 0.1));
      for (final at in line) {
        expect((at - _way(degrees, at.distance)).distance, lessThan(0.02));
      }
    }

    // Turned, both turn with it.
    _protractor(tester).turnTo(90);
    await tester.pump();
    await drawThrough(tester, _shaky(corner, 90 + 37, 120));
    final turned = _passed(tester, (await strokesOf(db, notebook.id)).last);
    expect(turned.last.direction, closeTo(_way(37).direction, 0.001));

    // One step each to undo.
    editorOf(tester).undo();
    expect(await strokesOf(db, notebook.id), hasLength(lines.length));
  });

  testWidgetsWithDatabase('nothing is drawn through it, with any tool, by a '
      'pen or a finger', (tester, db) async {
    final notebook = await NotebookRepository(db).createNotebook('Geometry');
    await pumpEditor(tester, db, notebook.id);
    await tapTool(tester, 'Protractor');
    final viewModel = editorOf(tester);
    final corner = middleOfTool(tester);
    final radius = _protractor(tester).radius;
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
          ShapeKind.rectangle,
          ShapeKind.ellipse,
        ])
          (EditorTool.shapes, shape),
      ]) {
        viewModel.setTool(tool);
        if (shape != null) viewModel.setShape(shape);
        await tester.pump();
        // Down through its top, up through its strip, and round it.
        for (final line in [
          [Offset(-70, -radius - 40), const Offset(-20, 160)],
          [const Offset(90, 130), Offset(60, -radius - 60)],
          [
            Offset(-radius * 0.8, -radius * 0.8),
            Offset(0, -radius + 10),
            Offset(radius * 0.7, -radius * 0.6),
          ],
        ]) {
          await drawThrough(tester, [
            for (var i = 1; i < line.length; i++)
              for (var share = 0; share <= 12; share++)
                corner + Offset.lerp(line[i - 1], line[i], share / 12)!,
          ], kind: kind);
          final stroke = (await strokesOf(db, notebook.id)).last;
          final on = toolOnPage(tester) as ProtractorOnPage;
          final away = -viewModel.toolSize / 2 / on.place.pixel;
          final depths = _passed(tester, stroke).map(on.depthAt);
          final reason = '$tool, $shape, $kind, $line';
          expect(
            depths.reduce(math.max),
            lessThan(away + 0.15),
            reason: reason,
          );
          // It came as far as the edge.
          expect(
            depths.reduce(math.max),
            greaterThan(away - 1),
            reason: reason,
          );
          // Let go of it, as the next line starts where it is.
          viewModel.clearSelection();
        }
      }
      expect(viewModel.isGuided, isFalse);
    }
  });

  testWidgetsWithDatabase('a finger draws along its lines, moves it by the '
      'rest, and two turn it', (tester, db) async {
    final notebook = await NotebookRepository(db).createNotebook('Geometry');
    await pumpEditor(tester, db, notebook.id);
    await tapTool(tester, 'Protractor');
    final page = tester.getRect(find.byType(PageCanvas));
    final before = middleOfTool(tester);
    await drawThrough(tester, [
      for (var i = 0; i <= 10; i++)
        before + Offset(i.isEven ? 8 : -8, -30.0 - i * 10),
    ], kind: PointerDeviceKind.touch);
    expect(middleOfTool(tester), before);
    for (final at in _passed(
      tester,
      (await strokesOf(db, notebook.id)).single,
    )) {
      expect(at.dx, closeTo(0, 0.02));
    }

    await tester.dragFrom(
      before + const Offset(-60, -60),
      const Offset(30, 40),
      touchSlopX: 0,
      touchSlopY: 0,
    );
    await tester.pump();
    final corner = middleOfTool(tester);
    expect(corner, before + const Offset(30, 40));

    final left = await tester.startGesture(corner - const Offset(80, 50));
    final right = await tester.startGesture(
      corner + const Offset(80, -50),
      pointer: 7,
    );
    for (var i = 1; i <= 30; i++) {
      final half = _way(i, 80);
      await left.moveTo(corner - const Offset(0, 50) - half);
      await right.moveTo(corner - const Offset(0, 50) + half);
    }
    await left.up();
    await right.up();
    await tester.pump();
    expect(_protractor(tester).degrees, 30);
    expect(_protractor(tester).arm, 90);
    expect(tester.getRect(find.byType(PageCanvas)), page);
    expect(await strokesOf(db, notebook.id), hasLength(1));
  });

  for (final kind in [PointerDeviceKind.touch, PointerDeviceKind.stylus]) {
    testWidgetsWithDatabase('its arm swings from end to end and the whole of '
        'it turns, by its handles, with a ${kind.name}', (tester, db) async {
      final notebook = await NotebookRepository(db).createNotebook('Geometry');
      await pumpEditor(tester, db, notebook.id);
      await tapTool(tester, 'Protractor');
      final protractor = _protractor(tester);
      final corner = middleOfTool(tester);
      Future<void> swing(Finder handle, int from, int to) async {
        final far = (tester.getCenter(handle) - corner).distance;
        final hand = await tester.startGesture(
          tester.getCenter(handle),
          kind: kind,
        );
        for (var i = 1; i <= 30; i++) {
          await hand.moveTo(corner + _way(from + (to - from) * i / 30, far));
        }
        await hand.up();
        await tester.pump();
      }

      await swing(_armEnd, 90, 30);
      expect(protractor.arm, closeTo(31, 2));
      expect(
        tester.getCenter(_armEnd) - corner,
        within<Offset>(
          distance: 1,
          from: _way(protractor.arm, protractor.radius + 26),
        ),
      );
      // Not past its ends.
      await swing(_armEnd, protractor.arm, -40);
      expect(protractor.arm, 0);
      await swing(_armEnd, 0, 215);
      expect(protractor.arm, 180);
      expect(protractor.degrees, 0);

      final at = tester.getCenter(_turn) - corner;
      final from = (-at.direction * 180 / math.pi).round();
      await swing(_turn, from, from + 60);
      expect(protractor.degrees, closeTo(59, 2));
      expect(protractor.arm, 180);
      expect(middleOfTool(tester), corner);
      expect(find.byType(OptionsCard), findsNothing);
      expect(await strokesOf(db, notebook.id), isEmpty);
    });
  }

  for (final (name, size) in const [
    ('a small phone', Size(360, 640)),
    ('a phone', Size(412, 915)),
    ('a phone on its side', Size(740, 360)),
    ('a tablet', Size(800, 1280)),
    ('a tablet on its side', Size(1280, 800)),
  ]) {
    testWidgetsWithDatabase('it and its cards are all there on $name', (
      tester,
      db,
    ) async {
      final notebook = await NotebookRepository(db).createNotebook('Geometry');
      await pumpEditor(tester, db, notebook.id, size: size);
      await tapTool(tester, 'Protractor');
      final view = viewOfTool(tester);
      bool inside(Rect room, Rect part) => room.expandToInclude(part) == room;
      for (final button in [_armEnd, _turn, _away]) {
        expect(tester.getSize(button), const Size.square(44));
        expect(inside(view, tester.getRect(button)), isTrue);
      }

      final protractor = _protractor(tester);
      final shown = _inCard(find.byType(Material)).first;
      final screen = (Offset.zero & size).deflate(7);
      // From straight up, most angles are to the right of it.
      await tester.tap(_armEnd);
      await tester.pumpAndSettle();
      for (final (choice, degrees) in const [('60°', 60), ('30°', 30)]) {
        await tester.tap(_inCard(find.text(choice)));
        await tester.pumpAndSettle();
        expect(protractor.arm, degrees);
        expect(
          tester.getRect(shown).overlaps(tester.getRect(_armEnd)),
          isFalse,
        );
      }
      await tester.tap(_armEnd);
      await tester.pumpAndSettle();
      expect(find.byType(OptionsCard), findsNothing);
      for (final arm in [30, 150]) {
        protractor.moveArm(arm);
        await tester.pump();
        await tester.tap(_armEnd);
        await tester.pumpAndSettle();
        final card = tester.getRect(shown);
        expect(inside(screen, card), isTrue);
        expect(card.overlaps(tester.getRect(_armEnd)), isFalse);
        expect(find.text('60°').hitTestable(), findsOne);
        // It stays where it is while the arm goes to the other side.
        for (final (choice, degrees) in const [('60°', 60), ('90°', 90)]) {
          await tester.tap(_inCard(find.text(choice)));
          await tester.pumpAndSettle();
          expect(protractor.arm, degrees);
          expect(tester.getRect(shown), card);
        }
        protractor.moveArm(180 - arm);
        await tester.pumpAndSettle();
        expect(tester.getRect(shown), card);
        protractor.moveArm(arm);
        await tester.pumpAndSettle();
        // Its own button closes it.
        await tester.tap(_armEnd);
        await tester.pumpAndSettle();
        expect(find.byType(OptionsCard), findsNothing);
      }
      await tester.tap(_turn);
      await tester.pumpAndSettle();
      expect(inside(screen, tester.getRect(shown)), isTrue);
      expect(tester.getRect(shown).overlaps(tester.getRect(_turn)), isFalse);
      await tester.tap(find.text('180°'));
      await tester.pumpAndSettle();
      expect(protractor.degrees, 180);
    });
  }

  testWidgetsWithDatabase('its cards set every degree, the arm only from 0 to '
      '180', (tester, db) async {
    final handle = tester.ensureSemantics();
    final notebook = await NotebookRepository(db).createNotebook('Geometry');
    await pumpEditor(tester, db, notebook.id);
    await tapTool(tester, 'Protractor');
    final protractor = _protractor(tester);
    await tester.tap(_armEnd);
    await tester.pumpAndSettle();
    expect(_inCard(find.text('90°')), findsNWidgets(2));
    await tester.tap(_inCard(find.byIcon(LucideIcons.plus)));
    await tester.pumpAndSettle();
    expect(protractor.arm, 91);
    expect(
      tester.getSemantics(_armEnd),
      isSemantics(
        tooltip: 'Set the angle',
        value: '91 degrees',
        isButton: true,
        hasTapAction: true,
      ),
    );
    expect(_inCard(find.text('91°')), findsOne);

    await tester.drag(find.byType(StripDial), const Offset(-2000, 0));
    await tester.pumpAndSettle();
    expect(protractor.arm, 180);
    await tester.tap(_inCard(find.byIcon(LucideIcons.plus)));
    await tester.pumpAndSettle();
    expect(protractor.arm, 180);
    final dial = find.semantics.byLabel('Angle');
    SemanticsData said() => dial.evaluate().single.getSemanticsData();
    expect(said().value, '180 degrees');
    tester.semantics.decrease(dial);
    await tester.pump();
    expect(said().value, '179 degrees');
    await tester.drag(find.byType(StripDial), const Offset(2000, 0));
    await tester.pumpAndSettle();
    expect(protractor.arm, 0);
    await tester.tap(_inCard(find.byIcon(LucideIcons.minus)));
    await tester.pumpAndSettle();
    expect(protractor.arm, 0);

    // The other button shows the other card in its place.
    await tester.tap(_turn);
    await tester.pumpAndSettle();
    expect(find.byType(OptionsCard), findsOne);
    await tester.tap(_inCard(find.byIcon(LucideIcons.minus)));
    await tester.pumpAndSettle();
    expect(protractor.degrees, 359);
    expect(protractor.arm, 0);
    await tester.tap(find.text('90°').last);
    await tester.pumpAndSettle();
    expect(protractor.degrees, 90);
    handle.dispose();
  });

  testWidgetsWithDatabase('says how long a line along it is', (
    tester,
    db,
  ) async {
    final notebook = await NotebookRepository(db).createNotebook('Geometry');
    await pumpEditor(tester, db, notebook.id);
    await tapTool(tester, 'Protractor');
    final corner = middleOfTool(tester);
    final centimeter = RulerUnit.pointsPerCentimeter * pointOnScreen(tester);
    final pen = await tester.startGesture(
      corner,
      kind: PointerDeviceKind.stylus,
    );
    await tester.pump();
    expect(drawnAlongWords(tester), isNull);
    await pen.moveTo(corner + Offset(3, -4 * centimeter));
    await tester.pump();
    expect(drawnAlongWords(tester), '4.0 cm');
    await pen.up();
    await tester.pump(const Duration(seconds: 2));
    expect(drawnAlongWords(tester), isNull);

    editorOf(tester)
      ..setTool(EditorTool.shapes)
      ..setShape(ShapeKind.line);
    await tester.pumpAndSettle();
    final finger = await tester.startGesture(
      corner,
      kind: PointerDeviceKind.stylus,
    );
    for (final (far, words) in const [(5.0, '5.0 cm'), (2.5, '2.5 cm')]) {
      await finger.moveTo(corner + Offset(far * centimeter, 6));
      await tester.pump();
      expect(drawnAlongWords(tester), words);
    }
    await finger.up();
    await tester.pumpAndSettle();
    final line = (await strokesOf(db, notebook.id)).last;
    expect(_passed(tester, line).last.dy, closeTo(0, 0.02));
  });

  testWidgetsWithDatabase('one tool is out at a time', (tester, db) async {
    final notebook = await NotebookRepository(db).createNotebook('Geometry');
    await pumpEditor(tester, db, notebook.id);
    await tapTool(tester, 'Protractor');
    await tester.tap(_armEnd);
    await tester.pumpAndSettle();
    expect(find.byType(OptionsCard), findsOne);
    await tapTool(tester, 'Ruler');
    expect(find.byType(ProtractorOverPages), findsNothing);
    expect(find.byType(OptionsCard), findsNothing);
    expect(find.byType(RulerOverPages), findsOne);
    await tapTool(tester, 'Protractor');
    expect(find.byType(RulerOverPages), findsNothing);
    await tester.tap(_away);
    await tester.pumpAndSettle();
    expect(find.byType(ProtractorOverPages), findsNothing);
    // Where it was is a page like any other.
    final middle = tester.getCenter(find.byType(PageCanvas));
    await drawThrough(tester, [middle, middle + const Offset(40, 30)]);
    expect(await strokesOf(db, notebook.id), hasLength(1));
  });
}
