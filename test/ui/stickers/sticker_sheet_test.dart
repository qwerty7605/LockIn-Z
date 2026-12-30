import 'dart:io';

import 'package:file_selector_platform_interface/file_selector_platform_interface.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/sticker_repository.dart';
import 'package:lockin_z/domain/models/sticker.dart';
import 'package:lockin_z/domain/models/stroke.dart';
import 'package:lockin_z/ui/stickers/sticker_packs.dart';
import 'package:lockin_z/ui/stickers/widgets/sticker_painter.dart';
import 'package:lockin_z/ui/stickers/widgets/sticker_sheet.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../helpers/database.dart';
import '../../helpers/files.dart';
import '../../helpers/images.dart';

const _ink = [
  StickerInk(
    tool: StrokeTool.pen,
    color: 0xFF112233,
    width: 2,
    points: [
      StrokePoint(x: 2, y: 2, pressure: 0.5, time: 0),
      StrokePoint(x: 18, y: 8, pressure: 0.5, time: 8),
    ],
  ),
];

StickerRepository _stickers(AppDatabase db, {FakePhoneClipboard? clipboard}) =>
    StickerRepository(
      db,
      MemoryImageStore(),
      decoder: FakePictureDecoder(),
      phoneClipboard: clipboard,
    );

/// Opens the sticker sheet from a button, and gives whether it closed and
/// the sticker picked.
Future<ValueGetter<(bool, Sticker?)>> _openSheet(
  WidgetTester tester,
  StickerRepository stickers,
) async {
  var closed = false;
  Sticker? picked;
  await tester.pumpWidget(
    Provider.value(
      value: stickers,
      child: MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () async {
                picked = await showStickerSheet(context);
                closed = true;
              },
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Open'));
  await tester.pumpAndSettle();
  return () => (closed, picked);
}

final _tiles = find.byWidgetPredicate(
  (widget) => widget is CustomPaint && widget.painter is StickerPainter,
);

/// What's picked above the stickers.
List<String?> _picked(WidgetTester tester) => [
  for (final chip in tester.widgetList<ChoiceChip>(find.byType(ChoiceChip)))
    if (chip.selected) (chip.label as Text).data,
];

void main() {
  late Directory temp;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('sticker_sheet_test');
  });

  tearDown(() => temp.delete(recursive: true));

  String write(String name, List<int> bytes) =>
      (File('${temp.path}/$name')..writeAsBytesSync(bytes)).path;

  testWidgetsWithDatabase("starts with the app's own stickers while the user "
      'has none, and says how to make some', (tester, db) async {
    final result = await _openSheet(tester, _stickers(db));

    expect(find.text('Stickers'), findsOneWidget);
    expect(_picked(tester), [StickerPack.all.first.name]);
    expect(_tiles, findsWidgets);

    await tester.tap(find.text('My stickers'));
    await tester.pumpAndSettle();
    expect(_picked(tester), ['My stickers']);
    expect(find.textContaining('No stickers yet.'), findsOneWidget);
    expect(_tiles, findsNothing);

    await tester.tap(find.text(StickerPack.all.last.name));
    await tester.pumpAndSettle();
    expect(_picked(tester), [StickerPack.all.last.name]);
    await tester.tap(_tiles.first);
    await tester.pumpAndSettle();
    expect(result().$2?.id, StickerPack.all.last.stickers.first.sticker.id);
  });

  testWidgetsWithDatabase('gives the sticker tapped, newest first', (
    tester,
    db,
  ) async {
    final stickers = _stickers(db);
    var minutes = 0;
    final older = StickerRepository(
      db,
      MemoryImageStore(),
      clock: () => DateTime.utc(2026, 12, 17, 9, minutes++),
    );
    await older.addSticker(width: 20, height: 10, ink: _ink);
    final newest = await older.addSticker(width: 20, height: 10, ink: _ink);
    final result = await _openSheet(tester, stickers);

    expect(_picked(tester), ['My stickers']);
    expect(_tiles, findsNWidgets(2));
    final painter =
        tester.widget<CustomPaint>(_tiles.first).painter! as StickerPainter;
    expect(painter.sticker.id, newest.id);
    expect(painter.ink.single.stroke.color, 0xFF112233);

    await tester.tap(_tiles.first);
    await tester.pumpAndSettle();

    final (closed, picked) = result();
    expect(closed, isTrue);
    expect(picked?.id, newest.id);
  });

  testWidgetsWithDatabase('adds pictures from files as stickers', (
    tester,
    db,
  ) async {
    final picker = pickFiles([
      XFile(write('star.png', fakeImage(80, 40))),
      XFile(write('notes.txt', [1, 2, 3])),
    ]);
    await _openSheet(tester, _stickers(db));

    await tester.tap(find.byTooltip('Add pictures'));
    // Real time to read the files, which takes longer on a busy computer.
    await readFilesUntil(
      tester,
      () async =>
          find
              .text(
                "Couldn't add a picture. It may be too big, or not a picture.",
              )
              .evaluate()
              .isNotEmpty &&
          (await db.select(db.stickerImages).get()).isNotEmpty,
    );
    await tester.pumpAndSettle();

    expect(picker.acceptedTypeGroups!.single.mimeTypes, ['image/*']);
    expect(_picked(tester), ['My stickers']);
    expect(_tiles, findsOneWidget);
    expect(
      find.text("Couldn't add a picture. It may be too big, or not a picture."),
      findsOneWidget,
    );
    final saved = await db.select(db.stickerImages).getSingle();
    expect(saved.name, 'star.png');
  });

  testWidgetsWithDatabase('adds the picture on the clipboard', (
    tester,
    db,
  ) async {
    final clipboard = FakePhoneClipboard()
      ..image = (path: write('copied', fakeImage(80, 40)), name: 'Copied.png');
    await _openSheet(tester, _stickers(db, clipboard: clipboard));

    await tester.tap(find.byTooltip('Paste a picture'));
    await readFilesUntil(
      tester,
      () async => (await db.select(db.stickerImages).get()).isNotEmpty,
    );
    await tester.pumpAndSettle();

    expect(_tiles, findsOneWidget);
    expect((await db.select(db.stickerImages).getSingle()).name, 'Copied.png');
  });

  testWidgetsWithDatabase("says when there's no picture to paste", (
    tester,
    db,
  ) async {
    await _openSheet(tester, _stickers(db, clipboard: FakePhoneClipboard()));

    await tester.tap(find.byTooltip('Paste a picture'));
    await tester.pumpAndSettle();

    expect(
      find.text('No picture to paste. Copy one first, then paste it.'),
      findsOneWidget,
    );
    expect(await db.select(db.stickers).get(), isEmpty);
  });

  testWidgetsWithDatabase('deletes a sticker after asking', (tester, db) async {
    final stickers = _stickers(db);
    await stickers.addSticker(width: 20, height: 10, ink: _ink);
    await _openSheet(tester, stickers);

    await tester.longPress(_tiles);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(_tiles, findsOneWidget);

    await tester.longPress(_tiles);
    await tester.pumpAndSettle();
    expect(find.text('Delete this sticker?'), findsOneWidget);
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();

    // It stays on the user's own ones, also without any left.
    expect(_picked(tester), ['My stickers']);
    expect(_tiles, findsNothing);
    expect(find.textContaining('No stickers yet.'), findsOneWidget);
    expect(await stickers.stickers(), isEmpty);
  });
}
