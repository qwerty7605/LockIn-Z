import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:lockin_z/data/repositories/cover_repository.dart';
import 'package:lockin_z/data/repositories/small_picture_repository.dart';

import '../../helpers/images.dart';
import '../../helpers/photos.dart';

void main() {
  test('keeps a small copy of a picture, and deletes unused ones', () async {
    final folder = await Directory.systemTemp.createTemp('covers');
    addTearDown(() => folder.delete(recursive: true));
    final photo = File('${folder.path}/photo.png')
      ..writeAsBytesSync(img.encodePng(img.Image(width: 2000, height: 1000)));
    final store = MemoryImageStore();
    final covers = CoverRepository(store);

    final id = await covers.keepPicture(photo.path);
    final kept = img.decodeJpg(store.files.values.single)!;
    expect((kept.width, kept.height), (CoverRepository.longestSide, 540));

    await covers.deleteUnused({id});
    expect(store.files, hasLength(1));
    await covers.deleteUnused({});
    expect(store.files, isEmpty);
  });

  test("keeps a photo the user picks, and leaves none of the picker's "
      'copies', () async {
    final folder = await Directory.systemTemp.createTemp('covers');
    addTearDown(() => folder.delete(recursive: true));
    final photo = File('${folder.path}/photo.png')
      ..writeAsBytesSync(img.encodePng(img.Image(width: 40, height: 30)));
    final store = MemoryImageStore();
    final picker = FakePhotoPicker(photo: photo.path);
    final covers = CoverRepository(store, picker: picker);

    final path = await covers.choosePicture();
    final id = await covers.keepChosen(path!);
    expect(await covers.read(id), store.files.values.single);
    expect(picker.forgotten, [photo.path]);

    photo.writeAsStringSync('not a picture');
    await expectLater(
      covers.keepChosen(path),
      throwsA(isA<NotAPictureException>()),
    );
    expect(picker.forgotten, [photo.path, photo.path]);
    expect(store.files, hasLength(1));

    picker.photo = null;
    expect(await covers.choosePicture(), isNull);
  });

  test('keeps from a backup only pictures as it makes them', () async {
    const id = '01936f1e-0000-7000-8000-000000000001';
    final good = img.encodeJpg(img.Image(width: 20, height: 30));
    final store = MemoryImageStore();
    final covers = CoverRepository(store);

    // The home screen shows covers, so a bad one would keep the app closed.
    await covers.restore('../../databases/lockin_z', good);
    await covers.restore('', good);
    await covers.restore(id, utf8.encode('not a picture'));
    await covers.restore(id, Uint8List(0));
    await covers.restore(id, fakeImage(20, 30));
    await covers.restore(id, fakeImage(1081, 30, format: 'jpeg'));
    await covers.restore(id, fakeImage(30, 65535, format: 'jpeg'));
    expect(store.files, isEmpty);

    await covers.restore(id, good);
    expect(store.files.values.single, good);
  });

  test("doesn't unpack a picture that would fill the memory", () {
    final time = Stopwatch()..start();
    expect(shrinkPicture(fakeImage(60000, 60000), 720), isNull);
    expect(time.elapsed, lessThan(const Duration(seconds: 1)));
  });

  test("won't keep a file that isn't a picture", () async {
    final folder = await Directory.systemTemp.createTemp('covers');
    addTearDown(() => folder.delete(recursive: true));
    final store = MemoryImageStore();
    final covers = CoverRepository(store);
    for (final (i, bytes) in [
      utf8.encode('hi'),
      <int>[],
      // These start like a picture, but nothing in them is one.
      fakeImage(40, 30),
      fakeImage(40, 30, format: 'jpeg'),
      fakeImage(40, 30, format: 'gif'),
    ].indexed) {
      final file = File('${folder.path}/$i')..writeAsBytesSync(bytes);

      await expectLater(
        covers.keepPicture(file.path),
        throwsA(isA<NotAPictureException>()),
        reason: '$i',
      );
    }
    expect(store.files, isEmpty);
  });
}
