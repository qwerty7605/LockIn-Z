import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/domain/models/picture_place.dart';
import 'package:lockin_z/ui/crop/widgets/place_screen.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/fonts.dart';

ui.Image _picture(int width, int height) {
  final recorder = ui.PictureRecorder();
  ui.Canvas(recorder).drawColor(const ui.Color(0xFF3366CC), ui.BlendMode.src);
  return recorder.endRecording().toImageSync(width, height);
}

const _choices = (fill: 'Fill the cover', whole: 'Whole photo');
const _frame = Key('frame');

/// Opens the page from a button, with a photo on its side in a square, and
/// gives what it returns.
Future<ValueGetter<(bool, PicturePlace?)>> _open(
  WidgetTester tester, {
  PicturePlace place = PicturePlace.middle,
  Size shape = const Size(1, 1),
  Future<ui.Image> Function()? picture,
  ({String fill, String whole})? choices = _choices,
  bool settles = true,
}) async {
  var closed = false;
  PicturePlace? picked;
  final shown = _picture(300, 200);
  addTearDown(shown.dispose);
  await tester.pumpWidget(
    MaterialApp(
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () async {
            picked = await showPlaceScreen(
              context,
              title: 'Cover photo',
              place: place,
              shape: shape,
              loadPicture: picture ?? () => Future.value(shown.clone()),
              frame: (context, place) => const SizedBox.expand(key: _frame),
              choices: choices,
            );
            closed = true;
          },
          child: const Text('Open'),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Open'));
  if (settles) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
  }
  return () => (closed, picked);
}

/// Where the whole picture is on the screen, faint around the frame.
Rect _around(WidgetTester tester) {
  final paint = find.byWidgetPredicate(
    (widget) => widget is CustomPaint && widget.painter is PlacePainter,
  );
  final painter = tester.widget<CustomPaint>(paint).painter! as PlacePainter;
  return painter.at.shift(tester.getTopLeft(paint));
}

void main() {
  setUpAll(loadRealFonts);

  testWidgets('drags the photo under the frame, and gives where it is', (
    tester,
  ) async {
    final result = await _open(tester);
    final frame = tester.getRect(find.byKey(_frame));
    expect(frame.width, closeTo(frame.height, 0.01));
    expect(_around(tester).height, closeTo(frame.height, 0.01));
    expect(_around(tester).width, closeTo(frame.width * 1.5, 0.01));
    expect(_around(tester).center.dx, closeTo(frame.center.dx, 0.01));

    // The finger can start beside the frame too.
    await tester.dragFrom(
      frame.centerLeft - const Offset(20, 0),
      Offset(frame.width, 0),
      touchSlopX: 0,
    );
    await tester.pumpAndSettle();
    expect(_around(tester).left, closeTo(frame.left, 0.01));
    expect(tester.getRect(find.byKey(_frame)), frame);
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(result(), (true, const PicturePlace(x: -1)));
  });

  testWidgets('two fingers bring it closer', (tester) async {
    final result = await _open(tester);
    final middle = tester.getCenter(find.byKey(_frame));
    final one = await tester.startGesture(middle - const Offset(40, 0));
    final two = await tester.startGesture(middle + const Offset(40, 0));
    await one.moveBy(const Offset(-20, 0));
    await two.moveBy(const Offset(20, 0));
    await one.moveBy(const Offset(-20, 0));
    await two.moveBy(const Offset(20, 0));
    await one.up();
    await two.up();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    final (closed, place) = result();
    expect(closed, isTrue);
    expect(place!.zoom, inInclusiveRange(1.3, 2.1));
    expect(place.x.abs(), lessThan(0.15));
  });

  testWidgets('Cancel leaves it as it was, and Reset puts it in the middle', (
    tester,
  ) async {
    final result = await _open(tester, place: const PicturePlace(zoom: 2));
    final slider = find.byType(Slider);
    expect(tester.widget<Slider>(slider).value, 2);
    await tester.tap(find.text('Reset'));
    await tester.pumpAndSettle();
    expect(tester.widget<Slider>(slider).value, 1);
    expect(
      tester
          .widget<TextButton>(find.widgetWithText(TextButton, 'Reset'))
          .onPressed,
      isNull,
    );
    await tester.tap(find.byTooltip('Cancel'));
    await tester.pumpAndSettle();
    expect(result(), (true, null));
  });

  testWidgets('nothing on the page moves when the whole photo shows', (
    tester,
  ) async {
    final result = await _open(tester);
    List<Rect> all() => [
      for (final each in [
        find.byKey(_frame),
        find.byType(Slider),
        find.text(_choices.whole),
        find.text('Drag to move. Pinch or slide to zoom.'),
      ])
        tester.getRect(each),
    ];
    final before = all();
    expect(find.semantics.byLabel(RegExp('Drag to move')), findsOneWidget);
    await tester.tap(find.text(_choices.whole));
    await tester.pumpAndSettle();
    expect(all(), before);
    expect(tester.widget<Slider>(find.byType(Slider)).onChanged, isNull);
    // A screen reader doesn't say it can be dragged either.
    expect(find.semantics.byLabel(RegExp('Drag to move')), findsNothing);
    // All of it is in the frame.
    final frame = tester.getRect(find.byKey(_frame));
    expect(_around(tester).width, closeTo(frame.width, 0.01));
    expect(_around(tester).center.dy, closeTo(frame.center.dy, 0.01));
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(result().$2, const PicturePlace(whole: true));
  });

  for (final (name, size) in const [
    ('a phone', Size(360, 780)),
    ('a small phone on its side', Size(640, 360)),
    ('a tablet', Size(800, 1280)),
    ('a tablet on its side', Size(1280, 800)),
  ]) {
    testWidgets('fits $name, with room around the frame', (tester) async {
      tester.view
        ..physicalSize = size
        ..padding = const FakeViewPadding(top: 32, bottom: 24)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      for (final words in [1.0, 2.0]) {
        tester.platformDispatcher.textScaleFactorTestValue = words;
        for (final shape in const [Size(15, 16), Size(1080, 2400)]) {
          await _open(tester, shape: shape);
          final frame = tester.getRect(find.byKey(_frame));
          expect(frame.width / frame.height, closeTo(shape.aspectRatio, 0.01));
          final stage = tester.getRect(
            find.byWidgetPredicate(
              (each) => each is CustomPaint && each.painter is PlacePainter,
            ),
          );
          expect(frame.center.dx, closeTo(stage.center.dx, 0.01));
          expect(frame.left - stage.left, greaterThanOrEqualTo(31.9));
          expect(frame.top - stage.top, greaterThanOrEqualTo(31.9));
          expect(frame.shortestSide, greaterThan(40), reason: '$words $shape');
          // All of the title shows, big enough to read.
          final title = tester.getRect(find.text('Cover photo'));
          final reset = find.widgetWithText(TextButton, 'Reset');
          expect(title.right, lessThanOrEqualTo(tester.getRect(reset).left));
          expect(title.height, greaterThan(20), reason: '$words $shape');
          await tester.pumpWidget(const SizedBox());
        }
      }
    });
  }

  testWidgets('can be used without seeing or dragging', (tester) async {
    final semantics = tester.ensureSemantics();
    final result = await _open(tester);
    final photo = tester.getSemantics(
      find.bySemanticsLabel('The photo in its frame'),
    );
    final left = CustomSemanticsAction.getIdentifier(
      const CustomSemanticsAction(label: 'Move left'),
    );
    expect(photo.getSemanticsData().customSemanticsActionIds, contains(left));
    tester.binding.performSemanticsAction(
      SemanticsActionEvent(
        type: SemanticsAction.customAction,
        nodeId: photo.id,
        viewId: tester.view.viewId,
        arguments: left,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Zoom'), findsOneWidget);
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(result().$2!.x, greaterThan(0));
    semantics.dispose();
  });

  testWidgets('waits for the picture, and says when it cannot open', (
    tester,
  ) async {
    final picture = Completer<ui.Image>();
    final result = await _open(
      tester,
      picture: () => picture.future,
      settles: false,
    );
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(
      tester
          .widget<TextButton>(find.widgetWithText(TextButton, 'Done'))
          .onPressed,
      isNull,
    );
    picture.completeError(StateError('gone'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isStateError);
    expect(find.text("Couldn't open the picture."), findsOneWidget);
    await tester.tap(find.byTooltip('Cancel'));
    await tester.pumpAndSettle();
    expect(result(), (true, null));
  });
}
