import 'dart:async';
import 'dart:convert';
import 'dart:math' show Point;
import 'dart:ui' as ui;

import 'package:drift/native.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/notebook_repository.dart';
import 'package:lockin_z/data/repositories/photo_repository.dart';
import 'package:lockin_z/data/repositories/scan_repository.dart';
import 'package:lockin_z/data/repositories/settings_repository.dart';
import 'package:lockin_z/domain/models/library.dart';
import 'package:lockin_z/domain/models/page_look.dart';
import 'package:lockin_z/domain/models/photo_corners.dart';
import 'package:lockin_z/domain/models/scan.dart';
import 'package:lockin_z/ui/scan/view_models/scan_view_model.dart';

import '../../helpers/hostile_notebook.dart';
import '../../helpers/images.dart';
import '../../helpers/photos.dart';

const _page = PhotoCorners(
  topLeft: Point(0.1, 0.2),
  topRight: Point(0.9, 0.1),
  bottomRight: Point(0.8, 0.9),
  bottomLeft: Point(0.2, 0.8),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late AppDatabase db;
  late SettingsRepository settings;
  late NotebookRepository notebooks;
  late FakePhotoPicker picker;
  late _Straightener straightener;
  late MemoryScanStore store;
  late ScanRepository scans;
  late List<Object> reported;

  ScanRepository start() => ScanRepository(
    PhotoRepository(
      settings,
      picker: picker,
      decoder: FakePictureDecoder(),
      straightener: straightener,
    ),
    settings,
    picker: picker,
    store: store,
    decoder: FakePictureDecoder(),
    lostPhotoPause: Duration.zero,
  );

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    settings = SettingsRepository(db);
    notebooks = NotebookRepository(db);
    picker = FakePhotoPicker();
    straightener = _Straightener();
    store = MemoryScanStore();
    scans = start();
    reported = [];
    final before = FlutterError.onError;
    FlutterError.onError = (details) => reported.add(details.exception);
    addTearDown(() => FlutterError.onError = before);
  });
  tearDown(() => db.close());

  Future<ScanViewModel> open() async {
    final viewModel = ScanViewModel(
      scanRepository: scans,
      notebookRepository: notebooks,
      settingsRepository: settings,
    );
    await pumpEventQueue();
    return viewModel;
  }

  test('opens the camera again and again, and makes the pages', () async {
    await scans.start(notebookId: 'notes');
    final viewModel = await open();
    addTearDown(viewModel.dispose);
    expect(viewModel.isLoading, isFalse);
    expect(viewModel.pages, isEmpty);
    expect(viewModel.isNewNotebook, isFalse);

    final readyWhileOpen = <int>[];
    picker
      ..photos = ['one.jpg', 'two.jpg', 'three.jpg']
      ..whileOpen = () async {
        await pumpEventQueue();
        expect(viewModel.isTaking, isTrue);
        readyWhileOpen.add(viewModel.readyPages);
      };
    expect(await viewModel.takePhotos(), isTrue);
    await pumpEventQueue();

    // Each is made while the next is taken.
    expect(readyWhileOpen, [0, 1, 2, 3]);
    expect(viewModel.isTaking, isFalse);
    expect(viewModel.pages, hasLength(3));
    expect(viewModel.readyPages, 3);
    expect(straightener.atOnce, 1);

    expect(await viewModel.finish(), 'notes');
    expect((await scans.current())!.isFinished, isTrue);
    expect(await notebooks.watchNotebooks().first, isEmpty);
  });

  test('makes a new notebook in the folder it was opened from', () async {
    final folder = hostileId(9);
    await settings.setLibrary(
      const Library().withFolder(
        Folder(id: folder, name: 'Biology', createdAt: DateTime.utc(2026)),
      ),
    );
    await scans.start(folderId: folder);
    final viewModel = await open();
    addTearDown(viewModel.dispose);
    expect(viewModel.isNewNotebook, isTrue);
    picker.chosen = ['a.jpg', 'b.jpg'];
    await viewModel.choosePictures();

    final notebookId = await viewModel.finish(name: 'Handout');

    final notebook = (await notebooks.watchNotebooks().first).single;
    expect(notebook.id, notebookId);
    expect(notebook.title, 'Handout');
    expect((await settings.library()).folderOf(notebook.id), folder);
    final scan = (await scans.current())!;
    expect(scan.notebookId, notebookId);
    expect(scan.isNewNotebook, isTrue);
    expect(scan.pages.every((page) => page.pictureId != null), isTrue);
  });

  test('takes in pictures another app shares meanwhile', () async {
    await scans.start(notebookId: 'notes');
    final viewModel = await open();
    picker.chosen = ['a.jpg'];
    await viewModel.choosePictures();
    expect(viewModel.pages, hasLength(1));

    await scans.addShared(['b.jpg', 'c.jpg']);
    await pumpEventQueue();
    expect(viewModel.pages, hasLength(3));
    expect(viewModel.readyPages, 3);
    expect(viewModel.isNewNotebook, isFalse);

    // The screen takes a moment to close. Ones that come meanwhile are kept.
    for (final page in [...viewModel.pages]) {
      await viewModel.remove(page);
    }
    await scans.startWith(['d.jpg']);
    viewModel.dispose();
    await pumpEventQueue();
    expect((await scans.current())!.pages, hasLength(1));
    expect(reported, isEmpty);
  });

  test('waits for the last pictures', () async {
    final viewModel = await open();
    addTearDown(viewModel.dispose);
    final making = Completer<void>();
    straightener.wait = making.future;
    picker.chosen = ['a.jpg', 'b.jpg'];
    await viewModel.choosePictures();
    await pumpEventQueue();
    expect(viewModel.readyPages, 0);
    expect(viewModel.isBeingMade(viewModel.pages.first), isTrue);
    expect(viewModel.isBeingMade(viewModel.pages.last), isFalse);

    final finishing = viewModel.finish(name: 'Notes');
    await pumpEventQueue();
    expect(viewModel.isFinishing, isTrue);
    // Nothing changes under it.
    await viewModel.setLook(PageLook.photo);
    await viewModel.remove(viewModel.pages.first);
    expect(await viewModel.finish(), isNull);
    expect(viewModel.pages, hasLength(2));

    making.complete();
    expect(await finishing, isNotNull);
    expect(viewModel.isFinishing, isFalse);
    expect(viewModel.readyPages, 2);
  });

  test('a page changed as the user finishes is made as picked', () async {
    final viewModel = await open();
    addTearDown(viewModel.dispose);
    picker.chosen = ['a.jpg'];
    await viewModel.choosePictures();
    await pumpEventQueue();
    expect(viewModel.readyPages, 1);

    unawaited(viewModel.setLook(PageLook.blackAndWhite));
    expect(await viewModel.finish(name: 'Notes'), isNotNull);

    expect(straightener.looks.last, PageLook.blackAndWhite);
    final page = (await scans.current())!.pages.single;
    expect(page.look, PageLook.blackAndWhite);
    expect(store.pictures.keys, [page.pictureId]);
  });

  test("doesn't leave out an unreadable photo without telling", () async {
    final viewModel = await open();
    addTearDown(viewModel.dispose);
    final making = Completer<void>();
    straightener
      ..wait = making.future
      ..brokenAt = 2;
    picker.chosen = ['a.jpg', 'b.jpg', 'c.jpg'];
    await viewModel.choosePictures();
    expect(viewModel.goodPages, 3);

    final finishing = viewModel.finish(name: 'Notes');
    making.complete();
    expect(await finishing, isNull);

    expect(viewModel.goodPages, 2);
    expect(viewModel.isUnreadable(viewModel.pages[1]), isTrue);
    expect(reported, hasLength(1));
    expect(await notebooks.watchNotebooks().first, isEmpty);

    // Now the user knows, and goes on without it.
    expect(await viewModel.finish(name: 'Notes'), isNotNull);
    expect((await scans.current())!.pages, hasLength(2));
  });

  test('tries photos again that failed with the camera open', () async {
    final viewModel = await open();
    addTearDown(viewModel.dispose);
    picker
      ..photos = ['a.jpg']
      ..whileOpen = () async {
        if (picker.photos.isEmpty) {
          straightener.error = Exception('no memory');
          await pumpEventQueue();
          expect(viewModel.isUnreadable(viewModel.pages.single), isTrue);
          straightener.error = null;
        }
      };

    await viewModel.takePhotos();
    await pumpEventQueue();

    expect(viewModel.isUnreadable(viewModel.pages.single), isFalse);
    expect(viewModel.readyPages, 1);
  });

  test('stops at the most pages', () async {
    final viewModel = await open();
    addTearDown(viewModel.dispose);
    picker.photos = [for (var i = 0; i < 60; i++) '$i.jpg'];

    await viewModel.takePhotos();

    expect(viewModel.isFull, isTrue);
    expect(viewModel.pages, hasLength(Scan.mostPages));
    expect(picker.photos, hasLength(10));
    await viewModel.takePhotos();
    expect(picker.photos, hasLength(10));
  });

  test('says when the camera or the pictures cannot be opened', () async {
    final viewModel = await open();
    addTearDown(viewModel.dispose);
    picker.error = Exception('no camera');

    expect(await viewModel.takePhotos(), isFalse);
    expect(await viewModel.choosePictures(), isFalse);

    expect(viewModel.isTaking, isFalse);
    expect(viewModel.pages, isEmpty);
    expect(reported, hasLength(2));
  });

  test('goes on with pages from before the app was closed', () async {
    var viewModel = await open();
    picker.chosen = ['a.jpg', 'b.jpg'];
    await viewModel.choosePictures();
    await pumpEventQueue();
    viewModel.dispose();
    store.list = jsonEncode(
      (await scans.current())!.copyWith(isTaking: true).toJson(),
    );
    store.pictures.clear();
    scans = start();
    picker
      ..lostOnes = ['c.jpg']
      ..looksUntilLost = 4;

    viewModel = await open();
    addTearDown(viewModel.dispose);
    await pumpEventQueue();

    expect(viewModel.isTaking, isFalse);
    expect(viewModel.pages, hasLength(3));
    expect(viewModel.readyPages, 3);
  });

  test('deletes everything once closed without pages', () async {
    final viewModel = await open();
    picker.chosen = ['a.jpg'];
    await viewModel.choosePictures();
    await viewModel.remove(viewModel.pages.single);

    viewModel.dispose();
    await pumpEventQueue();

    expect(await scans.current(), isNull);
    expect(store.list, isNull);
    expect(store.cleared, 1);
  });

  test('keeps the pages if it closes some other way', () async {
    final viewModel = await open();
    picker.chosen = ['a.jpg'];
    await viewModel.choosePictures();

    viewModel.dispose();
    await pumpEventQueue();

    expect((await scans.current())!.pages, hasLength(1));
    expect(store.cleared, 0);
  });

  test('nothing changes any more once it is closed', () async {
    final viewModel = await open();
    picker.chosen = ['a.jpg', 'b.jpg'];
    await viewModel.choosePictures();
    final page = viewModel.pages.first;
    await viewModel.remove(page);
    viewModel.dispose();

    // The message to undo it may still show.
    await viewModel.putBack(page, 0);

    expect((await scans.current())!.pages, hasLength(1));
  });

  test('closing while it works does no harm', () async {
    final viewModel = await open();
    final making = Completer<void>();
    straightener.wait = making.future;
    picker.chosen = ['a.jpg'];
    await viewModel.choosePictures();
    final finishing = viewModel.finish(name: 'Notes');

    viewModel.dispose();
    making.complete();

    expect(await finishing, isNull);
    expect(await notebooks.watchNotebooks().first, isEmpty);
    expect((await scans.current())!.isFinished, isFalse);
  });
}

/// Finds [_page] in every photo, and makes pictures when the test says so.
class _Straightener extends FakePhotoStraightener {
  _Straightener() : super(page: _page);

  /// Which photo, from 1, can't be straightened.
  int? brokenAt;
  int _count = 0;
  int _now = 0;

  /// The most made at the same time.
  int atOnce = 0;

  @override
  Future<Uint8List> straighten(
    ui.Image photo,
    PhotoCorners corners, {
    PageLook look = PageLook.photo,
  }) async {
    _now++;
    if (_now > atOnce) atOnce = _now;
    try {
      await wait;
      if (++_count == brokenAt) throw Exception('broken');
      return await super.straighten(photo, corners, look: look);
    } finally {
      _now--;
    }
  }
}
