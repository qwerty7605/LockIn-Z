import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/photo_repository.dart';
import 'package:lockin_z/data/repositories/settings_repository.dart';

import '../../helpers/images.dart';
import '../../helpers/photos.dart';

void main() {
  late AppDatabase db;
  late SettingsRepository settings;
  late FakePhotoPicker picker;
  late PhotoRepository photos;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    settings = SettingsRepository(db);
    picker = FakePhotoPicker();
    photos = PhotoRepository(
      settings,
      picker: picker,
      decoder: FakePictureDecoder(),
      straightener: FakePhotoStraightener(),
      lostPhotoPause: Duration.zero,
    );
  });
  tearDown(() => db.close());

  test('takes a photo for a notebook', () async {
    expect(await photos.takePhoto('biology'), 'photo.jpg');
    expect(await settings.photoNotebook(), isNull);

    picker.photo = null;
    expect(await photos.takePhoto('biology'), isNull);

    picker.error = Exception('no camera');
    await expectLater(photos.takePhoto('biology'), throwsException);
    expect(await settings.photoNotebook(), isNull);
  });

  test('gives a photo taken while the app was closed to its notebook, once, '
      'and to no other', () async {
    // As it's left when Android closes the app with the camera open.
    await settings.setPhotoNotebook('biology');
    picker
      ..lost = 'lost.jpg'
      ..looksUntilLost = 3;

    expect(await photos.notebookOfLostPhoto(), 'biology');
    expect(await photos.lostPhoto('chemistry'), isNull);
    expect(await photos.lostPhoto('biology'), 'lost.jpg');
    expect(await photos.lostPhoto('biology'), isNull);
    expect(await settings.photoNotebook(), isNull);
  });

  test('gives up on a photo that never comes', () async {
    // The user went back from the camera instead.
    await settings.setPhotoNotebook('biology');

    expect(await photos.notebookOfLostPhoto(), isNull);
    expect(await photos.lostPhoto('biology'), isNull);
    expect(await settings.photoNotebook(), isNull);
  });

  test("leaves a photo that isn't for a notebook alone", () async {
    // Such as one of a study load.
    picker.lost = 'load.jpg';

    expect(await photos.notebookOfLostPhoto(), isNull);
    expect(picker.lost, 'load.jpg');
  });

  test('deletes the copy of a photo', () async {
    await photos.forget('photo.jpg');

    expect(picker.forgotten, ['photo.jpg']);
  });
}
