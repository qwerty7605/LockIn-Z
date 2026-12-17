import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/sticker_repository.dart';
import 'package:lockin_z/domain/models/page_image.dart';
import 'package:lockin_z/domain/models/sticker.dart';
import 'package:lockin_z/domain/models/stroke.dart';
import 'package:lockin_z/ui/stickers/view_models/stickers_view_model.dart';

import '../../helpers/images.dart';

const _ink = [
  StickerInk(
    tool: StrokeTool.pen,
    color: 0xFF112233,
    width: 2,
    points: [StrokePoint(x: 2, y: 2, pressure: 0.5, time: 0)],
  ),
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory temp;
  late AppDatabase db;
  late MemoryImageStore store;
  late StickerRepository stickers;
  var minutes = 0;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('stickers_view_model_test');
    db = AppDatabase(NativeDatabase.memory());
    store = MemoryImageStore();
    minutes = 0;
    stickers = StickerRepository(
      db,
      store,
      decoder: FakePictureDecoder(),
      clock: () => DateTime.utc(2026, 12, 17, 9, minutes++),
    );
  });

  tearDown(() async {
    await db.close();
    await temp.delete(recursive: true);
  });

  String write(String name, List<int> bytes) =>
      (File('${temp.path}/$name')..writeAsBytesSync(bytes)).path;

  Future<StickersViewModel> open() async {
    final viewModel = StickersViewModel(stickers);
    addTearDown(viewModel.dispose);
    for (var i = 0; i < 100 && viewModel.stickers == null; i++) {
      await Future<void>.delayed(Duration.zero);
    }
    return viewModel;
  }

  test('loads the stickers, newest first', () async {
    final first = await stickers.addSticker(width: 20, height: 10, ink: _ink);
    final second = await stickers.addSticker(width: 20, height: 10, ink: _ink);

    final viewModel = await open();

    expect(viewModel.failed, isFalse);
    expect(viewModel.stickers!.map((sticker) => sticker.id), [
      second.id,
      first.id,
    ]);
  });

  test('draws ink made once for each sticker', () async {
    await stickers.addSticker(width: 20, height: 10, ink: _ink);
    final viewModel = await open();
    final sticker = viewModel.stickers!.single;

    final ink = viewModel.inkOf(sticker);

    expect(ink.single.stroke.color, 0xFF112233);
    expect(viewModel.inkOf(sticker), same(ink));
  });

  test('deletes files left by a save that was cut off', () async {
    final kept = await stickers.addPicture(
      write('a.png', fakeImage(8, 8)),
      name: 'a.png',
      pointsPerPixel: 1,
    );
    await store.write('left-over', ImageFormat.png, fakeImage(8, 8));

    await open();
    await stickers.stickers();

    expect(await store.fileIds(), {kept.images.single.fileId});
  });

  test("adds pictures, counting those that can't be", () async {
    final viewModel = await open();
    var heard = 0;
    viewModel.addListener(() => heard++);

    final failed = await viewModel.addPictures([
      (path: write('a.png', fakeImage(80, 40)), name: 'a.png'),
      (path: write('notes.txt', [1, 2, 3]), name: 'notes.txt'),
    ], pointsPerPixel: 0.5);

    expect(failed, 1);
    final added = viewModel.stickers!.single;
    expect((added.width, added.height), (40.0, 20.0));
    expect(heard, greaterThan(0));
  });

  test('deletes stickers', () async {
    final kept = await stickers.addSticker(width: 20, height: 10, ink: _ink);
    final deleted = await stickers.addSticker(width: 20, height: 10, ink: _ink);
    final viewModel = await open();

    await viewModel.delete(
      viewModel.stickers!.firstWhere((sticker) => sticker.id == deleted.id),
    );

    expect(viewModel.stickers!.map((sticker) => sticker.id), [kept.id]);
    expect((await stickers.stickers()).map((sticker) => sticker.id), [kept.id]);
  });
}
