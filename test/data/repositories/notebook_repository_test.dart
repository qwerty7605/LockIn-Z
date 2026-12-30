import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/notebook_repository.dart';
import 'package:lockin_z/data/repositories/page_repository.dart';
import 'package:lockin_z/domain/models/notebook.dart';
import 'package:lockin_z/domain/models/notebook_page.dart';
import 'package:lockin_z/domain/models/notebook_start.dart';

void main() {
  late AppDatabase db;
  late NotebookRepository repository;
  late DateTime now;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    now = DateTime.utc(2026, 12, 16, 9);
    repository = NotebookRepository(db, clock: () => now);
  });

  tearDown(() => db.close());

  test('creates a notebook with one blank page', () async {
    final notebook = await repository.createNotebook('  Biology  ');

    expect(notebook.title, 'Biology');
    expect(notebook.createdAt, now);
    expect(notebook.updatedAt, now);
    final page = (await db.select(db.pages).get()).single;
    expect(page.notebookId, notebook.id);
    expect(page.position, 0);
  });

  test("knows a notebook's last page", () async {
    final notebook = await repository.createNotebook('Biology');
    await repository.createNotebook('Chemistry');
    final pages = PageRepository(db);
    final first = (await pages.getPages(notebook.id)).single;
    expect(await repository.lastPageOf(notebook.id), first.id);

    await pages.insertPage(
      NotebookPage(id: 'last', notebookId: notebook.id, position: 1),
    );
    await pages.insertPage(
      NotebookPage(id: 'middle', notebookId: notebook.id, position: 1),
    );
    expect(await repository.lastPageOf(notebook.id), 'last');
    expect(await repository.lastPageOf('missing'), isNull);
  });

  test(
    "a notebook's first page starts with the paper and size given",
    () async {
      const paper = PagePaper(
        style: PaperStyle.hexagons,
        spacing: 7,
        color: 0xFFFFF8E7,
        lineColor: 0xFF757575,
      );
      final notebook = await repository.createNotebook(
        'Chemistry',
        start: const NotebookStart(
          paper: paper,
          size: PageSize.a5,
          sideways: true,
        ),
      );
      final page = (await PageRepository(db).getPages(notebook.id)).single;

      expect(page.paper, paper);
      expect(
        (page.width, page.height),
        (PageSize.a5.height, PageSize.a5.width),
      );
    },
  );

  test('creates a planner with a printed page for each part', () async {
    final book = PlannerTemplate.book(start: DateTime(2027, 1));
    final notebook = await repository.createNotebook(
      'Planner 2027',
      planner: book,
    );
    final pages = await PageRepository(db).getPages(notebook.id);

    expect(pages.map((page) => page.paper.template), book);
    expect(pages.first.width, NotebookPage.a4Width);
    expect(pages.map((page) => page.position), [
      for (var i = 0; i < book.length; i++) i,
    ]);
  });

  test('uses the default name when the name is blank', () async {
    final notebook = await repository.createNotebook('   ');

    expect(notebook.title, Notebook.defaultTitle);
  });

  test('numbers the ones without a name, so they can be told apart', () async {
    final titles = <String>[];
    Future<Notebook> add(String title) async {
      final notebook = await repository.createNotebook(title);
      titles.add(notebook.title);
      return notebook;
    }

    await add('');
    final second = await add('');
    await add(' ');
    expect(titles, [
      'Untitled notebook',
      'Untitled notebook (2)',
      'Untitled notebook (3)',
    ]);
    // A number that's free again, and a name the user typed stays as it is.
    await repository.deleteNotebook(second.id);
    await add('');
    await add('Untitled notebook');
    expect(titles.skip(3), ['Untitled notebook (2)', 'Untitled notebook']);
  });

  test('lists notebooks most recently edited first', () async {
    final biology = await repository.createNotebook('Biology');
    now = now.add(const Duration(minutes: 1));
    await repository.createNotebook('Chemistry');
    now = now.add(const Duration(minutes: 1));
    await repository.renameNotebook(biology.id, 'Biology 101');

    final notebooks = await repository.watchNotebooks().first;

    expect(notebooks.map((n) => n.title), ['Biology 101', 'Chemistry']);
    expect(notebooks.first.updatedAt, now);
  });

  test('deleting a notebook deletes its pages', () async {
    final notebook = await repository.createNotebook('Biology');

    await repository.deleteNotebook(notebook.id);

    expect(await repository.watchNotebooks().first, isEmpty);
    expect(await db.select(db.pages).get(), isEmpty);
  });

  test('watchNotebook emits null for a missing notebook', () async {
    expect(await repository.watchNotebook('missing').first, isNull);
    expect(await repository.hasNotebook('missing'), isFalse);
  });

  test('Recently deleted hides notebooks, gives them back, and deletes '
      'them for good after 30 days', () async {
    final biology = await repository.createNotebook('Biology');
    final chemistry = await repository.createNotebook('Chemistry');

    await repository.moveToBin(biology.id);
    expect(
      [for (final n in await repository.watchNotebooks().first) n.title],
      ['Chemistry'],
    );
    expect(
      [for (final n in await repository.watchBin().first) n.notebook.title],
      ['Biology'],
    );

    await repository.restoreFromBin(biology.id);
    expect(await repository.watchNotebooks().first, hasLength(2));
    expect(await repository.watchBin().first, isEmpty);

    await repository.moveToBin(biology.id);
    now = now.add(const Duration(days: 20));
    await repository.moveToBin(chemistry.id);
    now = now.add(const Duration(days: 11));
    expect(await repository.emptyBin(), [biology.id]);
    expect(
      [for (final n in await repository.watchBin().first) n.notebook.title],
      ['Chemistry'],
    );
    expect(await db.select(db.pages).get(), hasLength(1));

    expect(await repository.emptyBin(all: true), [chemistry.id]);
    expect(await db.select(db.notebooks).get(), isEmpty);
  });
}
