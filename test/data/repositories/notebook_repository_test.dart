import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/notebook_repository.dart';
import 'package:lockin_z/domain/models/notebook.dart';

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

  test('uses the default name when the name is blank', () async {
    final notebook = await repository.createNotebook('   ');

    expect(notebook.title, Notebook.defaultTitle);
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
  });
}
