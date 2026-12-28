import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/database/notebook_data.dart';
import 'package:lockin_z/data/repositories/notebook_repository.dart';
import 'package:lockin_z/data/repositories/page_repository.dart';
import 'package:lockin_z/data/services/page_content_json.dart';
import 'package:lockin_z/domain/models/notebook.dart';
import 'package:lockin_z/domain/models/notebook_page.dart';
import 'package:lockin_z/domain/models/page_change.dart';
import 'package:lockin_z/domain/models/page_link.dart';
import 'package:lockin_z/domain/models/page_text.dart';
import 'package:uuid/uuid.dart';

void main() {
  late AppDatabase db;
  late PageRepository pages;
  late Notebook notebook;
  late List<String> ids;
  late PageLink toPage;
  late PageLink elsewhere;

  PageText linkText(PageLink link) => PageText(
    id: const Uuid().v7(),
    pageId: ids.first,
    content: 'Go',
    fontSize: 12,
    color: 0xFF000000,
    x: 10,
    y: 10,
    width: 50,
    height: 16,
    link: link,
    addedAt: DateTime.utc(2026, 12, 28),
  );

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    pages = PageRepository(db);
    final notebooks = NotebookRepository(db);
    notebook = await notebooks.createNotebook('Biology');
    final other = await notebooks.createNotebook('Chemistry');
    await pages.insertPage(
      NotebookPage(id: const Uuid().v7(), notebookId: notebook.id, position: 1),
    );
    ids = [for (final page in await pages.getPages(notebook.id)) page.id];
    toPage = PageLink(notebookId: notebook.id, pageId: ids.last);
    elsewhere = PageLink(notebookId: other.id);
    await pages.applyChange(
      PageChange(addedTexts: [linkText(toPage), linkText(elsewhere)]),
    );
  });
  tearDown(() => db.close());

  Future<NotebookData> read() async => NotebookData.read(
    db,
    await (db.select(
      db.notebooks,
    )..where((row) => row.id.equals(notebook.id))).getSingle(),
    withAudio: const {},
  );

  Future<Set<PageLink?>> linksOn(String pageId) async => {
    for (final text in await pages.getTexts(pageId)) text.link,
  };

  test('links are kept, also in files and saved undo steps', () async {
    expect(await linksOn(ids.first), {toPage, elsewhere});
    final data = await read();
    final again = NotebookData.fromJson(data.toJson(), notebook.id);
    expect(
      {for (final text in again.pages.first.texts) text.link},
      {'$toPage', '$elsewhere'},
    );
    final change = PageChange(addedTexts: [linkText(toPage)]);
    expect(
      pageChangeFromJson(pageChangeToJson(change)).addedTexts.single.link,
      toPage,
    );
  });

  test("a copy's links lead to its own pages", () async {
    final data = await read();
    final copy = data.copy(newId: const Uuid().v7, title: 'Biology (2)');
    await copy.insert(db, withAudio: const {});
    final copied = [
      for (final page in await pages.getPages(copy.notebook.id)) page.id,
    ];
    expect(copied, hasLength(2));
    expect(copied.toSet().intersection(ids.toSet()), isEmpty);
    expect(await linksOn(copied.first), {
      PageLink(notebookId: copy.notebook.id, pageId: copied.last),
      elsewhere,
    });
    // The notebook's own stay.
    expect(await linksOn(ids.first), {toPage, elsewhere});
  });

  test('says where a page is now', () async {
    expect(await pages.placeOf(toPage), (notebookId: notebook.id, index: 1));
    await pages.reorderPages(notebook.id, ids.reversed.toList());
    expect(await pages.placeOf(toPage), (notebookId: notebook.id, index: 0));
    await pages.deletePage(ids.last);
    expect(await pages.placeOf(toPage), isNull);

    expect((await pages.placeOf(elsewhere))?.index, 0);
    await NotebookRepository(db).moveToBin(elsewhere.notebookId);
    expect(await pages.placeOf(elsewhere), isNull);
  });
}
