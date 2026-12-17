import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/domain/models/page_image.dart';
import 'package:lockin_z/ui/crop/widgets/crop_screen.dart';
import 'package:material_ui/material_ui.dart';

ui.Image _picture(int width, int height) {
  final recorder = ui.PictureRecorder();
  ui.Canvas(recorder).drawColor(const ui.Color(0xFF3366CC), ui.BlendMode.src);
  return recorder.endRecording().toImageSync(width, height);
}

/// Opens the crop screen from a button, and gives what it returns.
Future<ValueGetter<(bool, ImageCrop?)>> _openCrop(
  WidgetTester tester, {
  ImageCrop crop = ImageCrop.whole,
  Future<ui.Image> Function()? picture,
}) async {
  var closed = false;
  ImageCrop? picked;
  final shown = _picture(200, 100);
  addTearDown(shown.dispose);
  await tester.pumpWidget(
    MaterialApp(
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () async {
            picked = await showCropScreen(
              context,
              crop: crop,
              loadPicture: picture ?? () => Future.value(shown.clone()),
            );
            closed = true;
          },
          child: const Text('Open'),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Open'));
  await tester.pumpAndSettle();
  return () => (closed, picked);
}

/// Where the picture shows on screen.
Rect _shown(WidgetTester tester) {
  final paint = find.byWidgetPredicate(
    (widget) => widget is CustomPaint && widget.painter is CropPainter,
  );
  final painter = tester.widget<CustomPaint>(paint).painter! as CropPainter;
  return painter.shown.shift(tester.getTopLeft(paint));
}

CropPainter _painter(WidgetTester tester) =>
    tester
            .widget<CustomPaint>(
              find.byWidgetPredicate(
                (widget) =>
                    widget is CustomPaint && widget.painter is CropPainter,
              ),
            )
            .painter!
        as CropPainter;

void main() {
  testWidgets('drags the frame and gives the part picked', (tester) async {
    final result = await _openCrop(tester);
    final shown = _shown(tester);
    expect(shown.width / shown.height, closeTo(2, 1e-9));

    await tester.dragFrom(
      shown.topLeft,
      Offset(shown.width / 4, shown.height / 2),
    );
    await tester.pumpAndSettle();
    expect(_painter(tester).crop, const ImageCrop(0.25, 0.5, 1, 1));

    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();

    expect(result(), (true, const ImageCrop(0.25, 0.5, 1, 1)));
  });

  testWidgets('goes back to the whole picture, or cancels', (tester) async {
    final result = await _openCrop(
      tester,
      crop: const ImageCrop(0.5, 0, 1, 0.5),
    );

    await tester.tap(find.text('Reset'));
    await tester.pumpAndSettle();
    expect(_painter(tester).crop, ImageCrop.whole);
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

  testWidgets("says when the picture can't be opened", (tester) async {
    await _openCrop(tester, picture: () => Future.error(Exception('gone')));

    expect(tester.takeException(), isException);
    expect(find.text("Couldn't open the picture."), findsOneWidget);
    expect(
      tester
          .widget<TextButton>(find.widgetWithText(TextButton, 'Done'))
          .onPressed,
      isNull,
    );
  });
}
