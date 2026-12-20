import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:lockin_z/data/repositories/cover_repository.dart';

import '../../helpers/images.dart';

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
    expect((kept.width, kept.height), (CoverRepository.maxSide, 360));

    await covers.deleteUnused({id});
    expect(store.files, hasLength(1));
    await covers.deleteUnused({});
    expect(store.files, isEmpty);
  });

  test("won't keep a file that isn't a picture", () async {
    final folder = await Directory.systemTemp.createTemp('covers');
    addTearDown(() => folder.delete(recursive: true));
    final text = File('${folder.path}/notes.txt')..writeAsStringSync('hi');

    await expectLater(
      CoverRepository(MemoryImageStore()).keepPicture(text.path),
      throwsA(isA<CoverPictureException>()),
    );
  });
}
