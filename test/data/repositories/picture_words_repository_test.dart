import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/image_repository.dart';
import 'package:lockin_z/data/repositories/notebook_repository.dart';
import 'package:lockin_z/data/repositories/page_repository.dart';
import 'package:lockin_z/data/repositories/picture_words_repository.dart';
import 'package:lockin_z/domain/models/page_change.dart';
import 'package:lockin_z/domain/models/page_image.dart';
import 'package:lockin_z/domain/models/schedule_reading.dart';

import '../../helpers/images.dart';
import '../../helpers/photos.dart';

void main() {
  late AppDatabase db;
  late PageRepository pages;
  late ImageRepository images;
  late FakeTextScanner scanner;
  late PictureWordsRepository words;
  late String notebookId;
  late String pageId;

  PictureWordsRepository newRepository() => PictureWordsRepository(
    db,
    imageRepository: images,
    pageRepository: pages,
    scanner: scanner,
  );

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    pages = PageRepository(db);
    images = ImageRepository(
      db,
      MemoryImageStore(),
      decoder: FakePictureDecoder(),
    );
    scanner = FakeTextScanner();
    words = newRepository();
    notebookId = (await NotebookRepository(db).createNotebook('Biology')).id;
    pageId = (await pages.getPages(notebookId)).single.id;
  });
  tearDown(() => db.close());

  /// Puts a picture 200 by 100 with [lines] on the page, [y] from its top.
  Future<PageImage> place(
    String id,
    List<ScannedLine> lines, {
    double y = 0,
    ImageCrop crop = ImageCrop.whole,
  }) async {
    final file = await images.importBytes(
      notebookId,
      fakeImage(200, 100),
      name: '$id.png',
    );
    scanner.lines['/images/${file.id}.png'] = lines;
    final image = PageImage(
      id: id,
      pageId: pageId,
      fileId: file.id,
      x: 0,
      y: y,
      width: 200,
      height: 100,
      crop: crop,
      addedAt: DateTime.utc(2026, 12, 23),
    );
    await pages.applyChange(PageChange(addedImages: [image]));
    return image;
  }

  test(
    'reads the words in the pictures on a page, from the top down',
    () async {
      await place('low', [ScannedLine.box('Osmosis', 10, 10, 90, 20)], y: 300);
      await place('high', [
        ScannedLine.box('Cell parts', 10, 10, 90, 20),
        ScannedLine.box('The nucleus', 10, 40, 90, 50),
      ]);
      expect(await words.unreadPages(), {pageId});

      expect(await words.wordsOn(pageId), 'Cell parts\nThe nucleus\nOsmosis');

      expect(await words.unreadPages(), isEmpty);
      expect(scanner.scanned, hasLength(2));
    },
  );

  test('reads each picture once, even after the app restarts', () async {
    await place('a', [ScannedLine.box('Mitosis', 10, 10, 90, 20)]);
    await words.wordsOn(pageId);

    expect(await words.wordsOn(pageId), 'Mitosis');
    expect(await newRepository().wordsOn(pageId), 'Mitosis');
    expect(await newRepository().unreadPages(), isEmpty);
    expect(scanner.scanned, hasLength(1));

    // One without words too.
    await place('b', const []);
    await words.wordsOn(pageId);
    expect(await words.unreadPages(), isEmpty);
  });

  test('leaves out what is cropped off', () async {
    await place('a', [
      ScannedLine.box('Top line', 10, 10, 90, 20),
      ScannedLine.box('Bottom line', 10, 80, 90, 90),
    ], crop: const ImageCrop(0, 0.5, 1, 1));

    expect(await words.wordsOn(pageId), 'Bottom line');
  });

  test("tries a picture that couldn't be read again only once the app "
      'restarts', () async {
    await place('a', [ScannedLine.box('Mitosis', 10, 10, 90, 20)]);
    scanner.error = Exception('not ready');

    expect(await words.wordsOn(pageId), '');
    expect(await words.unreadPages(), isEmpty);
    expect(await words.wordsOn(pageId), '');
    expect(scanner.scanned, hasLength(1));

    scanner.error = null;
    final restarted = newRepository();
    expect(await restarted.unreadPages(), {pageId});
    expect(await restarted.wordsOn(pageId), 'Mitosis');
  });

  test("forgets the words of pictures that are gone, and leaves other "
      'settings alone', () async {
    final gone = await place('gone', [ScannedLine.box('Old', 0, 0, 9, 9)]);
    await place('kept', [ScannedLine.box('New', 0, 0, 9, 9)], y: 200);
    await words.wordsOn(pageId);
    await db
        .into(db.settings)
        .insert(const SettingRow(key: 'search_engine', value: '"google"'));
    await pages.applyChange(PageChange(removedImages: [gone]));
    await images.deleteUnused(notebookId);

    await words.deleteUnused();

    final keys = [
      for (final row in await db.select(db.settings).get()) row.key,
    ];
    expect(keys, hasLength(2));
    expect(keys, contains('search_engine'));
    expect(keys, isNot(contains('picture_words:${gone.fileId}')));
    expect(await words.wordsOn(pageId), 'New');
    expect(scanner.scanned, hasLength(2));
  });
}
