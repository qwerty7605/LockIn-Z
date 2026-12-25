import 'dart:async';
import 'dart:math' show Point;
import 'dart:ui' as ui;
import 'dart:ui' show Offset, Size;

import 'package:drift/native.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/photo_repository.dart';
import 'package:lockin_z/data/repositories/settings_repository.dart';
import 'package:lockin_z/domain/models/page_look.dart';
import 'package:lockin_z/domain/models/photo_corners.dart';
import 'package:lockin_z/ui/straighten/view_models/straighten_view_model.dart';

import '../../helpers/photos.dart';

/// The photo as it's shown: 300 by 200 logical pixels.
const _shown = Size(300, 200);

const _page = PhotoCorners(
  topLeft: Point(0.2, 0.1),
  topRight: Point(0.8, 0.2),
  bottomRight: Point(0.9, 0.9),
  bottomLeft: Point(0.1, 0.8),
);

ui.Image _photo() {
  final recorder = ui.PictureRecorder();
  ui.Canvas(recorder).drawColor(const ui.Color(0xFF000000), ui.BlendMode.src);
  return recorder.endRecording().toImageSync(30, 20);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late AppDatabase db;
  late FakePhotoStraightener straightener;
  late PhotoRepository photos;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    straightener = FakePhotoStraightener(page: _page);
    photos = PhotoRepository(
      SettingsRepository(db),
      picker: FakePhotoPicker(),
      straightener: straightener,
    );
  });
  tearDown(() => db.close());

  Future<StraightenViewModel> open({
    PhotoCorners? corners,
    int turns = 0,
    PageLook look = PageLook.photo,
    bool remembersLook = false,
  }) async {
    final viewModel = StraightenViewModel(
      photos,
      photo: Future.value(_photo()),
      corners: corners,
      turns: turns,
      look: look,
      remembersLook: remembersLook,
    );
    addTearDown(viewModel.dispose);
    await pumpEventQueue();
    return viewModel;
  }

  test('starts from the page it finds', () async {
    final viewModel = await open();

    expect(viewModel.photo, isNotNull);
    expect(viewModel.looking, isFalse);
    expect(viewModel.corners, _page);
    expect(viewModel.otherFound, isNull);

    viewModel.pickWhole();
    expect(viewModel.corners.isWhole, isTrue);
    expect(viewModel.otherFound, _page);

    viewModel.pickFound();
    expect(viewModel.corners, _page);
  });

  test('starts from the whole photo if it finds none', () async {
    straightener.page = null;

    final viewModel = await open();

    expect(viewModel.corners.isWhole, isTrue);
    expect(viewModel.otherFound, isNull);
  });

  test("starts from the corners it's given", () async {
    const given = PhotoCorners(
      topLeft: Point(0, 0),
      topRight: Point(0.5, 0),
      bottomRight: Point(0.5, 1),
      bottomLeft: Point(0, 1),
    );

    expect((await open(corners: given)).corners, given);
  });

  test('drags the corner nearest the finger, along with it', () async {
    final viewModel = await open();
    // The top left corner shows at (60, 20).
    expect(viewModel.cornerAt(const Offset(80, 30), _shown), 0);
    expect(viewModel.cornerAt(const Offset(150, 100), _shown), isNull);

    viewModel.startDrag(const Offset(70, 30), _shown);
    expect(viewModel.dragging, 0);
    viewModel.dragTo(const Offset(40, 40), _shown);

    // By as much as the finger moved.
    expect(viewModel.corners.topLeft.x, closeTo(30 / 300, 1e-9));
    expect(viewModel.corners.topLeft.y, closeTo(30 / 200, 1e-9));
    expect(viewModel.corners.topRight, _page.topRight);

    // Not off the photo.
    viewModel.dragTo(const Offset(-200, -200), _shown);
    expect(viewModel.corners.topLeft, const Point(0.0, 0.0));

    // Nor across the others.
    viewModel.dragTo(const Offset(290, 190), _shown);
    expect(viewModel.corners.topLeft, const Point(0.0, 0.0));

    viewModel.endDrag();
    expect(viewModel.dragging, isNull);
    viewModel.dragTo(const Offset(100, 100), _shown);
    expect(viewModel.corners.topLeft, const Point(0.0, 0.0));
  });

  test('turns the photo, its corners and what it makes', () async {
    final viewModel = await open();
    expect(viewModel.shape, 1.5);

    viewModel.turn();

    expect(viewModel.turns, 1);
    expect(viewModel.shape, closeTo(1 / 1.5, 1e-9));
    expect(viewModel.corners, _page.turned);

    expect(await viewModel.straighten(), FakePhotoStraightener.picture);
    final used = straightener.straightened.single;
    // The top left of the picture is what shows at the top left now.
    expect(used.topLeft.distanceTo(_page.bottomLeft), lessThan(1e-9));
  });

  test('shows the page with the look picked, and makes it so', () async {
    final viewModel = await open();
    expect(viewModel.preview, isNull);
    expect(straightener.previews, isEmpty);

    viewModel.setLook(PageLook.whitePaper);
    await pumpEventQueue();

    expect(viewModel.preview, isNotNull);
    expect(straightener.previews, [(_page, PageLook.whitePaper)]);
    expect(viewModel.picked, (
      corners: _page,
      turns: 0,
      look: PageLook.whitePaper,
    ));
    await viewModel.straighten();
    expect(straightener.looks, [PageLook.whitePaper]);

    // As it is in the photo again.
    viewModel.setLook(PageLook.photo);
    await pumpEventQueue();
    expect(viewModel.preview, isNull);
    expect(straightener.previews, hasLength(1));
  });

  test('shows the photo while a corner is dragged', () async {
    final viewModel = await open(look: PageLook.blackAndWhite);
    expect(viewModel.preview, isNotNull);

    viewModel.startDrag(const Offset(60, 20), _shown);
    expect(viewModel.preview, isNull);
    viewModel.dragTo(const Offset(30, 20), _shown);
    await pumpEventQueue();
    expect(viewModel.preview, isNull);

    viewModel.endDrag();
    await pumpEventQueue();
    expect(viewModel.preview, isNotNull);
    expect(straightener.previews.last.$1.topLeft.x, closeTo(0.1, 1e-9));
  });

  test("drops a look's picture made for something else", () async {
    final viewModel = await open(look: PageLook.whitePaper);
    straightener.previews.clear();

    // Changed again before the first is made.
    viewModel
      ..turn()
      ..turn()
      ..setLook(PageLook.blackAndWhite);
    await pumpEventQueue();

    expect(viewModel.preview, isNotNull);
    final (corners, look) = straightener.previews.last;
    expect(look, PageLook.blackAndWhite);
    expect(
      corners.topLeft.distanceTo(_page.turned.turned.beforeTurning(2).topLeft),
      lessThan(1e-9),
    );
  });

  test('starts with what was picked before on a turned photo', () async {
    final viewModel = await open(
      corners: _page.turned,
      turns: 1,
      look: PageLook.whitePaper,
    );

    expect(viewModel.picked, (
      corners: _page.turned,
      turns: 1,
      look: PageLook.whitePaper,
    ));
    final (corners, _) = straightener.previews.single;
    expect(corners.topLeft.distanceTo(_page.bottomLeft), lessThan(1e-9));
  });

  test('finds the page on a photo that was turned before', () async {
    final viewModel = await open(turns: 1);

    expect(viewModel.corners.topLeft, _page.turned.topLeft);
  });

  test('remembers the look for the next photo, if asked to', () async {
    final first = await open(remembersLook: true);
    expect(first.look, PageLook.photo);
    first.setLook(PageLook.whitePaper);
    // Not before it's used.
    expect((await open(remembersLook: true)).look, PageLook.photo);
    await first.straighten();

    expect((await open(remembersLook: true)).look, PageLook.whitePaper);
    expect((await open()).look, PageLook.photo);
    // Scanning has its own.
    expect(
      (await SettingsRepository(db).pageLooks()).scan,
      PageLook.whitePaper,
    );
    await SettingsRepository(db)
        .setPageLooks(const PageLooks(photo: PageLook.blackAndWhite));
    expect((await open(remembersLook: true)).look, PageLook.blackAndWhite);
  });

  test("the photo stays as it is when a look can't be made", () async {
    final reported = <Object>[];
    final before = FlutterError.onError;
    FlutterError.onError = (details) => reported.add(details.exception);
    addTearDown(() => FlutterError.onError = before);
    straightener.error = Exception('no memory');

    final viewModel = await open(look: PageLook.whitePaper);

    expect(viewModel.preview, isNull);
    expect(reported, hasLength(1));
    // It's tried again with the next change.
    straightener.error = null;
    viewModel.turn();
    await pumpEventQueue();
    expect(viewModel.preview, isNotNull);
  });

  test('keeps corners placed while it was still looking', () async {
    final finding = Completer<PhotoCorners?>();
    final viewModel = StraightenViewModel(
      PhotoRepository(
        SettingsRepository(db),
        picker: FakePhotoPicker(),
        straightener: _SlowFinder(finding.future),
      ),
      photo: Future.value(_photo()),
    );
    addTearDown(viewModel.dispose);
    await pumpEventQueue();
    expect(viewModel.looking, isTrue);

    viewModel
      ..startDrag(Offset.zero, _shown)
      ..dragTo(const Offset(30, 20), _shown)
      ..endDrag();
    finding.complete(_page);
    await pumpEventQueue();

    expect(viewModel.looking, isFalse);
    expect(viewModel.corners.topLeft.x, closeTo(0.1, 1e-9));
    expect(viewModel.otherFound, _page);
  });

  test("says when the photo can't be read or straightened", () async {
    final reported = <Object>[];
    final before = FlutterError.onError;
    FlutterError.onError = (details) => reported.add(details.exception);
    addTearDown(() => FlutterError.onError = before);

    final broken = StraightenViewModel(
      photos,
      photo: Future.error(Exception('gone')),
    );
    addTearDown(broken.dispose);
    await pumpEventQueue();
    expect(broken.failed, isTrue);
    expect(await broken.straighten(), isNull);

    final viewModel = await open();
    straightener.error = Exception('no memory');
    expect(await viewModel.straighten(), isNull);
    expect(viewModel.working, isFalse);
    expect(reported, hasLength(2));
  });

  test('closing while it works does no harm', () async {
    final viewModel = StraightenViewModel(
      photos,
      photo: Future.value(_photo()),
    );
    await pumpEventQueue();

    final straightening = viewModel.straighten();
    viewModel.dispose();

    expect(await straightening, isNull);
  });
}

/// Finds a page when the test says so.
class _SlowFinder extends FakePhotoStraightener {
  _SlowFinder(this.found);

  final Future<PhotoCorners?> found;

  @override
  Future<PhotoCorners?> findPage(ui.Image photo) => found;
}
