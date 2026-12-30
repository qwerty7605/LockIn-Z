import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/semantics.dart' show SemanticsData;
import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/repositories/notebook_repository.dart';
import 'package:lockin_z/domain/models/ruler_unit.dart';
import 'package:lockin_z/domain/models/stroke.dart';
import 'package:lockin_z/domain/models/tool_preferences.dart';
import 'package:lockin_z/ui/editor/ink/compass_on_page.dart';
import 'package:lockin_z/ui/editor/view_models/compass_view_model.dart';
import 'package:lockin_z/ui/editor/widgets/compass.dart';
import 'package:lockin_z/ui/editor/widgets/options_card.dart';
import 'package:lockin_z/ui/editor/widgets/page_canvas.dart';
import 'package:lockin_z/ui/editor/widgets/strip_dial.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/database.dart';
import '../../helpers/drawing_tools.dart';
import '../../helpers/editor.dart';
import '../../helpers/phone_region.dart';

final _open = find.byTooltip('Set the radius');
final _away = find.byTooltip('Put the compass away');

CompassViewModel _compass(WidgetTester tester) => toolOut(tester);

Finder _inCard(Finder what) =>
    find.descendant(of: find.byType(OptionsCard), matching: what);

Offset _way(num degrees, double far) =>
    Offset.fromDirection(degrees * math.pi / 180, far);

/// How far its circle is from its needle, on the screen.
double _onScreen(WidgetTester tester) =>
    _compass(tester).radius * pointOnScreen(tester);

/// Shaky, round the needle, clockwise [from] one direction [to] another.
List<Offset> _round(WidgetTester tester, int from, int to) => [
  for (var i = 0; i <= 40; i++)
    middleOfTool(tester) +
        _way(
          from + (to - from) * i / 40,
          _onScreen(tester) + (i.isOdd ? 6 : -6),
        ),
];

/// How far every point of [stroke] is from the needle, in page points.
List<double> _far(WidgetTester tester, Stroke stroke) {
  final needle = (toolOnPage(tester) as CompassOnPage).place.middle;
  return [
    for (final point in stroke.points)
      (Offset(point.x, point.y) - needle).distance,
  ];
}

void main() {
  testWidgetsWithDatabase('a line near its circle is right on it and says how '
      'far round it goes', (tester, db) async {
    final notebook = await NotebookRepository(db).createNotebook('Geometry');
    await pumpEditor(tester, db, notebook.id);
    await tapTool(tester, 'Compass');
    final compass = _compass(tester);
    expect(compass.radius, closeTo(3 * RulerUnit.pointsPerCentimeter, 0.001));
    for (final (to, words) in const [
      (120, '120°'),
      (-200, '200°'),
      (360, '360°'),
      (420, '360°'),
    ]) {
      final places = _round(tester, 0, to);
      final pen = await tester.startGesture(
        places.first,
        kind: PointerDeviceKind.stylus,
      );
      for (final place in places.skip(1)) {
        await pen.moveTo(place);
      }
      await tester.pump();
      expect(drawnAlongWords(tester), words);
      await pen.up();
      await tester.pump(const Duration(seconds: 2));
      expect(drawnAlongWords(tester), isNull);
      final stroke = (await strokesOf(db, notebook.id)).last;
      for (final far in _far(tester, stroke)) {
        expect(far, closeTo(compass.radius, 0.02));
      }
      final (first, last) = (stroke.points.first, stroke.points.last);
      if (words == '360°') {
        expect(last.x, closeTo(first.x, 0.02));
        expect(last.y, closeTo(first.y, 0.02));
      }
    }
    expect(await strokesOf(db, notebook.id), hasLength(4));
    editorOf(tester).undo();
    expect(await strokesOf(db, notebook.id), hasLength(3));
  });

  testWidgetsWithDatabase('it is in the way of nothing else', (
    tester,
    db,
  ) async {
    final notebook = await NotebookRepository(db).createNotebook('Geometry');
    await pumpEditor(tester, db, notebook.id);
    await tapTool(tester, 'Compass');
    final viewModel = editorOf(tester);
    final needle = middleOfTool(tester);
    final scale = pointOnScreen(tester);
    // Through its circle from outside, and out of it from inside.
    for (final (from, to) in const [
      (Offset(-150, 20), Offset(120, 20)),
      (Offset(20, 10), Offset(20, 140)),
    ]) {
      await drawThrough(tester, [
        for (var i = 0; i <= 10; i++) needle + Offset.lerp(from, to, i / 10)!,
      ]);
      final points = (await strokesOf(db, notebook.id)).last.points;
      final drawn =
          Offset(points.last.x, points.last.y) -
          Offset(points.first.x, points.first.y);
      expect(drawn * scale, within<Offset>(distance: 0.1, from: to - from));
      expect(drawnAlongWords(tester), isNull);
    }
    // The shapes are for lines and boxes, also on its circle.
    viewModel
      ..setTool(EditorTool.shapes)
      ..setShape(ShapeKind.line);
    await tester.pump();
    final start = needle + Offset(0, _onScreen(tester));
    await drawThrough(tester, [start, start + const Offset(80, 0)]);
    final line = (await strokesOf(db, notebook.id)).last.points;
    expect(line.last.y, closeTo(line.first.y, 0.01));
    expect(viewModel.isGuided, isFalse);
  });

  testWidgetsWithDatabase(
    'its needle moves it, for a finger and for a pen, but '
    'not for the hand by the pen',
    (tester, db) async {
      final notebook = await NotebookRepository(db).createNotebook('Geometry');
      await pumpEditor(tester, db, notebook.id);
      await tapTool(tester, 'Compass');
      final page = tester.getRect(find.byType(PageCanvas));
      for (final (kind, from) in const [
        (PointerDeviceKind.touch, Offset(15, 12)),
        (PointerDeviceKind.stylus, Offset(8, -6)),
      ]) {
        final needle = middleOfTool(tester);
        await drawThrough(tester, [
          needle + from,
          needle + from + const Offset(20, 10),
          needle + from + const Offset(30, 50),
        ], kind: kind);
        expect(middleOfTool(tester), needle + const Offset(30, 50));
      }
      expect(tester.getRect(find.byType(PageCanvas)), page);
      expect(await strokesOf(db, notebook.id), isEmpty);

      // A pen that draws, and the palm that comes down on the needle by it.
      final needle = middleOfTool(tester);
      final pen = await tester.startGesture(
        needle + const Offset(-60, -160),
        kind: PointerDeviceKind.stylus,
        pointer: 5,
      );
      final palm = await tester.startGesture(needle, pointer: 6);
      await palm.moveTo(needle + const Offset(40, 40));
      await pen.moveTo(needle + const Offset(-20, -160));
      await palm.up();
      await pen.up();
      await tester.pump();
      expect(middleOfTool(tester), needle);
      expect(await strokesOf(db, notebook.id), hasLength(1));
    },
  );

  testWidgetsWithDatabase('its button opens it in whole millimeters and swings '
      'its arm', (tester, db) async {
    final notebook = await NotebookRepository(db).createNotebook('Geometry');
    await pumpEditor(tester, db, notebook.id, size: const Size(800, 1280));
    await tapTool(tester, 'Compass');
    final compass = _compass(tester);
    final needle = middleOfTool(tester);
    final centimeter = RulerUnit.pointsPerCentimeter * pointOnScreen(tester);
    expect(find.text('3.0 cm'), findsOne);
    expect(compass.direction, closeTo(-math.pi / 4, 1e-9));
    // Straight out, 2 cm further, though the first few pixels are no drag yet.
    final at = tester.getCenter(_open);
    final out = _way(-45, 1);
    final finger = await tester.startGesture(at);
    await finger.moveBy(out * 7);
    await finger.moveBy(out * (2 * centimeter));
    await tester.pump();
    expect(compass.opening, closeTo(50, 1));
    expect(find.text(compass.unit.lengthOf(compass.radius)), findsOne);
    // And round to under it.
    final far = (tester.getCenter(_open) - needle).distance;
    for (var i = -45; i <= 90; i += 5) {
      await finger.moveTo(needle + _way(i, far));
    }
    await finger.up();
    await tester.pump();
    expect(compass.direction, closeTo(math.pi / 2, 0.15));
    expect(tester.getCenter(_open).dy, greaterThan(needle.dy + 100));
    expect(middleOfTool(tester), needle);

    // Never closed, or wider than any page.
    for (final (by, opening) in const [(-900.0, 3), (4000.0, 200)]) {
      final finger = await tester.startGesture(tester.getCenter(_open));
      await finger.moveBy(Offset(0, by.sign * 7));
      await finger.moveBy(Offset(0, by));
      await finger.up();
      await tester.pump();
      if (by > 0) expect(compass.opening, opening);
      expect(compass.opening, inInclusiveRange(3, 200));
    }
    expect(find.byType(OptionsCard), findsNothing);
    expect(await strokesOf(db, notebook.id), isEmpty);
  });

  for (final (name, size) in const [
    ('a small phone', Size(360, 640)),
    ('a phone', Size(412, 915)),
    ('a phone on its side', Size(740, 360)),
    ('a tablet', Size(800, 1280)),
    ('a tablet on its side', Size(1280, 800)),
  ]) {
    testWidgetsWithDatabase('its buttons and its card are all there on $name, '
        'wherever it is and however big', (tester, db) async {
      final notebook = await NotebookRepository(db).createNotebook('Geometry');
      await pumpEditor(tester, db, notebook.id, size: size);
      await tapTool(tester, 'Compass');
      final compass = _compass(tester);
      final view = viewOfTool(tester);
      bool inside(Rect room, Rect part) => room.expandToInclude(part) == room;
      final screen = (Offset.zero & size).deflate(7);
      for (final (needle, opening, direction) in [
        (view.center, 30, -math.pi / 4),
        (view.topLeft + const Offset(30, 30), 45, math.pi),
        (view.bottomRight - const Offset(30, 30), 45, 0.3),
        (view.center, 200, math.pi / 2),
        (view.center, 3, -math.pi / 2),
      ]) {
        final before = middleOfTool(tester);
        await tester.dragFrom(
          before,
          needle - before,
          touchSlopX: 0,
          touchSlopY: 0,
        );
        compass.open(opening, direction: direction);
        await tester.pump();
        expect(middleOfTool(tester), needle);
        for (final button in [_open, _away]) {
          expect(inside(view, tester.getRect(button)), isTrue);
          expect(tester.getSize(button).height, closeTo(44, 0.01));
          expect(
            Rect.fromCircle(
              center: needle,
              radius: 23,
            ).overlaps(tester.getRect(button)),
            isFalse,
          );
        }
        await tester.tap(_open);
        await tester.pumpAndSettle();
        final card = tester.getRect(_inCard(find.byType(Material)).first);
        expect(inside(screen, card), isTrue, reason: '$needle, $opening');
        expect(card.overlaps(tester.getRect(_open)), isFalse);
        expect(find.text('Inches').hitTestable(), findsOne);
        await tester.tapAt(card.topLeft - const Offset(4, 4));
        await tester.pumpAndSettle();
        expect(find.byType(OptionsCard), findsNothing);
      }
    });
  }

  testWidgetsWithDatabase('its card sets the exact radius, in what the ruler '
      'measures in too', (tester, db) async {
    final handle = tester.ensureSemantics();
    final notebook = await NotebookRepository(db).createNotebook('Geometry');
    await pumpEditor(tester, db, notebook.id);
    await tapTool(tester, 'Compass');
    final compass = _compass(tester);
    await tester.tap(_open);
    await tester.pumpAndSettle();
    final dial = find.semantics.byLabel('Radius');
    SemanticsData said() => dial.evaluate().single.getSemanticsData();
    expect(said().value, '3.0 cm');
    await tester.tap(_inCard(find.byIcon(LucideIcons.plus)));
    await tester.pumpAndSettle();
    expect(compass.opening, 31);
    expect(said().value, '3.1 cm');
    tester.semantics.decrease(dial);
    await tester.pump();
    expect(compass.opening, 30);
    // A dial's mark for each millimeter, to its end.
    await tester.drag(find.byType(StripDial), const Offset(4000, 0));
    await tester.pumpAndSettle();
    expect(compass.opening, 3);
    expect(find.semantics.byLabel('One millimeter less'), findsOne);
    await tester.tap(_inCard(find.byIcon(LucideIcons.minus)));
    await tester.pumpAndSettle();
    expect(compass.opening, 3);
    compass.open(30);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Inches'));
    await tester.pumpAndSettle();
    expect(editorOf(tester).rulerUnit, RulerUnit.inches);
    // As near as a sixteenth of an inch comes.
    expect(compass.opening, 19);
    expect(find.semantics.byLabel('One sixteenth of an inch more'), findsOne);
    await tester.tapAt(viewOfTool(tester).topLeft + const Offset(20, 20));
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byType(CompassOverPages),
        matching: find.text(RulerUnit.inches.lengthOf(compass.radius)),
      ),
      findsOne,
    );
    handle.dispose();
  });

  testWidgetsWithDatabase('starts in inches where people measure in those', (
    tester,
    db,
  ) async {
    final notebook = await NotebookRepository(db).createNotebook('Geometry');
    await pumpEditor(
      tester,
      db,
      notebook.id,
      phoneRegion: FakePhoneRegion(usesInches: true),
    );
    await tapTool(tester, 'Compass');
    expect(_compass(tester).unit, RulerUnit.inches);
    expect(find.text(RulerUnit.inches.lengthOf(90)), findsOne);
  });

  testWidgetsWithDatabase('its circle stays as big on the page when that is '
      'zoomed', (tester, db) async {
    final notebook = await NotebookRepository(db).createNotebook('Geometry');
    await pumpEditor(tester, db, notebook.id);
    await tapTool(tester, 'Compass');
    final before = _onScreen(tester);
    final low = middleOfTool(tester) + const Offset(0, 180);
    final left = await tester.startGesture(low - const Offset(40, 0));
    final right = await tester.startGesture(
      low + const Offset(40, 0),
      pointer: 7,
    );
    for (var i = 1; i <= 12; i++) {
      await left.moveTo(low - Offset(40.0 + i * 4, 0));
      await right.moveTo(low + Offset(40.0 + i * 4, 0));
      await tester.pump();
    }
    await left.up();
    await right.up();
    await tester.pumpAndSettle();
    final radius = _compass(tester).radius;
    expect(radius, closeTo(3 * RulerUnit.pointsPerCentimeter, 0.001));
    expect(_onScreen(tester), greaterThan(before * 1.5));
    await drawThrough(tester, _round(tester, 20, 160));
    final stroke = (await strokesOf(db, notebook.id)).single;
    for (final far in _far(tester, stroke)) {
      expect(far, closeTo(radius, 0.02));
    }
  });
}
