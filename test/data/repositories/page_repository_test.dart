import 'package:drift/drift.dart' show Variable;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/image_repository.dart';
import 'package:lockin_z/data/repositories/notebook_repository.dart';
import 'package:lockin_z/data/repositories/page_repository.dart';
import 'package:lockin_z/domain/models/notebook.dart';
import 'package:lockin_z/domain/models/notebook_page.dart';
import 'package:lockin_z/domain/models/page_change.dart';
import 'package:lockin_z/domain/models/page_image.dart';
import 'package:lockin_z/domain/models/page_text.dart';
import 'package:lockin_z/domain/models/stroke.dart';

import '../../helpers/images.dart';

void main() {
  late AppDatabase db;
  late NotebookRepository notebooks;
  late PageRepository pages;
  late DateTime now;
  late Notebook notebook;
  late String pageId;

  Stroke stroke(String id, {required DateTime startedAt, String? on}) => Stroke(
    id: id,
    pageId: on ?? pageId,
    tool: StrokeTool.pen,
    color: 0xFF000000,
    width: 2,
    points: const [
      StrokePoint(x: 1, y: 2, pressure: 0.25),
      StrokePoint(x: 3, y: 4, pressure: 0.75, time: 8),
    ],
    startedAt: startedAt,
  );

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    now = DateTime.utc(2026, 12, 16, 9);
    notebooks = NotebookRepository(db, clock: () => now);
    pages = PageRepository(db, clock: () => now);
    notebook = await notebooks.createNotebook('Biology');
    pageId = (await pages.getPages(notebook.id)).single.id;
  });

  tearDown(() => db.close());

  test('planner pages keep what they print when it changes', () async {
    final planner = await notebooks.createNotebook(
      'Planner',
      planner: PlannerTemplate.book(start: DateTime(2027, 1)),
    );
    final before = await pages.getPages(planner.id);
    const day = DayPageLayout(parts: {DayPart.todo, DayPart.mood});
    now = now.add(const Duration(hours: 1));

    await pages.setTemplates({
      for (final page in before.take(2))
        page.id: page.paper.template!.withDayPages(day, clock24: true),
    });

    final after = await pages.getPages(planner.id);
    expect(
      [for (final page in after) page.paper.template!.clock24],
      [true, true, for (final _ in after.skip(2)) false],
    );
    expect(after[1].paper.template!.day, day);
    expect(after[1].paper.template!.date, before[1].paper.template!.date);
    expect((await notebooks.watchNotebook(planner.id).first)!.updatedAt, now);
  });

  test('a new notebook has one page', () async {
    final page = (await pages.getPages(notebook.id)).single;

    expect(page.notebookId, notebook.id);
    expect(page.position, 0);
  });

  test('saves strokes and returns them in drawing order', () async {
    final first = stroke('b', startedAt: now);
    final second = stroke('a', startedAt: now.add(const Duration(seconds: 1)));

    await pages.applyChange(PageChange(addedStrokes: [second, first]));
    final saved = await pages.getStrokes(pageId);

    expect(saved.map((s) => s.id), ['b', 'a']);
    expect(saved.first.tool, StrokeTool.pen);
    expect(saved.first.points.map((p) => p.pressure), [0.25, 0.75]);
    expect(saved.first.points.last.time, 8);
  });

  test('tape keeps its pattern', () async {
    final washi = Stroke(
      id: 'w',
      pageId: pageId,
      tool: StrokeTool.washi,
      color: 0xFFF8BBD0,
      width: 24,
      points: const [StrokePoint(x: 0, y: 0), StrokePoint(x: 90, y: 0)],
      startedAt: now,
      pattern: 'cats',
    );

    await pages.applyChange(PageChange(addedStrokes: [washi]));
    final saved = (await pages.getStrokes(pageId)).single;

    expect(saved.tool, StrokeTool.washi);
    expect(saved.pattern, 'cats');
    expect(saved.roundEnds, 0);

    final round = Stroke(
      id: 'r',
      pageId: pageId,
      tool: StrokeTool.tape,
      color: 0xFFF8BBD0,
      width: 24,
      points: const [StrokePoint(x: 0, y: 0), StrokePoint(x: 90, y: 0)],
      startedAt: now,
      roundEnds: 0.5,
    );
    await pages.applyChange(PageChange(addedStrokes: [round]));
    expect(
      (await pages.getStrokes(pageId)).firstWhere((s) => s.id == 'r').roundEnds,
      0.5,
    );
  });

  test("a very full page's strokes all come back, in order", () async {
    const count = PageRepository.strokesAtOnce * 2 + 7;
    await pages.applyChange(
      PageChange(
        addedStrokes: [
          // Many started at the same moment, as in a shape or a paste.
          for (var i = count - 1; i >= 0; i--)
            stroke(
              '$i'.padLeft(4, '0'),
              startedAt: now.add(Duration(seconds: i ~/ 50)),
            ),
        ],
      ),
    );

    expect(
      [for (final stroke in await pages.getStrokes(pageId)) stroke.id],
      [for (var i = 0; i < count; i++) '$i'.padLeft(4, '0')],
    );

    // Just as many as are read at a time.
    await pages.applyChange(
      PageChange(
        removedStrokes: [
          for (var i = PageRepository.strokesAtOnce; i < count; i++)
            stroke('$i'.padLeft(4, '0'), startedAt: now),
        ],
      ),
    );
    expect(
      await pages.getStrokes(pageId),
      hasLength(PageRepository.strokesAtOnce),
    );
  });

  test('a whole notebook is read in order, also when it is long', () async {
    for (var position = 1; position < 40; position++) {
      await pages.insertPage(
        NotebookPage(
          id: 'page $position',
          notebookId: notebook.id,
          position: position,
        ),
      );
    }
    Stroke on(String page) => Stroke(
      id: 'ink on $page',
      pageId: page,
      tool: StrokeTool.pen,
      color: 0xFF000000,
      width: 2,
      points: const [StrokePoint(x: 1, y: 2), StrokePoint(x: 3, y: 4)],
      startedAt: now,
    );
    await pages.applyChange(
      PageChange(addedStrokes: [on('page 1'), on('page 39')]),
    );

    final read = await pages.readNotebook(notebook.id).toList();

    expect(
      [for (final (page, _) in read) page.id],
      [
        pageId,
        for (var position = 1; position < 40; position++) 'page $position',
      ],
    );
    expect(
      [
        for (final (page, content) in read)
          if (content.strokes.isNotEmpty) (page.id, content.strokes.single.id),
      ],
      [('page 1', 'ink on page 1'), ('page 39', 'ink on page 39')],
    );
  });

  test('finds tape without reading every stroke', () async {
    final other = await notebooks.createNotebook('Chemistry');
    final elsewhere = (await pages.getPages(other.id)).single.id;
    Stroke tape(
      String id,
      String pageId, {
      StrokeTool tool = StrokeTool.tape,
    }) => Stroke(
      id: id,
      pageId: pageId,
      tool: tool,
      color: 0xFFFFE0A0,
      width: 20,
      points: const [StrokePoint(x: 1, y: 2), StrokePoint(x: 90, y: 2)],
      startedAt: now,
    );
    await pages.applyChange(
      PageChange(
        addedStrokes: [
          tape('a', pageId),
          tape('b', pageId),
          tape('pen', pageId, tool: StrokeTool.pen),
          tape('c', elsewhere),
        ],
      ),
    );

    expect(await pages.getTape(notebook.id), {
      pageId: {'a', 'b'},
    });

    // Through its index, as a big notebook has far too many strokes to look
    // at each.
    final plan = await db
        .customSelect(
          'EXPLAIN QUERY PLAN SELECT page_id, id FROM strokes '
          'WHERE ${AppDatabase.isTapeSql} AND page_id IN '
          '(SELECT id FROM pages WHERE notebook_id = ?)',
          variables: [Variable.withString(notebook.id)],
        )
        .get();
    expect(
      plan.map((row) => row.read<String>('detail')).join('\n'),
      contains('strokes_tape'),
    );
  });

  test("finds the fonts of a notebook's text", () async {
    PageText text(String id, {String? font}) => PageText(
      id: id,
      pageId: pageId,
      content: 'Exam',
      font: font,
      fontSize: 12,
      color: 0xFF000000,
      x: 10,
      y: 10,
      width: 100,
      height: 16,
      addedAt: now,
    );
    await pages.applyChange(
      PageChange(
        addedTexts: [
          text('a', font: 'patrick-hand'),
          text('b', font: 'patrick-hand'),
          text('c', font: 'caveat'),
          text('d'),
        ],
      ),
    );

    expect(await pages.getFonts(notebook.id), {'patrick-hand', 'caveat'});
    final other = await notebooks.createNotebook('Chemistry');
    expect(await pages.getFonts(other.id), isEmpty);
  });

  test('applying the inverse undoes a change', () async {
    final change = PageChange(addedStrokes: [stroke('a', startedAt: now)]);

    await pages.applyChange(change);
    await pages.applyChange(change.inverse);

    expect(await pages.getStrokes(pageId), isEmpty);
  });

  test('saving ink marks the notebook as edited', () async {
    now = now.add(const Duration(minutes: 5));

    await pages.applyChange(
      PageChange(addedStrokes: [stroke('a', startedAt: now)]),
    );

    final edited = await notebooks.watchNotebook(notebook.id).first;
    expect(edited!.updatedAt, now);
  });

  test('deleting a notebook deletes its ink', () async {
    await pages.applyChange(
      PageChange(addedStrokes: [stroke('a', startedAt: now)]),
    );

    await notebooks.deleteNotebook(notebook.id);

    expect(await db.select(db.strokes).get(), isEmpty);
  });

  test('pages start blank and remember their paper', () async {
    expect(
      (await pages.getPages(notebook.id)).single.paper,
      const PagePaper(style: PaperStyle.blank),
    );

    now = now.add(const Duration(minutes: 5));
    await pages.setPaper({pageId}, const PagePaper(style: PaperStyle.grid));

    expect(
      (await pages.getPages(notebook.id)).single.paper,
      const PagePaper(style: PaperStyle.grid),
    );
    final saved = await db.select(db.notebooks).getSingle();
    expect(saved.updatedAt, now);
  });

  test('a page can be bookmarked, renamed and unbookmarked', () async {
    expect((await pages.getPages(notebook.id)).single.bookmark, isNull);

    await pages.setBookmark(pageId, '');
    expect((await pages.getPages(notebook.id)).single.bookmark, '');
    await pages.setBookmark(pageId, 'Exam notes');
    expect((await pages.getPages(notebook.id)).single.bookmark, 'Exam notes');
    await pages.setBookmark(pageId, null);
    expect((await pages.getPages(notebook.id)).single.bookmark, isNull);
  });

  group('images', () {
    const fileId = 'file';

    setUp(() async {
      await db
          .into(db.imageFiles)
          .insert(
            ImageFileRow(
              id: fileId,
              notebookId: notebook.id,
              name: 'Capture.png',
              format: ImageFormat.png,
              createdAt: now,
              updatedAt: now,
            ),
          );
    });

    PageImage image(String id, {required DateTime addedAt}) => PageImage(
      id: id,
      pageId: pageId,
      fileId: fileId,
      x: 10,
      y: 20,
      width: 300,
      height: 200,
      addedAt: addedAt,
    );

    test('saves images and returns them bottom first', () async {
      final bottom = image('b', addedAt: now);
      final top = image('a', addedAt: now.add(const Duration(seconds: 1)));

      await pages.applyChange(PageChange(addedImages: [top, bottom]));
      final saved = await pages.getImages(pageId);

      expect(saved.map((i) => i.id), ['b', 'a']);
      expect(saved.first.fileId, fileId);
      expect(
        (saved.first.x, saved.first.y, saved.first.width, saved.first.height),
        (10, 20, 300, 200),
      );
      expect(saved.first.addedAt, now);
    });

    test('moving an image replaces it, keeping its place', () async {
      final before = image('a', addedAt: now);
      await pages.applyChange(PageChange(addedImages: [before]));
      final after = before.copyWith(x: 50, width: 600, height: 400);

      await pages.applyChange(
        PageChange(addedImages: [after], removedImages: [before]),
      );

      final saved = (await pages.getImages(pageId)).single;
      expect((saved.x, saved.width, saved.height), (50, 600, 400));
      expect(saved.rotation, 0);
      expect(saved.addedAt, now);
    });

    test('keeps how far an image is turned', () async {
      final before = image('a', addedAt: now);
      await pages.applyChange(PageChange(addedImages: [before]));
      final after = before.copyWith(rotation: 1.25);

      await pages.applyChange(
        PageChange(addedImages: [after], removedImages: [before]),
      );

      expect((await pages.getImages(pageId)).single.rotation, 1.25);
    });

    test('changing images marks the notebook as edited', () async {
      now = now.add(const Duration(minutes: 5));

      await pages.applyChange(
        PageChange(addedImages: [image('a', addedAt: now)]),
      );

      final edited = await notebooks.watchNotebook(notebook.id).first;
      expect(edited!.updatedAt, now);
      final page = await db.select(db.pages).getSingle();
      expect(page.updatedAt, now);
    });

    test('undoing removes an image', () async {
      final change = PageChange(addedImages: [image('a', addedAt: now)]);

      await pages.applyChange(change);
      await pages.applyChange(change.inverse);

      expect(await pages.getImages(pageId), isEmpty);
    });

    test('deleting a page or the notebook deletes its images', () async {
      await pages.insertPage(
        NotebookPage(id: 'b', notebookId: notebook.id, position: 1),
      );
      await pages.applyChange(
        PageChange(
          addedImages: [
            image('on a', addedAt: now),
            PageImage(
              id: 'on b',
              pageId: 'b',
              fileId: fileId,
              x: 0,
              y: 0,
              width: 1,
              height: 1,
              addedAt: now,
            ),
          ],
        ),
      );

      await pages.deletePage('b');
      expect(await pages.getImages('b'), isEmpty);
      expect((await pages.getImages(pageId)).single.id, 'on a');

      await notebooks.deleteNotebook(notebook.id);
      expect(await db.select(db.pageImages).get(), isEmpty);
      expect(await db.select(db.imageFiles).get(), isEmpty);
    });
  });

  group('text', () {
    PageText text({String content = 'Mitosis', double y = 5}) => PageText(
      id: 'text',
      pageId: pageId,
      content: content,
      font: 'google:Caveat',
      fontSize: 18,
      color: 0xFF1565C0,
      x: 10,
      y: y,
      width: 200,
      height: 24,
      rotation: 0.5,
      addedAt: now,
    );

    test('is saved, changed, and brought back by undo', () async {
      final before = text();
      final after = text(content: 'Meiosis', y: 60);
      await pages.applyChange(PageChange(addedTexts: [before]));
      final edit = PageChange(addedTexts: [after], removedTexts: [before]);

      await pages.applyChange(edit);
      final edited = (await pages.getTexts(pageId)).single;
      await pages.applyChange(edit.inverse);
      final undone = (await pages.getTexts(pageId)).single;

      expect((edited.content, edited.y), ('Meiosis', 60));
      expect((undone.content, undone.y), ('Mitosis', 5));
      expect(
        (undone.font, undone.fontSize, undone.color, undone.rotation),
        ('google:Caveat', 18, 0xFF1565C0, 0.5),
      );
    });

    test('goes with its notebook, and marks it as edited', () async {
      now = now.add(const Duration(hours: 1));
      await pages.applyChange(PageChange(addedTexts: [text()]));
      expect(
        (await notebooks.watchNotebook(notebook.id).first)!.updatedAt,
        now,
      );

      await notebooks.deleteNotebook(notebook.id);
      expect(await db.select(db.pageTexts).get(), isEmpty);
    });
  });

  group('pages', () {
    NotebookPage page(String id, int position) => NotebookPage(
      id: id,
      notebookId: notebook.id,
      position: position,
      paper: const PagePaper(style: PaperStyle.lined),
    );

    Future<List<(String, int)>> order() async => [
      for (final page in await pages.getPages(notebook.id))
        (page.id, page.position),
    ];

    test('inserting a page moves later pages down', () async {
      await pages.insertPage(page('b', 1));
      await pages.insertPage(page('c', 1));

      expect(await order(), [(pageId, 0), ('c', 1), ('b', 2)]);
      expect(
        (await pages.getPages(notebook.id)).last.paper,
        const PagePaper(style: PaperStyle.lined),
      );
    });

    test('adds a page with what is on it, or neither', () async {
      await db
          .into(db.imageFiles)
          .insert(
            ImageFileRow(
              id: 'file',
              notebookId: notebook.id,
              name: 'Page.jpg',
              format: ImageFormat.jpeg,
              createdAt: now,
              updatedAt: now,
            ),
          );
      PageImage image(String id, String fileId) => PageImage(
        id: id,
        pageId: 'b',
        fileId: fileId,
        x: 0,
        y: 0,
        width: 60,
        height: 80,
        addedAt: now,
      );

      // Its picture is gone, so the page isn't added without it.
      await expectLater(
        pages.insertPage(
          page('b', 0),
          content: PageChange(addedImages: [image('one', 'missing')]),
        ),
        throwsA(anything),
      );
      expect(await order(), [(pageId, 0)]);

      await pages.insertPage(
        page('b', 0),
        content: PageChange(addedImages: [image('one', 'file')]),
      );
      expect(await order(), [('b', 0), (pageId, 1)]);
      expect((await pages.getImages('b')).single.id, 'one');
    });

    test('deleting a page removes its ink and moves later pages up', () async {
      await pages.insertPage(page('b', 1));
      await pages.insertPage(page('c', 2));
      final onB = stroke('on b', startedAt: now);
      await pages.applyChange(
        PageChange(
          addedStrokes: [
            Stroke(
              id: onB.id,
              pageId: 'b',
              tool: onB.tool,
              color: onB.color,
              width: onB.width,
              points: onB.points,
              startedAt: onB.startedAt,
            ),
          ],
        ),
      );

      now = now.add(const Duration(minutes: 5));
      await pages.deletePage('b');

      expect(await order(), [(pageId, 0), ('c', 1)]);
      expect(await pages.getStrokes('b'), isEmpty);
      final saved = await db.select(db.notebooks).getSingle();
      expect(saved.updatedAt, now);
    });

    test('deleting a page that is gone does nothing', () async {
      await pages.deletePage('missing');

      expect(await order(), [(pageId, 0)]);
    });
  });

  test('counts strokes and big pictures without reading them', () async {
    expect(await pages.countInk(notebook.id), {
      pageId: (strokes: 0, photos: 0),
    });
    await pages.insertPage(
      NotebookPage(id: 'second', notebookId: notebook.id, position: 1),
    );
    final other = await notebooks.createNotebook('Chemistry');
    final elsewhere = (await pages.getPages(other.id)).single.id;
    final images = ImageRepository(
      db,
      MemoryImageStore(),
      decoder: FakePictureDecoder(),
    );
    Future<PageImage> picture(String page, double width, double height) async {
      final file = await images.importBytes(
        page == elsewhere ? other.id : notebook.id,
        fakeImage(200, 100),
        name: 'Photo.png',
      );
      return PageImage(
        id: '$page $width',
        pageId: page,
        fileId: file.id,
        x: 0,
        y: 0,
        width: width,
        height: height,
        addedAt: now,
      );
    }

    const half = NotebookPage.a4Height / 2;
    await pages.applyChange(
      PageChange(
        addedStrokes: [
          stroke('a', startedAt: now),
          stroke('b', startedAt: now),
          stroke('c', startedAt: now, on: 'second'),
          stroke('d', startedAt: now, on: elsewhere),
        ],
        addedImages: [
          await picture(pageId, NotebookPage.a4Width, half),
          await picture('second', NotebookPage.a4Width, half),
          // A small one, such as a sticker.
          await picture('second', 60, 60),
          await picture(elsewhere, NotebookPage.a4Width, half),
        ],
      ),
    );

    expect(await pages.countInk(notebook.id), {
      pageId: (strokes: 2, photos: 1),
      'second': (strokes: 1, photos: 1),
    });
  });

  test('pages keep their size', () async {
    await pages.insertPage(
      NotebookPage(
        id: 'slide',
        notebookId: notebook.id,
        position: 1,
        width: 720,
        height: 540,
      ),
    );

    final saved = await pages.getPages(notebook.id);
    expect(
      (saved.first.width, saved.first.height),
      (NotebookPage.a4Width, NotebookPage.a4Height),
    );
    expect((saved.last.width, saved.last.height), (720, 540));
  });
}
