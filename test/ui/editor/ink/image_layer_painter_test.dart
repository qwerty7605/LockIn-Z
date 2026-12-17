import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'dart:ui' show Offset, Rect, Size;

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/domain/models/page_image.dart';
import 'package:lockin_z/ui/editor/ink/image_layer_painter.dart';
import 'package:lockin_z/ui/editor/ink/page_image_frame.dart';
import 'package:lockin_z/ui/editor/ink/selection_painter.dart';
import 'package:lockin_z/ui/editor/ink/selection_transform.dart';
import 'package:lockin_z/ui/editor/view_models/page_pictures.dart';

PageImage _image(String id, String fileId, double x) => PageImage(
  id: id,
  pageId: 'page',
  fileId: fileId,
  x: x,
  y: 20,
  width: 30,
  height: 40,
  addedAt: DateTime.utc(2026, 12, 17),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('draws images, moved ones where the drag puts them, and boxes for '
      'those still loading', () async {
    final recorder = ui.PictureRecorder();
    ui.Canvas(recorder).drawColor(const ui.Color(0xFF000000), ui.BlendMode.src);
    final picture = recorder.endRecording().toImageSync(4, 4);
    addTearDown(picture.dispose);
    final pictures = PagePictures(
      (fileId) => fileId == 'loaded'
          ? Future.value(picture.clone())
          : Completer<ui.Image>().future,
    );
    addTearDown(pictures.dispose);
    pictures['loaded'];
    await Future<void>.delayed(Duration.zero);

    final still = _image('still', 'loaded', 10);
    final moved = _image('moved', 'loaded', 50);
    final loading = _image('loading', 'slow', 90);
    final painter = ImageLayerPainter(
      images: ValueNotifier([still, moved, loading]),
      selection: ValueNotifier(
        InkSelection(const [], images: [moved]).withTransform(
          SelectionTransform.move(moved.frame, const Offset(5, 5)),
        ),
      ),
      pictures: pictures,
      pageWidth: 100,
    );

    expect(
      (ui.Canvas canvas) => painter.paint(canvas, const Size(200, 300)),
      paints
        ..drawImageRect(destination: const Rect.fromLTWH(10, 20, 30, 40))
        ..drawImageRect(destination: const Rect.fromLTWH(55, 25, 30, 40))
        ..rect(rect: const Rect.fromLTWH(90, 20, 30, 40)),
    );
  });

  test('draws only the part of a cropped image that shows', () async {
    final recorder = ui.PictureRecorder();
    ui.Canvas(recorder).drawColor(const ui.Color(0xFF000000), ui.BlendMode.src);
    final picture = recorder.endRecording().toImageSync(40, 20);
    addTearDown(picture.dispose);
    final pictures = PagePictures((_) => Future.value(picture.clone()));
    addTearDown(pictures.dispose);
    pictures['loaded'];
    await Future<void>.delayed(Duration.zero);
    final painter = ImageLayerPainter(
      images: ValueNotifier([
        _image(
          'cropped',
          'loaded',
          10,
        ).copyWith(crop: const ImageCrop(0.25, 0.5, 1, 1)),
      ]),
      selection: ValueNotifier(null),
      pictures: pictures,
      pageWidth: 100,
    );

    expect(
      (ui.Canvas canvas) => painter.paint(canvas, const Size(100, 150)),
      paints..drawImageRect(
        source: const Rect.fromLTRB(10, 10, 40, 20),
        destination: const Rect.fromLTWH(10, 20, 30, 40),
      ),
    );
  });

  test('draws turned images turned about their middle, and turns them '
      'further while the selection turns', () async {
    final recorder = ui.PictureRecorder();
    ui.Canvas(recorder).drawColor(const ui.Color(0xFF000000), ui.BlendMode.src);
    final picture = recorder.endRecording().toImageSync(4, 4);
    addTearDown(picture.dispose);
    final pictures = PagePictures((_) => Future.value(picture.clone()));
    addTearDown(pictures.dispose);
    pictures['loaded'];
    await Future<void>.delayed(Duration.zero);
    final turned = _image('turned', 'loaded', 10).copyWith(rotation: 0.5);
    final turning = _image('turning', 'loaded', 50);
    final painter = ImageLayerPainter(
      images: ValueNotifier([turned, turning]),
      selection: ValueNotifier(
        InkSelection(const [], images: [turning]).withTransform(
          SelectionTransform(
            origin: turning.frame.center,
            rotation: math.pi / 2,
          ),
        ),
      ),
      pictures: pictures,
      pageWidth: 100,
    );

    expect(
      (ui.Canvas canvas) => painter.paint(canvas, const Size(100, 150)),
      paints
        ..translate(x: 25, y: 40)
        ..rotate(angle: 0.5)
        ..drawImageRect(destination: const Rect.fromLTWH(10, 20, 30, 40))
        ..translate(x: 65, y: 40)
        ..rotate(angle: math.pi / 2)
        ..drawImageRect(destination: const Rect.fromLTWH(50, 20, 30, 40)),
    );
  });

  test('crops an image keeping what it still shows in place', () {
    final image = _image('image', 'file', 10);

    final cropped = image.croppedTo(const ImageCrop(0.5, 0.25, 1, 0.75));
    expect(cropped.frame, const Rect.fromLTWH(25, 30, 15, 20));
    expect(cropped.wholeFrame, image.frame);

    // Widening it again shows the rest where it was.
    final widened = cropped.croppedTo(ImageCrop.whole);
    expect(widened.frame, image.frame);
    expect(widened.crop, ImageCrop.whole);
  });
}
