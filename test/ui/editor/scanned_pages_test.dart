import 'dart:ui' as ui;

import 'package:drift/native.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/handwriting_repository.dart';
import 'package:lockin_z/data/repositories/image_repository.dart';
import 'package:lockin_z/data/repositories/notebook_repository.dart';
import 'package:lockin_z/data/repositories/page_repository.dart';
import 'package:lockin_z/data/repositories/pdf_repository.dart';
import 'package:lockin_z/data/repositories/photo_repository.dart';
import 'package:lockin_z/data/repositories/scan_repository.dart';
import 'package:lockin_z/data/repositories/settings_repository.dart';
import 'package:lockin_z/data/repositories/sticker_repository.dart';
import 'package:lockin_z/domain/models/notebook_page.dart';
import 'package:lockin_z/domain/models/page_change.dart';
import 'package:lockin_z/domain/models/page_look.dart';
import 'package:lockin_z/domain/models/photo_corners.dart';
import 'package:lockin_z/domain/models/stroke.dart';
import 'package:lockin_z/ui/editor/view_models/editor_view_model.dart';

import '../../helpers/fonts.dart';
import '../../helpers/handwriting.dart';
import '../../helpers/images.dart';
import '../../helpers/pdf.dart';
import '../../helpers/photos.dart';
import '../../helpers/recording.dart';

/// Pages photographed in one go, as the editor adds them to its notebook.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late AppDatabase db;
  late _Pages pages;
  late MemoryImageStore pictures;
  late FakePhotoPicker picker;
  late _Straightener straightener;
  late MemoryScanStore store;
  late ScanRepository scans;
  late String notebookId;
  late List<Object> reported;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    pages = _Pages(db);
    pictures = MemoryImageStore();
    picker = FakePhotoPicker();
    straightener = _Straightener();
    store = MemoryScanStore();
    final settings = SettingsRepository(db);
    scans = ScanRepository(
      PhotoRepository(
        settings,
        picker: picker,
        decoder: FakePictureDecoder(),
        straightener: straightener,
      ),
      settings,
      picker: picker,
      store: store,
      decoder: FakePictureDecoder(),
    );
    notebookId = (await NotebookRepository(db).createNotebook('Biology')).id;
    reported = [];
    final before = FlutterError.onError;
    FlutterError.onError = (details) => reported.add(details.exception);
    addTearDown(() => FlutterError.onError = before);
  });
  tearDown(() => db.close());

  /// The editor on the notebook, which the test closes itself if it's
  /// [closedEarly].
  Future<EditorViewModel> open({bool closedEarly = false}) async {
    final viewModel = EditorViewModel(
      notebookRepository: NotebookRepository(db),
      pageRepository: pages,
      pdfRepository: PdfRepository(
        db,
        MemoryPdfStore(),
        reader: FakePdfReader(),
        writer: FakePdfWriter(),
      ),
      recordingRepository: FakeRecordingParts().repository(db),
      imageRepository: ImageRepository(
        db,
        pictures,
        decoder: FakePictureDecoder(),
      ),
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
      scanRepository: scans,
      notebookId: notebookId,
    );
    if (!closedEarly) addTearDown(viewModel.dispose);
    await viewModel.ready;
    return viewModel;
  }

  /// Photographs as many pages as [sizes] says, each as big as that.
  Future<void> scan(List<(int, int)> sizes, {String? newNotebookId}) async {
    straightener.sizes = [...sizes];
    picker.chosen = [for (var i = 0; i < sizes.length; i++) 'IMG_$i.jpg'];
    await scans.choosePhotos();
    for (final page in (await scans.current())!.pages) {
      await scans.makePicture(page);
    }
    await scans.finish(newNotebookId: newNotebookId);
  }

  Future<List<NotebookPage>> saved() => pages.getPages(notebookId);

  test('go after the page being viewed, in their order', () async {
    final viewModel = await open();
    viewModel
      ..addPage()
      ..addPage()
      ..setCurrentPage(1);
    await viewModel.saved;
    final before = [for (final page in await saved()) page.id];
    expect(await viewModel.scanUnderWay(), isNull);

    await viewModel.startScan();
    await scan([(600, 800), (600, 800)]);
    final ids = [for (final page in (await scans.current())!.pages) page.id];
    // The user looks at another page meanwhile.
    viewModel.setCurrentPage(0);
    expect(await viewModel.addScannedPages(), (first: 2, count: 2));

    final after = [before[0], before[1], ...ids, before[2]];
    expect([for (final page in viewModel.pages) page.pageId], after);
    expect([for (final page in await saved()) page.id], after);
    expect(viewModel.currentPage, 2);
    expect(await scans.current(), isNull);
    // There's nothing more to add.
    expect(await viewModel.addScannedPages(), isNull);
  });

  test('are as wide as the page before them, and filled', () async {
    final viewModel = await open();
    await viewModel.startScan();
    // A receipt, a page on its side, and one too long for its picture.
    await scan([(400, 1000), (1600, 900), (100, 900)]);

    await viewModel.addScannedPages();

    final [first, receipt, wide, long] = await saved();
    for (final page in [receipt, wide, long]) {
      expect(page.width, first.width);
    }
    expect(receipt.height, closeTo(first.width * 2.5, 1e-6));
    expect(wide.height, closeTo(first.width * 9 / 16, 1e-6));
    expect(long.height, closeTo(first.width * 3, 1e-6));
    for (final page in [receipt, wide]) {
      final image = (await pages.getImages(page.id)).single;
      expect(image.x, closeTo(0, 1e-6));
      expect(image.y, closeTo(0, 1e-6));
      expect(image.width, closeTo(page.width, 1e-6));
      expect(image.height, closeTo(page.height, 1e-6));
    }
    // In the middle, with paper beside it.
    final image = (await pages.getImages(long.id)).single;
    expect(image.height, closeTo(long.height, 1e-6));
    expect(image.width, closeTo(first.width / 3, 1e-6));
    expect(image.x, closeTo(first.width / 3, 1e-6));
  });

  test('are A4 wide beside a page of an odd size', () async {
    final page = (await saved()).single;
    await pages.insertPage(
      NotebookPage(
        id: 'wide',
        notebookId: notebookId,
        position: 0,
        width: 3000,
        height: 500,
      ),
    );
    await pages.deletePage(page.id);
    final viewModel = await open();
    await viewModel.startScan();
    await scan([(600, 800)]);

    await viewModel.addScannedPages();

    expect((await saved()).last.width, NotebookPage.a4Width);
  });

  test('take the place of the page a new notebook starts with', () async {
    await scans.start();
    await scan([(600, 800), (600, 800)], newNotebookId: notebookId);
    final viewModel = await open();

    expect(await viewModel.addScannedPages(), (first: 0, count: 2));
    await viewModel.saved;

    expect(await saved(), hasLength(2));
    expect(viewModel.pages, hasLength(2));
    expect(viewModel.currentPage, 0);
  });

  test("leave that page if there's something on it", () async {
    final start = (await saved()).single;
    await pages.applyChange(
      PageChange(
        addedStrokes: [
          Stroke(
            id: 'line',
            pageId: start.id,
            tool: StrokeTool.pen,
            color: 0xFF000000,
            width: 2,
            points: const [StrokePoint(x: 1, y: 2), StrokePoint(x: 3, y: 4)],
            startedAt: DateTime.utc(2026),
          ),
        ],
      ),
    );
    await scans.start();
    await scan([(600, 800)], newNotebookId: notebookId);
    final viewModel = await open();

    expect(await viewModel.addScannedPages(), (first: 1, count: 1));
    await viewModel.saved;

    expect((await saved()).first.id, start.id);
  });

  test("aren't lost if one can't be saved, nor added twice", () async {
    final viewModel = await open();
    await viewModel.startScan();
    await scan([(600, 800), (600, 800), (600, 800)]);
    final ids = [for (final page in (await scans.current())!.pages) page.id];
    pages.failAt = 2;

    await expectLater(viewModel.addScannedPages(), throwsStateError);

    // Only the one that's saved shows.
    expect(viewModel.pages, hasLength(2));
    expect(await saved(), hasLength(2));
    expect(reported, hasLength(1));
    expect([
      for (final page in (await scans.current())!.pages) page.id,
    ], ids.skip(1));

    expect(await viewModel.addScannedPages(), (first: 2, count: 2));
    expect([for (final page in (await saved()).skip(1)) page.id], ids);
  });

  test('go on where the notebook was closed', () async {
    var viewModel = await open(closedEarly: true);
    await viewModel.startScan();
    await scan([(600, 800), (600, 800), (600, 800)]);
    final ids = [for (final page in (await scans.current())!.pages) page.id];
    pages.whileInserting = viewModel.dispose;

    expect(await viewModel.addScannedPages(), isNull);

    // The first is saved, and the others wait.
    expect([for (final page in (await saved()).skip(1)) page.id], ids.take(1));
    expect([
      for (final page in (await scans.current())!.pages) page.id,
    ], ids.skip(1));

    // Closed again as the next one fails.
    viewModel = await open(closedEarly: true);
    pages
      ..whileInserting = viewModel.dispose
      ..failAt = 2;
    await expectLater(viewModel.addScannedPages(), throwsStateError);
    expect((await scans.current())!.pages, hasLength(2));
    pages.whileInserting = null;

    viewModel = await open();
    expect(await viewModel.addScannedPages(), (first: 2, count: 2));
    expect([for (final page in (await saved()).skip(1)) page.id], ids);
    expect(store.pictures, isEmpty);
  });

  test('of another notebook are left alone', () async {
    final other = await NotebookRepository(db).createNotebook('Chemistry');
    await scans.start(notebookId: other.id);
    await scan([(600, 800)]);
    final viewModel = await open();

    expect(await viewModel.scanUnderWay(), isNull);
    expect(await viewModel.addScannedPages(), isNull);

    expect((await scans.current())!.pages, hasLength(1));
    expect(await saved(), hasLength(1));
  });
}

/// Pages that can fail to be saved.
class _Pages extends PageRepository {
  _Pages(super.db);

  /// Which page added, from 1, fails.
  int? failAt;
  int _count = 0;

  /// Runs before a page is saved.
  VoidCallback? whileInserting;

  @override
  Future<void> insertPage(NotebookPage page, {PageChange? content}) async {
    if (content != null) {
      whileInserting?.call();
      if (++_count == failAt) throw Exception('disk full');
    }
    await super.insertPage(page, content: content);
  }
}

/// Makes pictures as big as the test says.
class _Straightener extends FakePhotoStraightener {
  List<(int, int)> sizes = [];

  @override
  Future<Uint8List> straighten(
    ui.Image photo,
    PhotoCorners corners, {
    PageLook look = PageLook.photo,
  }) async {
    final (width, height) = sizes.removeAt(0);
    return fakeImage(width, height, format: 'jpeg');
  }
}
