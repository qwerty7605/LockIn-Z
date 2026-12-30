import 'dart:ui' show PointerDeviceKind;

import 'package:drift/native.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/handwriting_repository.dart';
import 'package:lockin_z/data/repositories/image_repository.dart';
import 'package:lockin_z/data/repositories/notebook_repository.dart';
import 'package:lockin_z/data/repositories/page_design_repository.dart';
import 'package:lockin_z/data/repositories/page_repository.dart';
import 'package:lockin_z/data/repositories/pdf_repository.dart';
import 'package:lockin_z/data/repositories/settings_repository.dart';
import 'package:lockin_z/data/repositories/sticker_repository.dart';
import 'package:lockin_z/domain/models/notebook_page.dart';
import 'package:lockin_z/domain/models/page_change.dart';
import 'package:lockin_z/domain/models/page_text.dart';
import 'package:lockin_z/domain/models/stroke.dart';
import 'package:lockin_z/domain/models/tool_preferences.dart';
import 'package:lockin_z/ui/editor/ink/ink_pointer.dart';
import 'package:lockin_z/ui/editor/view_models/editor_view_model.dart';
import 'package:lockin_z/ui/editor/view_models/page_ink.dart';

import '../../helpers/fonts.dart';
import '../../helpers/handwriting.dart';
import '../../helpers/images.dart';
import '../../helpers/pdf.dart';
import '../../helpers/recording.dart';

/// A page repository that can't read some pages.
class _BrokenPages extends PageRepository {
  _BrokenPages(super.db, this.broken);

  final Set<String> broken;

  @override
  Future<PageContent> getContent(String pageId) {
    if (broken.contains(pageId)) throw StateError("Can't be read");
    return super.getContent(pageId);
  }
}

/// Only the pages around the one in view, and those on screen, hold what's
/// on them: the rest is read when it's needed.
void main() {
  // For the app's font.
  TestWidgetsFlutterBinding.ensureInitialized();

  const pageCount = 60;
  late AppDatabase db;
  late PageRepository pages;
  late String notebookId;

  /// The ID of the page at [index].
  String id(int index) => 'page $index';

  Stroke line(
    String id,
    String pageId, {
    StrokeTool tool = StrokeTool.pen,
    double y = 10,
    int second = 0,
  }) => Stroke(
    id: id,
    pageId: pageId,
    tool: tool,
    color: 0xFF000000,
    width: 2,
    points: [
      StrokePoint(x: 10, y: y),
      StrokePoint(x: 60, y: y, time: 16),
    ],
    startedAt: DateTime.utc(2026, 1, 1, 0, 0, second),
  );

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    pages = PageRepository(db);
    final notebooks = NotebookRepository(db);
    notebookId = (await notebooks.createNotebook('Biology')).id;
    final first = (await pages.getPages(notebookId)).single;
    for (var index = 0; index < pageCount; index++) {
      await pages.insertPage(
        NotebookPage(id: id(index), notebookId: notebookId, position: index),
      );
    }
    await pages.deletePage(first.id);
    await pages.applyChange(
      PageChange(
        addedStrokes: [
          for (var index = 0; index < pageCount; index++)
            line('ink $index', id(index)),
          for (final index in [2, 50])
            line('tape $index', id(index), tool: StrokeTool.tape, second: 1),
        ],
        addedTexts: [
          PageText(
            id: 'text',
            pageId: id(50),
            content: 'Mitosis',
            fontSize: 12,
            color: 0xFF000000,
            x: 10,
            y: 100,
            width: 100,
            height: 16,
            addedAt: DateTime.utc(2026),
          ),
        ],
      ),
    );
  });

  tearDown(() => db.close());

  Future<EditorViewModel> open({
    int? openAt,
    FakePdfWriter? pdfWriter,
    PageRepository? pageRepository,
  }) async {
    final images = ImageRepository(
      db,
      MemoryImageStore(),
      decoder: FakePictureDecoder(),
    );
    final viewModel = EditorViewModel(
      notebookRepository: NotebookRepository(db),
      pageRepository: pageRepository ?? pages,
      pdfRepository: PdfRepository(
        db,
        MemoryPdfStore(),
        writer: pdfWriter ?? FakePdfWriter(),
      ),
      recordingRepository: FakeRecordingParts().repository(db),
      imageRepository: images,
      stickerRepository: StickerRepository(
        db,
        MemoryImageStore(),
        decoder: FakePictureDecoder(),
      ),
      fontRepository: fakeFonts(),
      handwritingRepository: HandwritingRepository(
        reader: FakeHandwritingReader(),
      ),
      settingsRepository: SettingsRepository(db),
      designRepository: PageDesignRepository(db),
      notebookId: notebookId,
      openAt: openAt,
    );
    addTearDown(viewModel.dispose);
    await viewModel.ready;
    return viewModel;
  }

  /// Adds 40 long lines to the page at [index], which take a while to read.
  Future<void> fill(int index) => pages.applyChange(
    PageChange(
      addedStrokes: [
        for (var i = 0; i < 40; i++)
          Stroke(
            id: 'long $i',
            pageId: id(index),
            tool: StrokeTool.pen,
            color: 0xFF000000,
            width: 2,
            points: [
              for (var k = 0; k < 400; k++)
                StrokePoint(x: k.toDouble(), y: i * 10, time: k * 8),
            ],
            startedAt: DateTime.utc(2026, 1, 2),
          ),
      ],
    ),
  );

  /// Waits until [ready], for at most a second or so.
  Future<void> until(bool Function() ready) async {
    for (var tries = 0; !ready() && tries < 200; tries++) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    expect(ready(), isTrue);
  }

  /// The indexes of the pages holding what's on them.
  Set<int> loaded(EditorViewModel viewModel) => {
    for (final (index, page) in viewModel.pages.indexed)
      if (page.isLoaded) index,
  };

  /// Goes to the page at [index], and waits until those around it are read.
  Future<PageInk> goTo(EditorViewModel viewModel, int index) async {
    viewModel.setCurrentPage(index);
    await until(
      () => [
        for (
          var i = index - EditorViewModel.pagesReadAhead;
          i <= index + EditorViewModel.pagesReadAhead;
          i++
        )
          if (i >= 0 && i < viewModel.pages.length) viewModel.pages[i],
      ].every((page) => page.isLoaded),
    );
    return viewModel.pages[index];
  }

  List<String> inkOn(PageInk page) => [
    for (final rendered in page.strokes.value) rendered.stroke.id,
  ];

  Future<List<String>> savedOn(EditorViewModel viewModel, int index) async {
    await viewModel.saved;
    return [for (final stroke in await pages.getStrokes(id(index))) stroke.id];
  }

  InkPointer finger(double x, double y, {int ms = 0}) => InkPointer(
    pointer: 1,
    kind: PointerDeviceKind.touch,
    x: x,
    y: y,
    timeStamp: Duration(milliseconds: ms),
  );

  void draw(EditorViewModel viewModel, PageInk page, {double y = 200}) =>
      viewModel
        ..pointerDown(page, finger(10, y))
        ..pointerMove(finger(40, y, ms: 8))
        ..pointerUp(finger(80, y, ms: 16));

  test('opens with the pages around the first, and reads on', () async {
    final viewModel = await open();

    // Enough to show at once, however long the notebook.
    expect(loaded(viewModel), {0, 1, 2});
    expect(viewModel.pages, hasLength(pageCount));
    expect(inkOn(viewModel.pages[1]), ['ink 1']);

    await until(() => loaded(viewModel).length == 4);
    expect(loaded(viewModel), {0, 1, 2, 3});
    expect(inkOn(viewModel.pages[40]), isEmpty);
  });

  test('opens with the pages around the one a link leads to', () async {
    final viewModel = await open(openAt: 40);

    expect(loaded(viewModel), {39, 40, 41});
    expect(inkOn(viewModel.pages[40]), ['ink 40']);
  });

  test('opens at a full page with all of it', () async {
    await fill(40);

    final viewModel = await open(openAt: 40);

    expect(loaded(viewModel), {39, 40, 41});
    expect(inkOn(viewModel.pages[40]), hasLength(41));
  });

  test('opens at a page that is no longer there', () async {
    final viewModel = await open(openAt: 500);

    expect(viewModel.hasError, isFalse);
    await until(() => loaded(viewModel).length == 4);
    expect(loaded(viewModel), {0, 1, 2, 3});
  });

  test('reads the pages around the one gone to', () async {
    final viewModel = await open();

    final page = await goTo(viewModel, 50);

    expect(inkOn(page), ['ink 50', 'tape 50']);
    expect(page.texts.value.single.content, 'Mitosis');
    expect(loaded(viewModel), containsAll([47, 48, 49, 50, 51, 52, 53]));
    expect(loaded(viewModel), isNot(contains(20)));
  });

  test('lets go of the pages needed longest ago', () async {
    final viewModel = await open();
    await goTo(viewModel, 2);

    for (var index = 5; index < pageCount; index++) {
      await goTo(viewModel, index);
    }

    final kept = loaded(viewModel);
    expect(kept, hasLength(EditorViewModel.pagesKept));
    expect(kept, contains(pageCount - 1));
    expect(kept, isNot(contains(0)));
    expect(viewModel.pages.first.strokes.value, isEmpty);
    // It's all still there on the way back.
    expect(inkOn(await goTo(viewModel, 2)), ['ink 2', 'tape 2']);
  });

  test('keeps pages for as long as they are on screen', () async {
    final viewModel = await open();
    final far = viewModel.pages[30];
    viewModel.startShowing(far);
    await until(() => far.isLoaded);
    expect(inkOn(far), ['ink 30']);

    Future<void> goThrough() async {
      for (var index = 34; index < pageCount; index++) {
        await goTo(viewModel, index);
      }
    }

    await goThrough();
    expect(far.isLoaded, isTrue);

    viewModel.stopShowing(far);
    await goTo(viewModel, 3);
    await goThrough();
    expect(far.isLoaded, isFalse);
  });

  test(
    'reads on when a full page is scrolled past before it is read',
    () async {
      await fill(30);
      final viewModel = await open();

      viewModel.setCurrentPage(30);
      await Future<void>.delayed(Duration.zero);
      await goTo(viewModel, 50);
      expect(inkOn(viewModel.pages[50]), ['ink 50', 'tape 50']);
      // A page left half read has nothing on it yet, not half of it.
      expect(viewModel.pages[30].isLoaded, isFalse);
      expect(inkOn(viewModel.pages[30]), isEmpty);

      expect(inkOn(await goTo(viewModel, 30)), hasLength(41));
    },
  );

  test('undoes and redoes on a page that was let go of', () async {
    final viewModel = await open();
    draw(viewModel, viewModel.pages.first);
    final drawn = inkOn(viewModel.pages.first).last;
    for (var index = 5; index < pageCount; index++) {
      await goTo(viewModel, index);
    }
    expect(viewModel.pages.first.isLoaded, isFalse);

    viewModel.undo();
    expect(await savedOn(viewModel, 0), ['ink 0']);
    expect(inkOn(await goTo(viewModel, 0)), ['ink 0']);

    viewModel.redo();
    expect(inkOn(viewModel.pages.first), ['ink 0', drawn]);
    expect(await savedOn(viewModel, 0), ['ink 0', drawn]);
  });

  test('ink drawn while its page is read shows, once', () async {
    final viewModel = await open();
    final page = viewModel.pages[30];

    viewModel.setCurrentPage(30);
    draw(viewModel, page, y: 200);
    draw(viewModel, page, y: 300);
    expect(page.isLoaded, isFalse);
    expect(page.strokes.value, hasLength(2));
    final drawn = inkOn(page);
    await until(() => page.isLoaded);

    expect(inkOn(page), ['ink 30', ...drawn]);
    expect(await savedOn(viewModel, 30), ['ink 30', ...drawn]);

    viewModel.undo();
    expect(inkOn(page), ['ink 30', drawn.first]);
  });

  test('ink picked while its page is read stays picked, once', () async {
    final viewModel = await open();
    final page = viewModel.pages[30];

    viewModel.setCurrentPage(30);
    draw(viewModel, page);
    final drawn = inkOn(page).single;
    viewModel
      ..setTool(EditorTool.lasso)
      ..pointerDown(page, finger(0, 180))
      ..pointerMove(finger(100, 180, ms: 8))
      ..pointerMove(finger(100, 220, ms: 16))
      ..pointerMove(finger(0, 220, ms: 24))
      ..pointerUp(finger(0, 181, ms: 32));
    expect(page.selection.value!.strokes.single.stroke.id, drawn);
    expect(page.isLoaded, isFalse);
    await until(() => page.isLoaded);

    expect(inkOn(page), ['ink 30']);
    expect(page.selection.value!.strokes.single.stroke.id, drawn);
    viewModel.deleteSelection();
    expect(inkOn(page), ['ink 30']);
    expect(await savedOn(viewModel, 30), ['ink 30']);
    viewModel.undo();
    expect(inkOn(page), ['ink 30', drawn]);
  });

  test('erasing goes on as its page is read', () async {
    final viewModel = await open();
    final page = viewModel.pages[30];

    viewModel.setCurrentPage(30);
    draw(viewModel, page);
    viewModel
      ..setTool(EditorTool.eraser)
      ..setEraseWholeStrokes(true)
      ..pointerDown(page, finger(40, 200));
    expect(page.strokes.value, isEmpty);
    expect(page.isLoaded, isFalse);
    await until(() => page.isLoaded);

    // What it has rubbed out doesn't come back.
    expect(inkOn(page), ['ink 30']);
    viewModel.pointerUp(finger(40, 200, ms: 16));
    expect(await savedOn(viewModel, 30), ['ink 30']);
  });

  test('tape on pages far away can be shown under, and covered', () async {
    final viewModel = await open();
    expect(viewModel.hasTape, isTrue);
    expect(viewModel.anyTapeShownThrough, isFalse);

    viewModel.showThroughAllTape(true);

    expect(viewModel.anyTapeShownThrough, isTrue);
    final page = await goTo(viewModel, 50);
    expect(page.shownThrough.value, {'tape 50'});
    viewModel.showThroughAllTape(false);
    expect(viewModel.anyTapeShownThrough, isFalse);

    // Without the pages that have it, there's none left.
    viewModel.deletePages([viewModel.pages[2], page]);
    expect(viewModel.hasTape, isFalse);
  });

  test('exports every page, and reads those it has let go of', () async {
    final writer = FakePdfWriter();
    final viewModel = await open(pdfWriter: writer);
    draw(viewModel, viewModel.pages.first);
    viewModel.showThroughAllTape(true);

    await viewModel.exportPdf();

    final written = writer.writes.single.pages;
    expect(written, hasLength(pageCount));
    expect(written.first.ink, hasLength(2));
    expect(written[30].ink, hasLength(1));
    // The tape that shows what's under it is left out.
    expect(written[50].ink, hasLength(1));
    expect(written[50].texts, hasLength(1));
    // Exporting doesn't fill the memory with them.
    expect(loaded(viewModel), isNot(contains(30)));
  });

  test('a page deleted while it is read stays deleted', () async {
    final viewModel = await open();
    final page = viewModel.pages[30];

    viewModel
      ..setCurrentPage(30)
      ..deletePage(page);
    await goTo(viewModel, 30);

    expect(viewModel.pages, hasLength(pageCount - 1));
    expect(inkOn(viewModel.pages[30]), ['ink 31']);
  });

  test("says which page it couldn't read, and shows the others", () async {
    final errors = <Object>[];
    final report = FlutterError.onError;
    FlutterError.onError = (details) => errors.add(details.exception);
    addTearDown(() => FlutterError.onError = report);
    final broken = {id(30)};
    final viewModel = await open(pageRepository: _BrokenPages(db, broken));
    final page = viewModel.pages[30];

    viewModel.setCurrentPage(30);
    await until(() => viewModel.pages[33].isLoaded);
    FlutterError.onError = report;

    expect(errors.single, isStateError);
    expect(page.unreadable.value, isTrue);
    expect(inkOn(viewModel.pages[31]), ['ink 31']);
    expect(viewModel.hasError, isFalse);

    // It's tried again when it next comes into view.
    broken.clear();
    viewModel.startShowing(page);
    await until(() => page.isLoaded);
    expect(page.unreadable.value, isFalse);
    expect(inkOn(page), ['ink 30']);
  });
}
