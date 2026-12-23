import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/image_repository.dart';
import 'package:lockin_z/data/repositories/notebook_repository.dart';
import 'package:lockin_z/data/repositories/page_design_repository.dart';
import 'package:lockin_z/data/repositories/page_repository.dart';
import 'package:lockin_z/domain/models/page_design.dart';
import 'package:lockin_z/domain/models/page_image.dart';
import 'package:lockin_z/domain/models/page_paper.dart';
import 'package:lockin_z/domain/models/page_text.dart';
import 'package:lockin_z/domain/models/stroke.dart';

import '../../helpers/images.dart';

void main() {
  late AppDatabase db;
  late PageDesignRepository designs;
  late ImageRepository images;
  late PageRepository pages;
  final savedAt = DateTime.utc(2026, 12, 22, 9);

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    designs = PageDesignRepository(db, clock: () => savedAt);
    images = ImageRepository(
      db,
      MemoryImageStore(),
      decoder: FakePictureDecoder(),
    );
    pages = PageRepository(db);
  });

  tearDown(() => db.close());

  Stroke stroke(String pageId) => Stroke(
    id: 'stroke',
    pageId: pageId,
    tool: StrokeTool.pen,
    color: 0xFF1E3A8A,
    width: 2,
    points: const [
      StrokePoint(x: 10, y: 20, pressure: 0.5),
      StrokePoint(x: 300, y: 20, pressure: 0.5, time: 8),
    ],
    startedAt: DateTime.utc(2026, 12, 20),
  );

  PageText text(String pageId) => PageText(
    id: 'text',
    pageId: pageId,
    content: 'Cues',
    fontSize: 18,
    color: 0xFF000000,
    x: 20,
    y: 40,
    width: 100,
    height: 24,
    rotation: 0,
    addedAt: DateTime.utc(2026, 12, 20),
  );

  PageImage picture(String pageId, String fileId) => PageImage(
    id: 'picture',
    pageId: pageId,
    fileId: fileId,
    x: 400,
    y: 30,
    width: 120,
    height: 90,
    crop: const ImageCrop(0, 0.1, 1, 1),
    rotation: 0.25,
    addedAt: DateTime.utc(2026, 12, 20),
  );

  /// Saves a lined Letter page with a line, a text box and a picture.
  Future<PageDesign> saveCornell() async {
    final notebook = (await NotebookRepository(db).createNotebook('A')).id;
    final file = await images.importBytes(
      notebook,
      fakeImage(40, 30),
      name: 'logo.png',
    );
    return (await designs.save(
      name: '  Cornell notes  ',
      paper: const PagePaper(style: PaperStyle.lined, spacing: 8),
      width: 612,
      height: 792,
      strokes: [stroke('old page')],
      texts: [text('old page')],
      images: [picture('old page', file.id)],
      files: {file.id: (bytes: fakeImage(40, 30), name: 'logo.png')},
    ))!;
  }

  test('keeps a page with what is on it and its pictures', () async {
    final design = await saveCornell();

    expect(design.name, 'Cornell notes');
    expect(design.paper, const PagePaper(style: PaperStyle.lined, spacing: 8));
    expect((design.width, design.height), (612, 792));
    expect(design.savedAt, savedAt);
    expect(await designs.designs(), [design]);
    expect(await designs.watchDesigns().first, [design]);

    final content = await designs.content(design.id);
    expect(content.strokes.single.points.last.x, 300);
    expect(content.texts.single.content, 'Cues');
    final kept = content.images.single;
    expect(kept.crop, const ImageCrop(0, 0.1, 1, 1));
    expect(content.files[kept.fileId]?.name, 'logo.png');
    expect(content.files[kept.fileId]?.bytes, fakeImage(40, 30));
  });

  test('makes what is on a design new for a page', () async {
    final design = await saveCornell();
    final notebook = (await NotebookRepository(db).createNotebook('B')).id;

    final change = await designs.contentFor(
      design,
      notebookId: notebook,
      pageId: 'new page',
      images: images,
    );
    final again = await designs.contentFor(
      design,
      notebookId: notebook,
      pageId: 'next page',
      images: images,
    );

    final drawn = change.addedStrokes.single;
    expect(drawn.pageId, 'new page');
    expect(drawn.id, isNot('stroke'));
    expect(drawn.points.first.x, 10);
    expect(drawn.color, 0xFF1E3A8A);
    expect(change.addedTexts.single.pageId, 'new page');
    expect(change.addedTexts.single.id, isNot('text'));
    final shown = change.addedImages.single;
    expect(shown.pageId, 'new page');
    expect(shown.rotation, 0.25);
    expect((await images.readFile(shown.fileId)).bytes, fakeImage(40, 30));
    // The notebook keeps the picture once.
    expect(again.addedImages.single.fileId, shown.fileId);
    expect(again.addedStrokes.single.id, isNot(drawn.id));
  });

  test("puts a design on a new notebook's first page", () async {
    final design = await saveCornell();
    final notebook = await NotebookRepository(db)
        .createNotebook('Physics', design: design);

    await designs.fillFirstPage(notebook.id, design, images: images);

    final first = (await pages.getPages(notebook.id)).single;
    expect(first.paper, design.paper);
    expect((first.width, first.height), (612, 792));
    expect(await pages.getStrokes(first.id), hasLength(1));
    expect(await pages.getTexts(first.id), hasLength(1));
    expect(await pages.getImages(first.id), hasLength(1));
  });

  test('renames and deletes designs', () async {
    final design = await saveCornell();
    final other = (await designs.save(
      name: '',
      paper: const PagePaper(),
      width: 595.28,
      height: 841.89,
    ))!;
    expect(other.name, 'Design');

    await designs.rename(design.id, 'x' * 60);
    expect((await designs.designs()).first.name, 'x' * PageDesign.longestName);

    await designs.delete(design.id);
    expect(await designs.designs(), [other]);
    expect((await designs.content(design.id)).strokes, isEmpty);
    final keys = await db.select(db.settings).get();
    expect(
      keys.map((row) => row.key),
      isNot(contains(PageDesignRepository.contentKey(design.id))),
    );
  });

  test('keeps at most ${PageDesign.most} designs', () async {
    for (var i = 0; i < PageDesign.most; i++) {
      await designs.save(
        name: 'Design $i',
        paper: const PagePaper(),
        width: 100,
        height: 100,
      );
    }

    final more = await designs.save(
      name: 'One more',
      paper: const PagePaper(),
      width: 100,
      height: 100,
    );

    expect(more, isNull);
    expect(await designs.designs(), hasLength(PageDesign.most));
  });

  test('backs designs up and adds those missing back', () async {
    final design = await saveCornell();
    final backup = await designs.toJson();

    await designs.delete(design.id);
    final kept = (await designs.save(
      name: 'Kept',
      paper: const PagePaper(),
      width: 100,
      height: 100,
    ))!;
    await designs.restore(backup);
    await designs.restore(backup);

    expect((await designs.designs()).map((design) => design.name), [
      'Kept',
      'Cornell notes',
    ]);
    expect((await designs.content(design.id)).images, hasLength(1));
    expect((await designs.content(kept.id)).strokes, isEmpty);
  });

  test("leaves out a backup's pictures that can't be shown", () async {
    final design = await saveCornell();
    final backup =
        jsonDecode(jsonEncode(await designs.toJson())) as Map<String, Object?>;
    final content = (backup['content']! as Map)[design.id] as Map;
    final files = content['files'] as Map<String, Object?>;
    final file = files.values.single! as Map<String, Object?>;
    for (final bytes in [
      base64Encode(fakeImage(60000, 60000)),
      base64Encode(utf8.encode('<svg onload="alert(1)"/>')),
      'not base64',
      '',
      7,
    ]) {
      await designs.delete(design.id);
      files.updateAll((_, _) => {...file, 'bytes': bytes});
      await designs.restore(backup);

      final restored = await designs.content(design.id);
      expect(restored.files, isEmpty, reason: '$bytes');
      expect(restored.strokes, hasLength(1));
    }
  });

  test('reads damaged designs as none', () async {
    await db
        .into(db.settings)
        .insertOnConflictUpdate(
          const SettingRow(key: PageDesignRepository.listKey, value: '[{'),
        );
    await db
        .into(db.settings)
        .insertOnConflictUpdate(
          SettingRow(
            key: PageDesignRepository.contentKey('a'),
            value: '{"strokes": 3}',
          ),
        );

    expect(await designs.designs(), isEmpty);
    expect((await designs.content('a')).strokes, isEmpty);
  });
}
