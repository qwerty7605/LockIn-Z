import 'dart:io';
import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/sticker_repository.dart';
import 'package:lockin_z/data/services/image_store.dart';
import 'package:lockin_z/domain/models/page_image.dart';
import 'package:lockin_z/domain/models/sticker.dart';
import 'package:lockin_z/domain/models/stroke.dart';

import '../../helpers/images.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final now = DateTime.utc(2026, 12, 17, 9);
  late Directory temp;
  late AppDatabase db;
  late ImageStore store;
  late FakePictureDecoder decoder;
  late FakeClipboardImages clipboard;
  late StickerRepository stickers;
  var minutes = 0;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('sticker_repository_test');
    db = AppDatabase(NativeDatabase.memory());
    store = ImageStore(
      directory: () async => Directory('${temp.path}/stickers'),
    );
    decoder = FakePictureDecoder();
    clipboard = FakeClipboardImages();
    minutes = 0;
    stickers = StickerRepository(
      db,
      store,
      decoder: decoder,
      clipboardImages: clipboard,
      clock: () => now.add(Duration(minutes: minutes++)),
    );
  });

  tearDown(() async {
    await db.close();
    await temp.delete(recursive: true);
  });

  String write(String name, List<int> bytes) =>
      (File('${temp.path}/$name')..writeAsBytesSync(bytes)).path;

  const point = StrokePoint(x: 1, y: 2, pressure: 0.5, time: 0);

  NewStickerImage picture(
    Uint8List bytes, {
    String name = 'Cell.png',
    ImageFormat format = ImageFormat.png,
    ImageCrop crop = ImageCrop.whole,
  }) => (
    bytes: bytes,
    name: name,
    format: format,
    x: 4,
    y: 5,
    width: 60,
    height: 30,
    crop: crop,
    rotation: 0,
  );

  test('saves stickers of ink and pictures, newest first', () async {
    final photo = fakeImage(40, 20, format: 'jpeg');
    final first = await stickers.addSticker(
      width: 100,
      height: 50,
      ink: [
        const StickerInk(
          tool: StrokeTool.pen,
          color: 0xFF112233,
          width: 2,
          points: [point],
        ),
        const StickerInk(
          tool: StrokeTool.highlighter,
          color: 0x80FFEE00,
          width: 12,
          points: [point, point],
        ),
      ],
      images: [
        picture(fakeImage(8, 8)),
        picture(
          photo,
          name: 'Photo.jpg',
          format: ImageFormat.jpeg,
          crop: const ImageCrop(0.25, 0, 1, 0.5),
        ),
      ],
    );
    final second = await stickers.addSticker(
      width: 10,
      height: 20,
      ink: const [
        StickerInk(
          tool: StrokeTool.pencil,
          color: 0xFF000000,
          width: 1,
          points: [point],
        ),
      ],
    );

    final saved = await stickers.stickers();

    expect([for (final sticker in saved) sticker.id], [second.id, first.id]);
    final kept = saved.last;
    expect((kept.width, kept.height, kept.createdAt), (100.0, 50.0, now));
    expect(
      [for (final ink in kept.ink) (ink.tool, ink.color, ink.width)],
      [
        (StrokeTool.pen, 0xFF112233, 2.0),
        (StrokeTool.highlighter, 0x80FFEE00, 12.0),
      ],
    );
    expect(kept.ink.last.points, hasLength(2));
    expect(kept.ink.first.points.single.pressure, 0.5);
    expect(
      [
        for (final image in kept.images)
          (image.name, image.format, image.x, image.y, image.crop),
      ],
      [
        ('Cell.png', ImageFormat.png, 4.0, 5.0, ImageCrop.whole),
        (
          'Photo.jpg',
          ImageFormat.jpeg,
          4.0,
          5.0,
          const ImageCrop(0.25, 0, 1, 0.5),
        ),
      ],
    );
    expect(await stickers.readImage(kept.images.last), photo);
    expect(await store.fileIds(), {
      for (final image in kept.images) image.fileId,
    });
  });

  test('adds pictures as stickers, at most so big', () async {
    final small = await stickers.addPicture(
      write('a', fakeImage(200, 100)),
      name: 'Arrow',
      pointsPerPixel: 0.5,
    );
    final big = await stickers.addPicture(
      write('b', fakeImage(4000, 1000, format: 'gif')),
      name: 'Banner.gif',
      pointsPerPixel: 1,
    );

    expect((small.width, small.height), (100.0, 50.0));
    final image = small.images.single;
    expect(
      (image.x, image.y, image.width, image.height),
      (0.0, 0.0, 100.0, 50.0),
    );
    expect((image.name, image.format), ('Arrow.png', ImageFormat.png));
    expect((big.width, big.height), (StickerRepository.maxPictureSize, 60.0));
    // Kept as PNG, as notebooks keep pictures in other formats.
    expect(big.images.single.format, ImageFormat.png);
    expect(big.images.single.name, 'Banner.png');
    expect(await stickers.readImage(big.images.single), fakeImage(4000, 1000));
    expect((await stickers.stickers()).map((sticker) => sticker.id), [
      big.id,
      small.id,
    ]);
  });

  test("doesn't add files that aren't pictures", () async {
    await expectLater(
      stickers.addPicture(
        write('notes.txt', [1, 2, 3]),
        name: 'notes.txt',
        pointsPerPixel: 1,
      ),
      throwsA(isA<ImageImportException>()),
    );

    expect(await stickers.stickers(), isEmpty);
    expect(await store.fileIds(), isEmpty);
  });

  test('reads the picture on the clipboard', () async {
    clipboard.image = (path: '/cache/pasted/Copied.png', name: 'Copied.png');

    expect(await stickers.clipboardImage(), clipboard.image);
  });

  test('deletes stickers with their pictures', () async {
    final kept = await stickers.addSticker(
      width: 10,
      height: 10,
      images: [picture(fakeImage(8, 8))],
    );
    final deleted = await stickers.addSticker(
      width: 10,
      height: 10,
      ink: const [
        StickerInk(
          tool: StrokeTool.pen,
          color: 0xFF000000,
          width: 1,
          points: [point],
        ),
      ],
      images: [picture(fakeImage(8, 8))],
    );

    await stickers.deleteSticker(deleted.id);

    expect((await stickers.stickers()).map((sticker) => sticker.id), [kept.id]);
    expect(await db.select(db.stickerStrokes).get(), isEmpty);
    expect(await store.fileIds(), {kept.images.single.fileId});
  });

  test('deletes files no sticker has', () async {
    final kept = await stickers.addSticker(
      width: 10,
      height: 10,
      images: [picture(fakeImage(8, 8))],
    );
    await store.write('left-over', ImageFormat.png, fakeImage(8, 8));

    await stickers.deleteUnusedFiles();

    expect(await store.fileIds(), {kept.images.single.fileId});
  });

  test('loads pictures small, to show in the collection', () async {
    final sticker = await stickers.addPicture(
      write('a', fakeImage(200, 100)),
      name: 'Arrow.png',
      pointsPerPixel: 1,
    );
    final fileId = sticker.images.single.fileId;

    final loaded = await stickers.load(fileId);
    addTearDown(loaded.dispose);

    expect(decoder.decoded, [await store.pathOf(fileId, ImageFormat.png)]);
  });
}
