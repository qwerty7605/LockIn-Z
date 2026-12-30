import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/database/kept_files.dart';
import 'package:lockin_z/data/database/notebook_data.dart';
import 'package:lockin_z/data/database/version_copies.dart';
import 'package:lockin_z/data/repositories/notebook_repository.dart';
import 'package:lockin_z/data/repositories/page_repository.dart';
import 'package:lockin_z/data/repositories/version_repository.dart';
import 'package:lockin_z/domain/models/notebook.dart';
import 'package:lockin_z/domain/models/notebook_page.dart';
import 'package:lockin_z/domain/models/notebook_version.dart';
import 'package:lockin_z/domain/models/page_change.dart';
import 'package:lockin_z/domain/models/page_image.dart';
import 'package:lockin_z/domain/models/page_text.dart';
import 'package:lockin_z/domain/models/stroke.dart';

import '../../helpers/images.dart';
import '../../helpers/pdf.dart';
import '../../helpers/recording.dart';

void main() {
  late AppDatabase db;
  late PageRepository pages;
  late VersionRepository versions;
  late Notebook notebook;
  late String pageId;
  late DateTime now;
  var strokes = 0;

  Future<void> draw([String? onPage]) async {
    strokes++;
    await pages.applyChange(
      PageChange(
        addedStrokes: [
          Stroke(
            id: '01936f1e-0000-7000-8000-${'$strokes'.padLeft(12, '0')}',
            pageId: onPage ?? pageId,
            tool: StrokeTool.pen,
            color: 0xFF000000,
            width: 2,
            points: const [
              StrokePoint(x: 1, y: 2, pressure: 0.5),
              StrokePoint(x: 3, y: 4, pressure: 0.5, time: 8),
            ],
            startedAt: DateTime.now().toUtc(),
          ),
        ],
      ),
    );
  }

  Future<int> strokeCount() async => (await db.select(db.strokes).get()).length;

  Future<List<NotebookVersion>> saved() =>
      versions.watchVersions(notebook.id).first;

  /// Adds an empty page after the first, and returns its ID.
  Future<String> addPage() async {
    const id = '01936f1e-0000-7000-8000-0000000000aa';
    await pages.insertPage(
      NotebookPage(id: id, notebookId: notebook.id, position: 1),
    );
    return id;
  }

  /// Which pages the versions' copies are of, oldest copy first.
  Future<List<String>> copiedPages() async => [
    for (final row in await (db.select(
      db.versionPages,
    )..orderBy([(row) => OrderingTerm(expression: row.id)])).get())
      row.pageId,
  ];

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    pages = PageRepository(db);
    now = DateTime.now().toUtc();
    strokes = 0;
    versions = VersionRepository(
      db,
      MemoryPdfStore(),
      MemoryImageStore(),
      MemoryRecordingStore(),
      clock: () => now,
    );
    notebook = await NotebookRepository(db).createNotebook('Biology');
    pageId = (await pages.getPages(notebook.id)).single.id;
  });

  tearDown(() => db.close());

  test('saves a version only when the notebook changed', () async {
    expect(await versions.saveIfChanged(notebook.id), isTrue);
    expect(await versions.saveIfChanged(notebook.id), isFalse);

    await draw();
    // Too soon after the last one, unless asked for.
    expect(await versions.saveIfChanged(notebook.id), isFalse);
    expect(await versions.saveIfChanged(notebook.id, always: true), isTrue);

    await draw();
    now = now.add(VersionRepository.gap);
    expect(await versions.saveIfChanged(notebook.id), isTrue);

    final list = await saved();
    expect(list, hasLength(3));
    expect(list.first.title, 'Biology');
    expect(list.first.pageCount, 1);
    expect(list.first.savedAt.isAfter(list.last.savedAt), isTrue);
  });

  test('saves one version when asked twice at once', () async {
    final asked = [
      versions.saveIfChanged(notebook.id, always: true),
      versions.saveIfChanged(notebook.id, always: true),
    ];

    expect(await Future.wait(asked), [isTrue, isFalse]);
    expect(await saved(), hasLength(1));
  });

  test('a change made while a copy is made is saved next time', () async {
    await draw();
    final saving = versions.saveIfChanged(notebook.id);
    await draw();
    expect(await saving, isTrue);

    final savedAgain = await versions.saveIfChanged(notebook.id, always: true);
    await versions.restore((await saved()).last.id);

    // Saved again only if the first copy missed the second stroke.
    expect(savedAgain, await strokeCount() == 1);
  });

  test('brings a version back, after saving the notebook as it is', () async {
    await draw();
    await versions.saveIfChanged(notebook.id);
    final first = (await saved()).single;
    await draw();
    await draw();
    expect(await strokeCount(), 3);
    await db
        .into(db.undoHistories)
        .insert(
          UndoHistoriesCompanion.insert(
            notebookId: notebook.id,
            data: Uint8List(0),
            files: '[]',
            updatedAt: now,
          ),
        );

    await versions.restore(first.id);

    expect(await strokeCount(), 1);
    expect((await pages.getPages(notebook.id)).single.id, pageId);
    // Undo would take back changes the version doesn't have.
    expect(await db.select(db.undoHistories).get(), isEmpty);
    final list = await saved();
    expect(list, hasLength(2));
    // The newer one is the notebook as it was before.
    await versions.restore(list.first.id);
    expect(await strokeCount(), 3);
  });

  test('opens a version as a new notebook', () async {
    await draw();
    await versions.saveIfChanged(notebook.id);
    await draw();

    final copy = await versions.restoreAsCopy(
      (await saved()).single.id,
      title: 'Biology (old)',
    );

    expect(copy.id, isNot(notebook.id));
    expect(copy.title, 'Biology (old)');
    final copyPage = (await pages.getPages(copy.id)).single;
    expect(await pages.getStrokes(copyPage.id), hasLength(1));
    expect(await pages.getStrokes(pageId), hasLength(2));
  });

  test('keeps fewer versions as they get older', () async {
    // Copies made right here: this is about which versions are kept, and
    // 480 copies made on threads of their own take too long for a test.
    final inPlace = VersionRepository(
      db,
      MemoryPdfStore(),
      MemoryImageStore(),
      MemoryRecordingStore(),
      clock: () => now,
      inBackground: false,
    );
    final start = now;
    // One every two hours, for 40 days.
    for (var hour = 0; hour < 40 * 24; hour += 2) {
      now = start.add(Duration(hours: hour));
      await draw();
      await inPlace.saveIfChanged(notebook.id);
    }

    final list = await saved();
    expect(list.length, lessThanOrEqualTo(VersionCopies.maxPerNotebook));
    final lastDay = list.where(
      (version) => now.difference(version.savedAt) < const Duration(days: 1),
    );
    expect(lastDay, hasLength(12));
  });

  test('keeps a page once for all the versions it is the same in', () async {
    final second = await addPage();
    await draw();
    await versions.saveIfChanged(notebook.id, always: true);
    expect(await copiedPages(), [pageId, second]);

    await draw();
    await versions.saveIfChanged(notebook.id, always: true);
    expect(await copiedPages(), [pageId, second, pageId]);

    // A new title, or pages in another order, change no page.
    await NotebookRepository(db).renameNotebook(notebook.id, 'Biology 1');
    await pages.reorderPages(notebook.id, [second, pageId]);
    await versions.saveIfChanged(notebook.id, always: true);
    expect(await copiedPages(), hasLength(3));

    final [last, middle, first] = await saved();
    await versions.restore(first.id);
    expect(await strokeCount(), 1);
    expect(await pages.getStrokes(pageId), hasLength(1));
    await versions.restore(last.id);
    expect(await strokeCount(), 2);
    expect(
      [for (final page in await pages.getPages(notebook.id)) page.id],
      [second, pageId],
    );
    await versions.restore(middle.id);
    expect(
      [for (final page in await pages.getPages(notebook.id)) page.id],
      [pageId, second],
    );
    // Going back and forth changed no page either.
    expect(await copiedPages(), hasLength(3));
  });

  test('brings back all there is on a page', () async {
    Future<Object?> onPages() async {
      final data = await NotebookData.read(
        db,
        await db.select(db.notebooks).getSingle(),
        withAudio: const {},
      );
      return (jsonDecode(utf8.decode(data.toJson())) as Map)['pages'];
    }

    await draw();
    await pages.setBookmark(pageId, 'Cells');
    await pages.applyChange(
      PageChange(
        addedTexts: [
          PageText(
            id: '01936f1e-0000-7000-8000-0000000000bb',
            pageId: pageId,
            content: 'Mitochondria',
            fontSize: 12,
            color: 0xFF000000,
            x: 10,
            y: 20,
            width: 100,
            height: 20,
            addedAt: DateTime.utc(2026, 12, 23),
          ),
        ],
      ),
    );
    final before = await onPages();
    await versions.saveIfChanged(notebook.id);
    await pages.applyChange(
      PageChange(
        removedStrokes: await pages.getStrokes(pageId),
        removedTexts: await pages.getTexts(pageId),
      ),
    );
    await pages.setBookmark(pageId, null);
    expect(await onPages(), isNot(before));

    await versions.restore((await saved()).single.id);

    expect(await onPages(), before);
  });

  test('brings back the files its pages show', () async {
    const pdfId = '01936f1e-0000-7000-8000-0000000000c1';
    const imageId = '01936f1e-0000-7000-8000-0000000000c2';
    const pdfPage = '01936f1e-0000-7000-8000-0000000000c3';
    await db
        .into(db.pdfFiles)
        .insert(
          PdfFileRow(
            id: pdfId,
            notebookId: notebook.id,
            name: 'Lecture 3.pdf',
            pageCount: 2,
            createdAt: now,
            updatedAt: now,
          ),
        );
    await pages.insertPage(
      NotebookPage(
        id: pdfPage,
        notebookId: notebook.id,
        position: 1,
        pdf: const PdfPageRef(fileId: pdfId, index: 1),
      ),
    );
    await db
        .into(db.imageFiles)
        .insert(
          ImageFileRow(
            id: imageId,
            notebookId: notebook.id,
            name: 'Cell.png',
            format: ImageFormat.png,
            createdAt: now,
            updatedAt: now,
          ),
        );
    final image = PageImage(
      id: '01936f1e-0000-7000-8000-0000000000c4',
      pageId: pageId,
      fileId: imageId,
      x: 10,
      y: 20,
      width: 30,
      height: 40,
      addedAt: now,
    );
    await pages.applyChange(PageChange(addedImages: [image]));
    await versions.saveIfChanged(notebook.id);

    // Both are deleted, and their files with them.
    await pages.applyChange(PageChange(removedImages: [image]));
    await pages.deletePage(pdfPage);
    await db.delete(db.imageFiles).go();
    await db.delete(db.pdfFiles).go();
    await versions.restore((await saved()).single.id);

    final [first, second] = await pages.getPages(notebook.id);
    expect((await pages.getImages(first.id)).single.fileId, imageId);
    expect(second.pdf, const PdfPageRef(fileId: pdfId, index: 1));
    expect((await db.select(db.pdfFiles).get()).single.name, 'Lecture 3.pdf');

    // Going forward again takes them away.
    await versions.restore((await saved()).first.id);
    expect(await pages.getPages(notebook.id), hasLength(1));
    expect(await db.select(db.imageFiles).get(), isEmpty);
    expect(await db.select(db.pdfFiles).get(), isEmpty);
  });

  test('leaves alone what has not changed since the version', () async {
    final second = await addPage();
    final exam = await db
        .into(db.planItems)
        .insertReturning(
          PlanItemsCompanion.insert(
            id: 'exam',
            title: 'Biology exam',
            kind: 'exam',
            startsAt: now,
            notebookId: Value(notebook.id),
            createdAt: now,
            updatedAt: now,
          ),
        );
    await versions.saveIfChanged(notebook.id);
    await draw();
    for (final id in [pageId, second]) {
      await db
          .into(db.pageWords)
          .insert(
            PageWordsCompanion.insert(
              pageId: id,
              notebookId: notebook.id,
              words: 'cells',
              pageUpdatedAt: now,
              handwritingRead: true,
            ),
          );
    }

    await versions.restore((await saved()).single.id);

    // Only the page that changed is put back, so only its words have to be
    // read again.
    final words = await db.select(db.pageWords).get();
    expect([for (final row in words) row.pageId], [second]);
    // The planner still knows which notebook the exam is about.
    expect(await db.select(db.planItems).getSingle(), exam);
  });

  test('deletes copies of pages once no version has them', () async {
    final second = await addPage();
    await versions.saveIfChanged(notebook.id, always: true);
    await draw();
    await versions.saveIfChanged(notebook.id, always: true);
    expect(await copiedPages(), [pageId, second, pageId]);
    final [last, first] = await saved();

    await versions.delete(first.id);
    expect(await copiedPages(), [second, pageId]);

    await versions.restore(last.id);
    expect(await strokeCount(), 1);
    await versions.deleteAll(notebook.id);
    expect(await saved(), isEmpty);
    expect(await copiedPages(), isEmpty);
    // It can be saved again after.
    expect(await versions.saveIfChanged(notebook.id), isTrue);
    expect(await copiedPages(), hasLength(2));
  });

  test('deletes the versions of one notebook, or of all', () async {
    final other = await NotebookRepository(db).createNotebook('Physics');
    await versions.saveIfChanged(notebook.id);
    await versions.saveIfChanged(other.id);

    await versions.deleteAll(notebook.id);
    expect(await saved(), isEmpty);
    expect(await copiedPages(), hasLength(1));
    expect(await versions.watchVersions(other.id).first, hasLength(1));

    await versions.saveIfChanged(notebook.id);
    await versions.deleteAll();
    expect(await db.select(db.notebookVersions).get(), isEmpty);
    expect(await copiedPages(), isEmpty);
  });

  test('goes on with a save that was cut short', () async {
    await addPage();
    await versions.saveIfChanged(notebook.id);
    // Its pages were copied, but the app closed before the rest was saved.
    await db.delete(db.notebookVersions).go();
    expect(await copiedPages(), hasLength(2));
    await draw();

    await versions.saveIfChanged(notebook.id);

    // Only the page drawn on since was copied, in place of its old copy.
    expect((await copiedPages()).last, pageId);
    expect(await copiedPages(), hasLength(2));
    await versions.restore((await saved()).single.id);
    expect(await strokeCount(), 1);
  });

  test('brings back versions from before pages were kept apart', () async {
    await draw();
    final row = await db.select(db.notebooks).getSingle();
    final whole = await NotebookData.read(db, row, withAudio: const {});
    await db
        .into(db.notebookVersions)
        .insert(
          NotebookVersionsCompanion.insert(
            id: '01936f1e-0000-7000-8000-00000000abcd',
            notebookId: notebook.id,
            title: notebook.title,
            pageCount: 1,
            notebookUpdatedAt: row.updatedAt,
            data: Uint8List.fromList(gzip.encode(whole.toJson())),
            files: jsonEncode([]),
            createdAt: now,
          ),
        );
    await draw();
    final old = (await saved()).single;

    final copy = await versions.restoreAsCopy(old.id, title: 'Old');
    final copyPage = (await pages.getPages(copy.id)).single;
    expect(await pages.getStrokes(copyPage.id), hasLength(1));

    await versions.restore(old.id);
    expect(await strokeCount(), 2);
    expect(await pages.getStrokes(pageId), hasLength(1));
  });

  test('a notebook deleted while it is copied leaves nothing', () async {
    await draw();
    final saving = versions.saveIfChanged(notebook.id);
    await NotebookRepository(db).deleteNotebook(notebook.id);
    await saving;

    expect(await db.select(db.notebookVersions).get(), isEmpty);
    expect(await copiedPages(), isEmpty);
  });

  test('versions go with their notebook', () async {
    await versions.saveIfChanged(notebook.id);
    await NotebookRepository(db).deleteNotebook(notebook.id);

    expect(await db.select(db.notebookVersions).get(), isEmpty);
    expect(await copiedPages(), isEmpty);
    expect(await filesKeptForHistory(db), isEmpty);
  });
}
