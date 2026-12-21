import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/database/kept_files.dart';
import 'package:lockin_z/data/repositories/notebook_repository.dart';
import 'package:lockin_z/data/repositories/page_repository.dart';
import 'package:lockin_z/data/repositories/version_repository.dart';
import 'package:lockin_z/domain/models/notebook.dart';
import 'package:lockin_z/domain/models/notebook_version.dart';
import 'package:lockin_z/domain/models/page_change.dart';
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

  Future<void> draw() async {
    strokes++;
    await pages.applyChange(
      PageChange(
        addedStrokes: [
          Stroke(
            id: '01936f1e-0000-7000-8000-${'$strokes'.padLeft(12, '0')}',
            pageId: pageId,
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

    await versions.restore(first.id);

    expect(await strokeCount(), 1);
    expect((await pages.getPages(notebook.id)).single.id, pageId);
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
    expect(list.length, lessThanOrEqualTo(VersionRepository.maxPerNotebook));
    final lastDay = list.where(
      (version) => now.difference(version.savedAt) < const Duration(days: 1),
    );
    expect(lastDay, hasLength(12));
  });

  test('versions go with their notebook', () async {
    await versions.saveIfChanged(notebook.id);
    await NotebookRepository(db).deleteNotebook(notebook.id);

    expect(await db.select(db.notebookVersions).get(), isEmpty);
    expect(await filesKeptForHistory(db), isEmpty);
  });
}
