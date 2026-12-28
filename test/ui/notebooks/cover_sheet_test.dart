import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/notebook_repository.dart';
import 'package:lockin_z/data/repositories/settings_repository.dart';
import 'package:lockin_z/domain/models/library.dart';
import 'package:lockin_z/domain/models/notebook.dart';
import 'package:lockin_z/domain/models/picture_place.dart';
import 'package:lockin_z/ui/core/placed_picture.dart';
import 'package:lockin_z/ui/crop/widgets/place_screen.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/app.dart';
import '../../helpers/database.dart';
import '../../helpers/images.dart';
import '../../helpers/photos.dart';

void main() {
  late Directory folder;
  late File photo;
  late MemoryImageStore kept;
  late FakePhotoPicker picker;

  setUp(() {
    folder = Directory.systemTemp.createTempSync('cover');
    photo = File('${folder.path}/beach.png')
      ..writeAsBytesSync(img.encodePng(img.Image(width: 40, height: 30)));
    kept = MemoryImageStore();
    picker = FakePhotoPicker(photo: photo.path);
  });

  tearDown(() => folder.deleteSync(recursive: true));

  /// Goes on until it's [done]: keeping a photo is real work.
  Future<void> until(WidgetTester tester, bool Function() done) async {
    for (var i = 0; i < 100 && !done(); i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(done(), isTrue);
    await tester.pumpAndSettle();
  }

  Future<Notebook> open(WidgetTester tester, AppDatabase db) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    await pumpApp(tester, db, photoPicker: picker, covers: kept);
    return notebook;
  }

  Future<void> openSheet(WidgetTester tester) async {
    await tester.tap(find.byTooltip('More options'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Change cover'));
    await tester.pumpAndSettle();
  }

  Future<void> choose(WidgetTester tester, String row) async {
    await tester.tap(find.text(row));
    await tester.pump();
    await until(tester, () => find.byType(Slider).evaluate().isNotEmpty);
  }

  testWidgetsWithDatabase('a photo is placed before it is on the cover', (
    tester,
    db,
  ) async {
    final notebook = await open(tester, db);
    final settings = SettingsRepository(db);
    Future<CoverLook> look() async =>
        (await settings.library()).coverOf(notebook.id);

    await openSheet(tester);
    await choose(tester, 'Choose a photo');
    expect(find.byType(PlaceScreen), findsOneWidget);
    expect(picker.forgotten, [photo.path]);
    expect(kept.files, hasLength(1));
    // Nothing is changed yet.
    expect((await look()).isDefault, isTrue);

    await tester.drag(find.byType(PlaceScreen), const Offset(300, 0));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    // Back on the home screen, with it on the cover.
    expect(find.text('Change cover'), findsNothing);
    final first = await look();
    expect(first.place, const PicturePlace(x: -1));
    PlacedPicture onCard() => tester.widget(find.byType(PlacedPicture));
    expect(onCard().place, first.place);

    // Placed again, whole, with a color beside it.
    await openSheet(tester);
    await choose(tester, 'Move and zoom the photo');
    await tester.tap(find.text('Whole photo'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect((await look()).pictureId, first.pictureId);
    expect((await look()).place, const PicturePlace(x: -1, whole: true));
    await openSheet(tester);
    await tester.tap(find.bySemanticsLabel('Cover color').first);
    await tester.pumpAndSettle();
    expect((await look()).color, Folder.colors.first);
    expect((await look()).pictureId, first.pictureId);
    expect(kept.files, hasLength(1));
  });

  testWidgetsWithDatabase('backing out leaves the cover, and no file', (
    tester,
    db,
  ) async {
    final notebook = await open(tester, db);
    final settings = SettingsRepository(db);
    await openSheet(tester);
    await choose(tester, 'Choose a photo');
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    final before = (await settings.library()).coverOf(notebook.id);
    expect(kept.files, hasLength(1));

    await openSheet(tester);
    await choose(tester, 'Choose another photo');
    expect(kept.files, hasLength(2));
    await tester.tap(find.byTooltip('Cancel'));
    await until(tester, () => kept.files.length == 1);
    // The sheet is still there, to pick something else.
    expect(find.text('Change cover'), findsOneWidget);
    final after = (await settings.library()).coverOf(notebook.id);
    expect(after.pictureId, before.pictureId);
    expect(kept.files.keys.single, contains(before.pictureId));

    // A color is instead of a photo that fills the cover.
    await tester.tap(find.bySemanticsLabel('Cover color').first);
    await tester.pumpAndSettle();
    final look = (await settings.library()).coverOf(notebook.id);
    expect((look.color, look.pictureId), (Folder.colors.first, null));
  });

  testWidgetsWithDatabase("says so when the file isn't a picture, or the "
      "pictures can't be opened", (tester, db) async {
    final notebook = await open(tester, db);
    photo.writeAsStringSync('not a picture');
    await openSheet(tester);
    await tester.tap(find.text('Choose a photo'));
    await tester.pump();
    final failed = find.text("Couldn't open the picture.");
    await until(tester, () => failed.evaluate().isNotEmpty);
    await tester.tap(find.byTooltip('Cancel'));
    await tester.pumpAndSettle();
    expect(kept.files, isEmpty);

    picker.error = StateError('no app for that');
    await tester.tap(find.text('Choose a photo'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isStateError);
    expect(find.text("Couldn't open your pictures."), findsOneWidget);
    expect(find.text('Change cover'), findsNothing);
    expect(
      (await SettingsRepository(db).library()).coverOf(notebook.id).isDefault,
      isTrue,
    );
  });
}
