import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lockin_z/data/services/photo_picker.dart';
import 'package:path/path.dart' as p;

/// A camera that gives what it took while the app was closed.
class _LostPhotos extends Fake implements ImagePicker {
  _LostPhotos(this.photo);

  final XFile? photo;

  @override
  Future<LostDataResponse> retrieveLostData() async => photo == null
      ? LostDataResponse.empty()
      : LostDataResponse(file: photo, type: RetrieveType.image);
}

void main() {
  late Directory temporary;
  late Directory pictures;
  late PhotoPicker picker;

  const folder = '3f0c2a4e-8d1b-4c6f-9a7e-5b2d1c0e9f8a';
  const otherFolder = 'a1b2c3d4-e5f6-4a7b-8c9d-0e1f2a3b4c5d';

  setUp(() async {
    temporary = await Directory.systemTemp.createTemp('cache');
    pictures = await Directory.systemTemp.createTemp('pictures');
    picker = PhotoPicker(null, () async => [temporary]);
  });

  tearDown(() async {
    await temporary.delete(recursive: true);
    await pictures.delete(recursive: true);
  });

  File file(Directory folder, String path) => File(p.join(folder.path, path))
    ..createSync(recursive: true)
    ..writeAsStringSync('photo');

  test('gives the photo taken while Android had closed the app', () async {
    final lost = _LostPhotos(XFile('/cache/photo.jpg'));

    expect(await PhotoPicker(lost).lostPhoto(), '/cache/photo.jpg');
    expect(await PhotoPicker(_LostPhotos(null)).lostPhoto(), isNull);
  });

  test("deletes a picked picture's copies and leaves the picture", () async {
    final picture = file(pictures, 'IMG_1.jpg');
    final copy = file(temporary, '$folder/IMG_1.jpg');
    final smaller = file(temporary, 'scaled_IMG_1.jpg');

    await picker.forget(smaller.path);

    expect(smaller.existsSync(), isFalse);
    expect(copy.existsSync(), isFalse);
    expect(Directory(p.join(temporary.path, folder)).existsSync(), isFalse);
    expect(picture.existsSync(), isTrue);
  });

  test('deletes a photo taken', () async {
    final photo = file(temporary, 'scaled_$folder${123}.jpg');

    await picker.forget(photo.path);

    expect(photo.existsSync(), isFalse);
  });

  test("deletes a copy that wasn't made smaller", () async {
    final copy = file(temporary, '$folder/IMG_2.jpg');

    await picker.forget(copy.path);

    expect(copy.existsSync(), isFalse);
    expect(Directory(p.join(temporary.path, folder)).existsSync(), isFalse);
  });

  test('deletes the copies left by photos read before', () async {
    final earlier = file(temporary, '$otherFolder/IMG_0.jpg');
    final earlierSmaller = file(temporary, 'scaled_IMG_0.jpg');
    final smaller = file(temporary, 'scaled_IMG_1.jpg');

    await picker.forget(smaller.path);

    expect(earlier.existsSync(), isFalse);
    expect(earlierSmaller.existsSync(), isFalse);
  });

  test("never deletes what isn't the picker's copy", () async {
    final picture = file(pictures, 'IMG_1.jpg');
    final notes = file(temporary, 'notes/IMG_1.jpg');
    final other = file(temporary, '$otherFolder/other.pdf');
    final smaller = file(temporary, 'scaled_IMG_1.jpg');

    await picker.forget(picture.path);

    expect(picture.existsSync(), isTrue);
    expect(notes.existsSync(), isTrue);
    expect(other.existsSync(), isTrue);
    // The picker's own copy, from before, still goes.
    expect(smaller.existsSync(), isFalse);
  });

  test('a photo already gone is fine', () async {
    await picker.forget(p.join(temporary.path, 'scaled_gone.jpg'));
    await PhotoPicker(
      null,
      () async => [Directory(p.join(temporary.path, 'missing'))],
    ).forget(p.join(temporary.path, 'missing', 'scaled_gone.jpg'));
  });
}
