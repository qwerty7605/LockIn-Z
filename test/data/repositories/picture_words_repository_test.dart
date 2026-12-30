import 'dart:ui' show Rect;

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

  PictureWordsRepository newRepository() =>
      PictureWordsRepository(db, imageRepository: images, scanner: scanner);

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

  /// Puts a picture 200 by 100 with [lines] on the page.
  Future<PageImage> place(
    String id,
    List<ScannedLine> lines, {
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
      y: 0,
      width: 200,
      height: 100,
      crop: crop,
      addedAt: DateTime.utc(2026, 12, 23),
    );
    await pages.applyChange(PageChange(addedImages: [image]));
    return image;
  }

  test('reads the words in a picture, line by line', () async {
    final picture = await place('cells', [
      ScannedLine.box('Cell parts', 10, 10, 90, 20),
      ScannedLine.box('The nucleus', 10, 40, 90, 50),
    ]);
    expect(await words.unreadPages(), {pageId});

    expect(await words.wordsIn(picture), 'Cell parts\nThe nucleus');

    expect(await words.unreadPages(), isEmpty);
    expect(scanner.scanned, hasLength(1));
  });

  test('reads each picture once, even after the app restarts', () async {
    final picture = await place('a', [
      ScannedLine.box('Mitosis', 10, 10, 90, 20),
    ]);
    await words.wordsIn(picture);

    expect(await words.wordsIn(picture), 'Mitosis');
    expect(await newRepository().wordsIn(picture), 'Mitosis');
    expect(await newRepository().unreadPages(), isEmpty);
    expect(scanner.scanned, hasLength(1));

    // One without words too.
    expect(await words.wordsIn(await place('b', const [])), '');
    expect(await words.unreadPages(), isEmpty);
  });

  test('leaves out what is cropped off', () async {
    final picture = await place('a', [
      ScannedLine.box('Top line', 10, 10, 90, 20),
      ScannedLine.box('Bottom line', 10, 80, 90, 90),
    ], crop: const ImageCrop(0, 0.5, 1, 1));

    expect(await words.wordsIn(picture), 'Bottom line');
  });

  group('where the words in a picture are', () {
    /// The words' places on [picture], as hundredths of it.
    Future<Map<String, List<List<int>>>> placesOn(PageImage picture) async => {
      for (final line in await words.placedIn(picture))
        line.text: [
          for (final box in line.boxes)
            [
              for (final side in [box.left, box.top, box.right, box.bottom])
                (side * 100).round(),
            ],
        ],
    };

    // The picture is 200 by 100.
    const lines = [
      ScannedLine(
        'Cell parts',
        x: 50,
        y: 20,
        width: 80,
        height: 10,
        wordBoxes: [
          Rect.fromLTRB(10, 15, 50, 25),
          Rect.fromLTRB(60, 15, 90, 25),
        ],
      ),
      // The reader doesn't say where its words are.
      ScannedLine('The nucleus', x: 65, y: 85, width: 110, height: 10),
    ];
    const places = {
      'Cell parts': [
        [5, 15, 25, 25],
        [30, 15, 45, 25],
      ],
      // The space and the l count as half a letter each.
      'The nucleus': [
        [5, 80, 22, 90],
        [24, 80, 60, 90],
      ],
    };

    test('is kept with them, as shares of it', () async {
      final picture = await place('cells', lines);
      await words.wordsIn(picture);

      expect(await placesOn(picture), places);
      words = newRepository();
      expect(await placesOn(picture), places);
      expect(scanner.scanned, hasLength(1));
    });

    test('is only told of what a crop leaves', () async {
      final picture = await place(
        'cells',
        lines,
        crop: const ImageCrop(0, 0.5, 1, 1),
      );
      expect(await placesOn(picture), {'The nucleus': places['The nucleus']});
    });

    group('is read once more in pictures read before it was kept', () {
      late PageImage picture;

      setUp(() async {
        picture = await place('cells', lines);
        await words.wordsIn(picture);
        await db
            .into(db.settings)
            .insertOnConflictUpdate(
              SettingRow(
                key: 'picture_words:${picture.fileId}',
                value: '[["Cell parts",0.25,0.2],["The nucleus",0.325,0.85]]',
              ),
            );
        words = newRepository();
      });

      test('and kept then', () async {
        // Their words alone don't need it.
        expect(await words.wordsIn(picture), 'Cell parts\nThe nucleus');
        expect(scanner.scanned, hasLength(1));

        for (var start = 0; start < 2; start++) {
          expect(await placesOn(picture), places);
          words = newRepository();
        }
        expect(scanner.scanned, hasLength(2));
      });

      test('unless it fails, which leaves the words', () async {
        scanner.error = Exception('not ready');
        for (var time = 0; time < 2; time++) {
          expect(await placesOn(picture), {
            'Cell parts': isEmpty,
            'The nucleus': isEmpty,
          });
        }
        expect(await words.wordsIn(picture), 'Cell parts\nThe nucleus');
        expect(scanner.scanned, hasLength(2));
      });
    });
  });

  test("tries a picture that couldn't be read again only once the app "
      'restarts', () async {
    final picture = await place('a', [
      ScannedLine.box('Mitosis', 10, 10, 90, 20),
    ]);
    scanner.error = Exception('not ready');

    expect(await words.wordsIn(picture), '');
    expect(await words.unreadPages(), isEmpty);
    expect(await words.wordsIn(picture), '');
    expect(scanner.scanned, hasLength(1));

    scanner.error = null;
    final restarted = newRepository();
    expect(await restarted.unreadPages(), {pageId});
    expect(await restarted.wordsIn(picture), 'Mitosis');
  });

  test("forgets the words of pictures that are gone, and leaves other "
      'settings alone', () async {
    final gone = await place('gone', [ScannedLine.box('Old', 0, 0, 9, 9)]);
    final kept = await place('kept', [ScannedLine.box('New', 0, 0, 9, 9)]);
    await words.wordsIn(gone);
    await words.wordsIn(kept);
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
    expect(await words.wordsIn(kept), 'New');
    expect(scanner.scanned, hasLength(2));
  });
}
