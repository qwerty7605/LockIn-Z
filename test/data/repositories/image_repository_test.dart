import 'dart:io';
import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/image_repository.dart';
import 'package:lockin_z/data/repositories/notebook_repository.dart';
import 'package:lockin_z/data/repositories/page_repository.dart';
import 'package:lockin_z/data/services/image_store.dart';
import 'package:lockin_z/data/services/picture_files.dart';
import 'package:lockin_z/domain/models/notebook.dart';
import 'package:lockin_z/domain/models/page_change.dart';
import 'package:lockin_z/domain/models/page_image.dart';

import '../../helpers/images.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final now = DateTime.utc(2026, 12, 17, 9);
  late Directory temp;
  late AppDatabase db;
  late ImageStore store;
  late FakePictureDecoder decoder;
  late ImageRepository images;
  late NotebookRepository notebooks;
  late PageRepository pages;
  late Notebook notebook;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('image_repository_test');
    db = AppDatabase(NativeDatabase.memory());
    store = ImageStore(directory: () async => Directory('${temp.path}/images'));
    decoder = FakePictureDecoder();
    images = ImageRepository(db, store, decoder: decoder, clock: () => now);
    notebooks = NotebookRepository(db, clock: () => now);
    pages = PageRepository(db, clock: () => now);
    notebook = await notebooks.createNotebook('Biology');
  });

  tearDown(() async {
    await db.close();
    await temp.delete(recursive: true);
  });

  String write(String name, List<int> bytes) =>
      (File('${temp.path}/$name')..writeAsBytesSync(bytes)).path;

  Future<ImageFile> import(String notebookId, String name) =>
      images.importImage(notebookId, write(name, fakeImage(8, 8)), name: name);

  Future<PageImage> place(ImageFile file, String id) async {
    final pageId = (await pages.getPages(file.notebookId)).first.id;
    final image = PageImage(
      id: id,
      pageId: pageId,
      fileId: file.id,
      x: 10,
      y: 20,
      width: 30,
      height: 40,
      addedAt: now,
    );
    await pages.applyChange(PageChange(addedImages: [image]));
    return image;
  }

  test('keeps PNG files byte for byte', () async {
    final bytes = fakeImage(800, 600);

    final file = await images.importImage(
      notebook.id,
      write('capture', bytes),
      name: 'Smart select.png',
    );

    expect(file.format, ImageFormat.png);
    expect((file.width, file.height), (800, 600));
    expect(file.name, 'Smart select.png');
    final kept = File(await store.pathOf(file.id, ImageFormat.png));
    expect(kept.readAsBytesSync(), bytes);
    final row = await db.select(db.imageFiles).getSingle();
    expect(
      (row.id, row.notebookId, row.format),
      (file.id, notebook.id, ImageFormat.png),
    );
  });

  test('keeps JPEG files as JPEG, named to match', () async {
    final bytes = fakeImage(4000, 3000, format: 'jpeg');

    final file = await images.importImage(
      notebook.id,
      write('photo', bytes),
      name: 'IMG_0001.jpeg',
    );

    expect(file.format, ImageFormat.jpeg);
    expect(file.name, 'IMG_0001.jpg');
    final kept = File(await store.pathOf(file.id, ImageFormat.jpeg));
    expect(kept.readAsBytesSync(), bytes);
  });

  test('turns other formats into PNG within the pixel limit', () async {
    final file = await images.importImage(
      notebook.id,
      write('tall.gif', fakeImage(2048, 16384, format: 'gif')),
      name: 'tall.gif',
    );

    expect(file.format, ImageFormat.png);
    expect(file.name, 'tall.png');
    // Half as wide and tall has a quarter of the pixels.
    expect((file.width, file.height), (1448, 11585));
    final kept = File(await store.pathOf(file.id, ImageFormat.png));
    expect(kept.readAsBytesSync(), fakeImage(1448, 11585));
  });

  test('makes PNG images over the pixel limit smaller', () async {
    final small = await import(notebook.id, 'small.png');
    final big = await images.importImage(
      notebook.id,
      write('big.png', fakeImage(8192, 4096)),
      name: 'big.png',
    );

    expect((small.width, small.height), (8, 8));
    expect((big.width, big.height), (5793, 2896));
    expect(big.format, ImageFormat.png);
  });

  test('keeps big JPEG photos whole', () async {
    final photo = await images.importImage(
      notebook.id,
      write('photo.jpg', fakeImage(8160, 6120, format: 'jpeg')),
      name: 'photo.jpg',
    );

    expect((photo.width, photo.height), (8160, 6120));
    expect(photo.format, ImageFormat.jpeg);
  });

  test('names images that have no name "Image"', () async {
    final file = await images.importImage(
      notebook.id,
      write('x', fakeImage(1, 1)),
      name: '',
    );

    expect(file.name, 'Image.png');
  });

  test("refuses files that aren't images, keeping nothing", () async {
    final path = write('notes.png', [0x89, 0x50, 0x4E, 0x47, 1, 2, 3]);

    await expectLater(
      images.importImage(notebook.id, path, name: 'notes.png'),
      throwsA(isA<ImageImportException>()),
    );
    expect(await store.fileIds(), isEmpty);
    expect(await db.select(db.imageFiles).get(), isEmpty);
  });

  test('refuses files that are gone', () async {
    await expectLater(
      images.importImage(notebook.id, '${temp.path}/gone.png', name: 'a'),
      throwsA(isA<ImageImportException>()),
    );
  });

  test("keeps pictures from a file's bytes", () async {
    final bytes = fakeImage(30, 20, format: 'jpeg');

    final file = await images.importBytes(notebook.id, bytes, name: 'Cell');

    expect((file.name, file.format), ('Cell.jpg', ImageFormat.jpeg));
    expect((file.width, file.height), (30, 20));
    final kept = await images.readFile(file.id);
    expect(kept.bytes, bytes);
    expect((kept.name, kept.format), ('Cell.jpg', ImageFormat.jpeg));
  });

  test('keeps a picture from the same source once for each notebook', () async {
    final other = await notebooks.createNotebook('Chemistry');
    final bytes = fakeImage(30, 20);

    final first = await images.importBytes(
      notebook.id,
      bytes,
      name: 'Star.png',
      sourceId: 'sticker-picture',
    );
    final again = await images.importBytes(
      notebook.id,
      bytes,
      name: 'Star.png',
      sourceId: 'sticker-picture',
    );
    final elsewhere = await images.importBytes(
      other.id,
      bytes,
      name: 'Star.png',
      sourceId: 'sticker-picture',
    );
    final another = await images.importBytes(
      notebook.id,
      bytes,
      name: 'Star.png',
      sourceId: 'other-picture',
    );

    expect(again.id, first.id);
    expect((again.width, again.height), (30, 20));
    expect({first.id, elsewhere.id, another.id}, hasLength(3));
    expect(await db.select(db.imageFiles).get(), hasLength(3));
    expect(await store.fileIds(), {first.id, elsewhere.id, another.id});
  });

  test("doesn't keep a notebook's own picture again", () async {
    final own = await import(notebook.id, 'a.png');
    final bytes = (await images.readFile(own.id)).bytes;
    final other = await notebooks.createNotebook('Chemistry');

    final again = await images.importBytes(
      notebook.id,
      bytes,
      name: own.name,
      sourceId: own.id,
    );
    final elsewhere = await images.importBytes(
      other.id,
      bytes,
      name: own.name,
      sourceId: own.id,
    );

    expect((again.id, again.name), (own.id, own.name));
    expect(elsewhere.id, isNot(own.id));
    expect(await store.fileIds(), {own.id, elsewhere.id});
  });

  test('draws images from their kept files', () async {
    final file = await import(notebook.id, 'a.png');

    final picture = await images.load(file.id);
    picture.dispose();

    expect(decoder.decoded, [await store.pathOf(file.id, ImageFormat.png)]);
  });

  test("deletes a notebook's image files that no page shows", () async {
    final shown = await import(notebook.id, 'shown.png');
    final deleted = await import(notebook.id, 'deleted.png');
    await import(notebook.id, 'never placed.png');
    final other = await notebooks.createNotebook('Chemistry');
    final elsewhere = await import(other.id, 'elsewhere.png');
    await place(shown, 'shown');
    final gone = await place(deleted, 'gone');
    await pages.applyChange(PageChange(removedImages: [gone]));

    await images.deleteUnused(notebook.id);

    final rows = await db.select(db.imageFiles).get();
    expect({for (final row in rows) row.id}, {shown.id, elsewhere.id});
    expect(await store.fileIds(), {shown.id, elsewhere.id});
  });

  test("deletes kept files that no notebook has", () async {
    final kept = await import(notebook.id, 'kept.png');
    final other = await notebooks.createNotebook('Chemistry');
    await place(await import(other.id, 'orphan.png'), 'orphan');
    await notebooks.deleteNotebook(other.id);

    await images.deleteUnusedFiles();

    expect(await store.fileIds(), {kept.id});
  });

  test('tells PNG and JPEG files from other formats', () {
    expect(PictureFiles.formatOf(fakeImage(1, 1)), ImageFormat.png);
    expect(
      PictureFiles.formatOf(fakeImage(1, 1, format: 'jpeg')),
      ImageFormat.jpeg,
    );
    expect(PictureFiles.formatOf(fakeImage(1, 1, format: 'gif')), isNull);
    expect(PictureFiles.formatOf(Uint8List(0)), isNull);
  });

  test(
    'takes drops while any screen that started taking them goes on',
    () async {
      final dropped = FakeDroppedImages();
      final repository = ImageRepository(db, store, droppedImages: dropped);

      // A notebook opens as the one before it closes.
      await repository.acceptDrops(true);
      await repository.acceptDrops(true);
      await repository.acceptDrops(false);
      expect(dropped.accepted, [true]);

      await repository.acceptDrops(false);
      expect(dropped.accepted, [true, false]);
    },
  );

  test('reads the picture on the clipboard', () async {
    final clipboard = FakeClipboardImages();
    final repository = ImageRepository(db, store, clipboardImages: clipboard);
    expect(await repository.clipboardImage(), isNull);

    clipboard.image = (path: '/cache/pasted/Capture.png', name: 'Capture.png');

    expect(await repository.clipboardImage(), clipboard.image);
    expect(await repository.clipboardImageCopiedAt(), clipboard.copied);
  });

  test('finds where image files are kept, and their formats', () async {
    final png = await import(notebook.id, 'a.png');
    final jpeg = await images.importImage(
      notebook.id,
      write('b.jpg', fakeImage(8, 8, format: 'jpeg')),
      name: 'b.jpg',
    );

    final files = await images.filesOf({png.id, jpeg.id, 'gone'});

    expect(files, {
      png.id: (
        path: await store.pathOf(png.id, ImageFormat.png),
        format: ImageFormat.png,
      ),
      jpeg.id: (
        path: await store.pathOf(jpeg.id, ImageFormat.jpeg),
        format: ImageFormat.jpeg,
      ),
    });
    expect(await images.filesOf({}), isEmpty);
  });
}
