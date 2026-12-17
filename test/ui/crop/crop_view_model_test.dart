import 'dart:async';
import 'dart:ui' as ui;
import 'dart:ui' show Offset, Size;

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/domain/models/page_image.dart';
import 'package:lockin_z/ui/crop/view_models/crop_view_model.dart';

/// The picture as it's shown: 200 by 100 logical pixels.
const _shown = Size(200, 100);

CropViewModel _cropping(ImageCrop crop) =>
    CropViewModel(crop: crop, picture: Completer<ui.Image>().future);

ui.Image _picture() {
  final recorder = ui.PictureRecorder();
  ui.Canvas(recorder).drawColor(const ui.Color(0xFF000000), ui.BlendMode.src);
  return recorder.endRecording().toImageSync(8, 4);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('takes the corner, side or inside nearest the touch', () {
    // The frame shows from (50, 20) to (150, 80).
    final viewModel = _cropping(const ImageCrop(0.25, 0.2, 0.75, 0.8));

    expect(
      viewModel.handleAt(const Offset(45, 15), _shown),
      CropHandle.topLeft,
    );
    expect(
      viewModel.handleAt(const Offset(150, 81), _shown),
      CropHandle.bottomRight,
    );
    expect(viewModel.handleAt(const Offset(100, 25), _shown), CropHandle.top);
    expect(viewModel.handleAt(const Offset(140, 50), _shown), CropHandle.right);
    expect(
      viewModel.handleAt(const Offset(100, 50), _shown),
      CropHandle.inside,
    );
    expect(viewModel.handleAt(const Offset(5, 50), _shown), isNull);
  });

  test('drags corners and sides, keeping the frame on the picture', () {
    final viewModel = _cropping(ImageCrop.whole);

    viewModel.startDrag(Offset.zero, _shown);
    expect(viewModel.dragging, CropHandle.topLeft);
    viewModel.dragTo(const Offset(50, 25), _shown);
    expect(viewModel.crop, const ImageCrop(0.25, 0.25, 1, 1));
    // It stops at the picture's edge.
    viewModel.dragTo(const Offset(-40, -10), _shown);
    expect(viewModel.crop, ImageCrop.whole);
    viewModel.endDrag();
    expect(viewModel.dragging, isNull);

    viewModel.startDrag(const Offset(200, 50), _shown);
    expect(viewModel.dragging, CropHandle.right);
    viewModel.dragTo(const Offset(100, 90), _shown);
    expect(viewModel.crop, const ImageCrop(0, 0, 0.5, 1));
    // And keeps some of the picture.
    viewModel.dragTo(const Offset(-500, 50), _shown);
    expect(viewModel.crop.right, closeTo(CropViewModel.minShare, 1e-9));
  });

  test('moves the frame by dragging inside it, within the picture', () {
    final viewModel = _cropping(const ImageCrop(0.25, 0.25, 0.75, 0.75));

    viewModel.startDrag(const Offset(100, 50), _shown);
    expect(viewModel.dragging, CropHandle.inside);
    viewModel.dragTo(const Offset(150, 25), _shown);
    expect(viewModel.crop, const ImageCrop(0.5, 0, 1, 0.5));
    viewModel.dragTo(const Offset(400, -100), _shown);
    expect(viewModel.crop, const ImageCrop(0.5, 0, 1, 0.5));
  });

  test('a drag starting off the frame moves nothing', () {
    final viewModel = _cropping(const ImageCrop(0.25, 0.25, 0.75, 0.75))
      ..startDrag(const Offset(5, 50), _shown)
      ..dragTo(const Offset(100, 50), _shown);

    expect(viewModel.crop, const ImageCrop(0.25, 0.25, 0.75, 0.75));
  });

  test('goes back to the whole picture', () {
    final viewModel = _cropping(const ImageCrop(0.5, 0, 1, 0.5))..reset();

    expect(viewModel.crop.isWhole, isTrue);
  });

  test('shows the picture once it loads, and lets it go after', () async {
    final picture = _picture();
    final viewModel = CropViewModel(
      crop: ImageCrop.whole,
      picture: Future.value(picture),
    );
    expect(viewModel.picture, isNull);

    await Future<void>.delayed(Duration.zero);
    expect(viewModel.picture, same(picture));

    viewModel.dispose();
    expect(picture.debugDisposed, isTrue);
  });

  test("says when the picture can't be read", () async {
    final errors = <FlutterErrorDetails>[];
    final onError = FlutterError.onError;
    FlutterError.onError = errors.add;
    addTearDown(() => FlutterError.onError = onError);

    final viewModel = CropViewModel(
      crop: ImageCrop.whole,
      picture: Future.error(Exception('gone')),
    );
    await Future<void>.delayed(Duration.zero);

    expect(viewModel.failed, isTrue);
    expect(viewModel.picture, isNull);
    expect(errors, hasLength(1));
  });
}
