import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:lockin_z/data/repositories/schedule_photo_repository.dart';

import '../../helpers/images.dart';

void main() {
  const id = '01936f1e-0000-7000-8000-000000000001';

  test('keeps a photo sharp enough for a wallpaper, and nothing about where '
      'it was taken', () async {
    final folder = await Directory.systemTemp.createTemp('photos');
    addTearDown(() => folder.delete(recursive: true));
    final store = MemoryImageStore();
    final photos = SchedulePhotoRepository(store);

    final large = File('${folder.path}/large.png')
      ..writeAsBytesSync(img.encodePng(img.Image(width: 1100, height: 2200)));
    await photos.keepPicture(large.path);
    final kept = img.decodeJpg(store.files.values.single)!;
    expect((kept.width, kept.height), (1024, 2048));

    // Taken on its side, with the place in it.
    store.files.clear();
    final taken = File('${folder.path}/taken.jpg')
      ..writeAsBytesSync(photoWithDetails());
    final takenId = await photos.keepPicture(taken.path);
    final bytes = (await photos.read(takenId))!;
    final photo = img.decodeJpg(bytes)!;
    expect((photo.width, photo.height), (30, 40));
    expect(photo.exif.gpsIfd.isEmpty, isTrue);
    expect(String.fromCharCodes(bytes), isNot(contains('Secret Phone')));
  });

  test('takes from a backup only photos as it makes them', () async {
    final store = MemoryImageStore();
    final photos = SchedulePhotoRepository(store);
    await photos.restore('../../databases/lockin_z', _photo);
    await photos.restore(id, Uint8List.fromList('not a photo'.codeUnits));
    await photos.restore(id, fakeImage(20, 30));
    await photos.restore(id, fakeImage(2049, 30, format: 'jpeg'));
    await photos.restore(id, fakeImage(30, 65535, format: 'jpeg'));
    // The size of a photo, with far more in it than one takes.
    await photos.restore(
      id,
      Uint8List(3 * 2048 * 2048 + 1)
        ..setAll(0, fakeImage(2048, 2048, format: 'jpeg')),
    );
    expect(store.files, isEmpty);

    await photos.restore(id, _photo);
    expect(await photos.read(id), _photo);
    expect(await photos.read('01936f1e-0000-7000-8000-000000000002'), isNull);
  });
}

final _photo = img.encodeJpg(img.Image(width: 20, height: 30));
