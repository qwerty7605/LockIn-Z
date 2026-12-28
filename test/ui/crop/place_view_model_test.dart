import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/repositories/small_picture_repository.dart';
import 'package:lockin_z/domain/models/picture_place.dart';
import 'package:lockin_z/ui/crop/view_models/place_view_model.dart';

ui.Image _picture(int width, int height) {
  final recorder = ui.PictureRecorder();
  ui.Canvas(recorder).drawColor(const ui.Color(0xFF3366CC), ui.BlendMode.src);
  return recorder.endRecording().toImageSync(width, height);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const frame = ui.Size(100, 100);

  Future<PlaceViewModel> open({
    PicturePlace place = PicturePlace.middle,
  }) async {
    final viewModel = PlaceViewModel(
      place: place,
      picture: Future.value(_picture(300, 200)),
    );
    addTearDown(viewModel.dispose);
    await Future<void>.delayed(Duration.zero);
    expect(viewModel.picture, isNotNull);
    return viewModel;
  }

  test('a drag goes on from where the picture was when it started', () async {
    final viewModel = await open();
    viewModel.startMove(const ui.Offset(50, 50));
    for (final x in [55.0, 65.0, 60.0]) {
      viewModel.moveTo(ui.Offset(x, 50), frame);
    }
    // Ten to the right of the middle, however it went there.
    expect(viewModel.place.x, closeTo(-0.4, 1e-9));
    expect(viewModel.place.zoom, 1);

    viewModel.startMove(ui.Offset.zero);
    viewModel.moveTo(const ui.Offset(5, 0), frame);
    expect(viewModel.place.x, closeTo(-0.6, 1e-9));
  });

  test('a pinch goes by how far the fingers were apart', () async {
    final viewModel = await open(place: const PicturePlace(zoom: 1.5));
    viewModel.startMove(const ui.Offset(50, 50));
    viewModel.moveTo(const ui.Offset(50, 50), frame, scale: 1.2);
    viewModel.moveTo(const ui.Offset(50, 50), frame, scale: 1.6);
    expect(viewModel.place.zoom, closeTo(2.4, 1e-9));
    expect(viewModel.place.x, closeTo(0, 1e-9));
  });

  test('the slider zooms around the middle, and Reset takes it back', () async {
    final viewModel = await open();
    var changes = 0;
    viewModel.addListener(() => changes++);
    expect(viewModel.canReset, isFalse);
    viewModel.zoomTo(2, frame);
    expect(viewModel.place, const PicturePlace(zoom: 2));
    expect(viewModel.canReset, isTrue);
    viewModel.zoomTo(2, frame);
    expect(changes, 1);
    viewModel.reset();
    expect(viewModel.place, PicturePlace.middle);
  });

  test('steps for people who cannot drag', () async {
    final viewModel = await open();
    viewModel.nudge(const ui.Offset(-1, 0), frame);
    // A tenth of the frame, of the 50 there are.
    expect(viewModel.place.x, closeTo(0.4, 1e-9));
    for (var i = 0; i < 9; i++) {
      viewModel.nudge(const ui.Offset(-1, 0), frame);
    }
    expect(viewModel.place.x, 1);
  });

  test('all of it shows, and then the part from before again', () async {
    const place = PicturePlace(x: 0.5, zoom: 2);
    final viewModel = await open(place: place);
    viewModel.whole = true;
    expect(viewModel.place.whole, isTrue);
    viewModel.startMove(ui.Offset.zero);
    viewModel.moveTo(const ui.Offset(40, 40), frame, scale: 2);
    viewModel.whole = false;
    expect(viewModel.place, place);
  });

  test('nothing moves while the picture opens', () async {
    final picture = Completer<ui.Image>();
    final viewModel = PlaceViewModel(
      place: PicturePlace.middle,
      picture: picture.future,
    );
    viewModel.zoomTo(2, frame);
    viewModel.startMove(ui.Offset.zero);
    viewModel.moveTo(const ui.Offset(40, 40), frame);
    expect(viewModel.place, PicturePlace.middle);
    // Closed before it opened: it isn't left open.
    viewModel.dispose();
    final image = _picture(10, 10);
    picture.complete(image);
    await Future<void>.delayed(Duration.zero);
    expect(image.debugDisposed, isTrue);
  });

  test("a file that isn't a picture is nothing to report", () async {
    final viewModel = PlaceViewModel(
      place: PicturePlace.middle,
      picture: Future.error(const NotAPictureException()),
    );
    addTearDown(viewModel.dispose);
    await Future<void>.delayed(Duration.zero);
    expect(viewModel.failed, isTrue);
    expect(viewModel.picture, isNull);
  });
}
