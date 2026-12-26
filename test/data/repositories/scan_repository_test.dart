import 'dart:async';
import 'dart:convert';
import 'dart:math' show Point;

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/photo_repository.dart';
import 'package:lockin_z/data/repositories/scan_repository.dart';
import 'package:lockin_z/data/repositories/settings_repository.dart';
import 'package:lockin_z/domain/models/page_look.dart';
import 'package:lockin_z/domain/models/photo_corners.dart';
import 'package:lockin_z/domain/models/scan.dart';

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
  late AppDatabase db;
  late SettingsRepository settings;
  late FakePhotoPicker picker;
  late FakePhotoStraightener straightener;
  late MemoryScanStore store;
  late ScanRepository scans;

  /// The repository as it is when the app starts, with the same files.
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
    picker = FakePhotoPicker();
    straightener = FakePhotoStraightener(page: _page);
    store = MemoryScanStore();
    scans = start();
  });
  tearDown(() => db.close());

  Future<List<ScannedPage>> pages() async => (await scans.current())!.pages;

  /// What's saved for when the app starts again.
  Scan saved() => Scan.fromJson(jsonDecode(store.list!));

  Future<void> take(int count) async {
    picker.photos = [for (var i = 0; i < count; i++) 'photo $i.jpg'];
    while (await scans.takePhoto()) {}
  }

  test('keeps each photo at once, until the user goes back', () async {
    expect(await scans.current(), isNull);
    await scans.start(notebookId: hostileId(1), afterPageId: hostileId(2));
    // Nothing to go on with yet.
    expect(store.list, isNull);

    final taking = <bool>[];
    picker
      ..photos = ['one.jpg', 'two.jpg']
      ..whileOpen = () async => taking.add(saved().isTaking);
    expect(await scans.takePhoto(), isTrue);
    expect(saved().pages, hasLength(1));
    expect(await scans.takePhoto(), isTrue);
    expect(await scans.takePhoto(), isFalse);

    expect(taking, [true, true, true]);
    final scan = saved();
    expect(scan.isTaking, isFalse);
    expect(scan.notebookId, hostileId(1));
    expect(scan.afterPageId, hostileId(2));
    expect(scan.look, PageLook.whitePaper);
    expect(picker.kept, {
      'one.jpg': 'scan/${scan.pages.first.id}.photo',
      'two.jpg': 'scan/${scan.pages.last.id}.photo',
    });
  });

  test('takes several pictures at once, but no more than fit', () async {
    await scans.start();
    picker.chosen = [for (var i = 0; i < 70; i++) 'IMG_$i.jpg'];

    expect(await scans.choosePhotos(), Scan.mostPages);
    expect(await pages(), hasLength(Scan.mostPages));
    expect(picker.kept.keys.first, 'IMG_0.jpg');

    // Some phones let the user pick more than was asked for.
    await scans.remove((await pages()).last.id);
    picker
      ..givesMore = true
      ..chosen = ['a.jpg', 'b.jpg', 'c.jpg'];
    expect(await scans.choosePhotos(), 1);
    expect(picker.kept.keys.last, 'a.jpg');
    expect(picker.forgotten, ['b.jpg', 'c.jpg']);
  });

  test('starts with pictures another app shared, and takes more', () async {
    final shared = <void>[];
    final listening = scans.photosShared.listen(shared.add);
    addTearDown(listening.cancel);

    final fit = await scans.startWith(
      ['one.jpg', 'two.jpg'],
      notebookId: hostileId(1),
      afterPageId: hostileId(2),
      folderId: hostileId(3),
    );
    expect(fit, 2);
    await pumpEventQueue();
    expect(shared, hasLength(1));
    expect(saved().pages, hasLength(2));
    expect(saved().notebookId, hostileId(1));
    expect(saved().afterPageId, hostileId(2));

    // The rest don't fit, and aren't left lying around.
    final more = [for (var i = 0; i < Scan.mostPages; i++) 'more $i.jpg'];
    expect(await scans.addShared(more), Scan.mostPages - 2);
    expect(await pages(), hasLength(Scan.mostPages));
    expect(picker.forgotten, more.sublist(Scan.mostPages - 2));
    await pumpEventQueue();
    expect(shared, hasLength(2));
  });

  test('is deleted when done with, but not with pages in it', () async {
    await scans.startWith(['one.jpg']);
    await scans.clearIfDone();
    expect(await pages(), hasLength(1));
    expect(store.list, isNotNull);

    final page = (await pages()).single;
    await scans.remove(page.id);
    await scans.clearIfDone();
    expect(await scans.current(), isNull);
    expect(store.list, isNull);
  });

  test('goes on after Android closed the app with the camera open', () async {
    await scans.start(notebookId: hostileId(1));
    await take(2);
    // As it's left then.
    store.list = jsonEncode(saved().copyWith(isTaking: true).toJson());
    picker
      ..lostOnes = ['late.jpg']
      ..looksUntilLost = 3;

    scans = start();
    final scan = await scans.current();

    expect(scan!.isTaking, isTrue);
    expect(scan.pages, hasLength(2));
    expect(await scans.addLostPhotos(), 1);
    expect(await pages(), hasLength(3));
    expect(picker.kept.keys.last, 'late.jpg');
    expect(saved().isTaking, isFalse);
    expect(await scans.addLostPhotos(), 0);
  });

  test('gives up on a photo that never comes', () async {
    // The user went back from the camera instead.
    store.list = jsonEncode(const Scan(isTaking: true).toJson());

    expect((await scans.current())!.isUnderWay, isTrue);
    expect(await scans.addLostPhotos(), 0);
    expect((await scans.current())!.isUnderWay, isFalse);

    // And the next time there's nothing left of it.
    scans = start();
    expect(await scans.current(), isNull);
    expect(store.cleared, 1);
  });

  test('starts anew when what was saved is damaged', () async {
    for (final damaged in [
      '',
      '{',
      'null',
      '[]',
      '{"pages": [{"id": "../"}]}',
    ]) {
      store = MemoryScanStore(list: damaged);
      scans = start();
      expect(await scans.current(), isNull, reason: damaged);
      expect(store.list, isNull);
    }
  });

  test('pages that are in no notebook yet go along to the next', () async {
    await scans.start(notebookId: hostileId(1));
    await take(2);

    final scan = await scans.start(folderId: hostileId(9));

    expect(scan.pages, hasLength(2));
    expect(scan.notebookId, isNull);
    expect(scan.folderId, hostileId(9));
    expect(saved().notebookId, isNull);
  });

  test('finds the page in each photo, and makes its picture', () async {
    await scans.start();
    await take(1);

    await scans.makePicture((await pages()).single);

    final page = (await pages()).single;
    expect(page.corners, _page);
    expect(store.pictures.keys, [page.pictureId]);
    expect(await scans.readPicture(page.pictureId!), isNotEmpty);
    expect(straightener.straightened, [_page]);
    expect(straightener.looks, [PageLook.whitePaper]);
    expect(saved().pages.single.pictureId, page.pictureId);

    // Without a clear page, it's the whole photo.
    straightener.page = null;
    await take(1);
    await scans.makePicture((await pages()).last);
    expect((await pages()).last.corners, PhotoCorners.whole);
  });

  group('a photo that closes the app', () {
    /// Starts making the picture of page [index], and never ends.
    Future<void> hangAt(int index) async {
      straightener.wait = Completer<void>().future;
      unawaited(scans.makePicture((await pages())[index]));
      await pumpEventQueue();
    }

    /// The app closes while it's at that, and starts again.
    Future<void> restart() async {
      straightener.wait = null;
      scans = start();
      await scans.current();
    }

    test('is left alone the third time, and the others go on', () async {
      await scans.start();
      await take(2);
      for (var i = 0; i < 2; i++) {
        await hangAt(0);
        await restart();
      }

      // However often the app starts.
      for (var i = 0; i < 3; i++) {
        await expectLater(
          scans.makePicture((await pages()).first),
          throwsStateError,
        );
        await restart();
      }
      await scans.makePicture((await pages()).last);
      expect((await pages()).map((page) => page.pictureId), [
        isNull,
        isNotNull,
      ]);
    });

    test('once is tried again, and counted anew after that', () async {
      await scans.start();
      await take(1);
      for (var i = 0; i < 3; i++) {
        await hangAt(0);
        expect(store.openings.values, [1]);
        await restart();

        await scans.makePicture((await pages()).single);

        final page = (await pages()).single;
        expect(page.pictureId, isNotNull);
        expect(store.openings, isEmpty);
        await scans.pick(
          page.id,
          corners: _page,
          turns: i + 1,
          look: page.look,
        );
      }
    });

    test("isn't to blame while the camera is open", () async {
      await scans.start();
      await take(1);
      for (var i = 0; i < 4; i++) {
        // One is being opened as the camera opens, and one after that.
        await hangAt(0);
        expect(store.openings, isNotEmpty);
        picker.whileOpen = () async {
          expect(store.openings, isEmpty);
          await hangAt(0);
          expect(store.openings, isEmpty);
        };
        await scans.takePhoto();
        picker.whileOpen = null;
        await restart();
      }

      await scans.makePicture((await pages()).single);

      expect((await pages()).single.pictureId, isNotNull);
    });
  });

  test('makes a picture anew when something else is picked', () async {
    await scans.start();
    await take(1);
    await scans.makePicture((await pages()).single);
    final before = (await pages()).single;

    await scans.pick(
      before.id,
      corners: _page.turned,
      turns: 1,
      look: PageLook.photo,
    );
    expect(store.pictures, isEmpty);
    expect((await pages()).single.pictureId, isNull);
    await scans.makePicture((await pages()).single);

    // On the photo as it was taken, starting from the corner that's at the
    // top left once it's turned.
    final topLeft = straightener.straightened.last.topLeft;
    expect(topLeft.x, closeTo(_page.bottomLeft.x, 1e-9));
    expect(topLeft.y, closeTo(_page.bottomLeft.y, 1e-9));
    expect(straightener.looks.last, PageLook.photo);
    final after = (await pages()).single;
    expect(after.turns, 1);
    expect(store.pictures.keys, [after.pictureId]);

    // The same again changes nothing.
    await scans.pick(
      after.id,
      corners: after.corners!,
      turns: 1,
      look: PageLook.photo,
    );
    expect((await pages()).single, same(after));
  });

  test("leaves out a picture that isn't wanted any more", () async {
    await scans.start();
    await take(2);
    final [first, second] = await pages();

    // The look changes, and the other page goes, while they're made.
    final making = [scans.makePicture(first), scans.makePicture(second)];
    await scans.setLook(PageLook.blackAndWhite);
    await scans.remove(second.id);
    await making.wait;

    expect(store.pictures, isEmpty);
    expect((await pages()).single.look, PageLook.blackAndWhite);
    expect((await pages()).single.pictureId, isNull);
  });

  test('gives all pages a look, and remembers it for next time', () async {
    await scans.start();
    await take(2);
    for (final page in await pages()) {
      await scans.makePicture(page);
    }
    expect(store.pictures, hasLength(2));

    await scans.setLook(PageLook.photo);

    expect(
      (await pages()).map((page) => page.look),
      everyElement(PageLook.photo),
    );
    expect((await pages()).map((page) => page.corners), everyElement(_page));
    expect(store.pictures, isEmpty);
    expect((await settings.pageLooks()).scan, PageLook.photo);
    expect((await settings.pageLooks()).photo, PageLook.photo);

    await scans.clear();
    expect((await scans.start()).look, PageLook.photo);
  });

  test('moves pages, takes them out and puts them back', () async {
    await scans.start();
    await take(3);
    final [first, second, third] = await pages();

    await scans.move(0, 2);
    expect(await pages(), [second, third, first]);

    await scans.remove(third.id);
    expect(await pages(), [second, first]);
    expect(store.deleted, isEmpty);

    await scans.putBack(third, 1);
    expect(await pages(), [second, third, first]);
    await scans.putBack(third, 0);
    expect(await pages(), hasLength(3));
    expect(saved().pages.map((page) => page.id), [
      second.id,
      third.id,
      first.id,
    ]);
  });

  test('lets each photo go once its page is in the notebook', () async {
    await scans.start(notebookId: hostileId(1), afterPageId: hostileId(2));
    await take(3);
    final [first, second, third] = await pages();
    for (final page in [first, second]) {
      await scans.makePicture(page);
    }

    // The last couldn't be read.
    await scans.finish();
    expect(saved().isFinished, isTrue);
    expect(saved().pages.map((page) => page.id), [first.id, second.id]);
    expect(saved().pages.map((page) => page.id), isNot(contains(third.id)));

    await scans.added(first.id);
    // The next goes after it, also if the app is closed now.
    scans = start();
    final scan = (await scans.current())!;
    expect(scan.pages.single.id, second.id);
    expect(scan.afterPageId, first.id);
    expect(scan.isFinished, isTrue);
    expect(store.deleted, [first.id]);
    expect(store.pictures, hasLength(1));

    await scans.added(second.id);
    expect(await scans.current(), isNull);
    expect(store.list, isNull);
    expect(store.pictures, isEmpty);
  });

  test('says which notebook was made for the pages', () async {
    await scans.start(folderId: hostileId(9));
    await take(1);
    await scans.makePicture((await pages()).single);

    await scans.finish(newNotebookId: hostileId(3));

    final scan = saved();
    expect(scan.notebookId, hostileId(3));
    expect(scan.isNewNotebook, isTrue);
    expect(scan.isFinished, isTrue);
  });

  test('says when the camera cannot be opened, and goes on after', () async {
    await scans.start();
    picker.error = Exception('no camera');

    await expectLater(scans.takePhoto(), throwsException);
    expect((await scans.current())!.isTaking, isFalse);

    picker.error = null;
    await take(1);
    expect(await pages(), hasLength(1));
  });

  test('what comes after throwing pages away is kept', () async {
    await scans.start();
    await take(1);

    final clearing = scans.clear();
    await scans.start();
    await take(1);
    await clearing;

    expect(await pages(), hasLength(1));
    expect(saved().pages, hasLength(1));
  });

  test('forgets everything when the user throws the pages away', () async {
    await scans.start();
    await take(2);

    await scans.clear();

    expect(await scans.current(), isNull);
    expect(store.list, isNull);
    // What comes late is left alone.
    await scans.remove(hostileId(1));
    await scans.move(0, 1);
    await scans.setLook(PageLook.photo);
    await scans.finish();
    await scans.added(hostileId(1));
    expect(store.list, isNull);
  });
}
