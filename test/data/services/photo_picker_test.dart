import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lockin_z/data/services/photo_picker.dart';
import 'package:path/path.dart' as p;

/// A camera that gives what it took while the app was closed, or [others]
/// picked then.
class _LostPhotos extends Fake implements ImagePicker {
  _LostPhotos(this.photo, {this.others = const []});

  final XFile? photo;
  final List<XFile> others;

  @override
  Future<LostDataResponse> retrieveLostData() async => photo == null
      ? LostDataResponse.empty()
      : LostDataResponse(
          file: photo,
          files: [photo!, ...others],
          type: RetrieveType.image,
        );
}

/// The camera and the phone's pictures. Notes what's asked of them.
class _Pictures extends Fake implements ImagePicker {
  _Pictures(this.paths);

  final List<String> paths;
  int? limit;
  bool madeSmaller = false;

  @override
  Future<XFile?> pickImage({
    required ImageSource source,
    double? maxWidth,
    double? maxHeight,
    int? imageQuality,
    CameraDevice preferredCameraDevice = CameraDevice.rear,
    bool requestFullMetadata = true,
  }) async {
    madeSmaller = maxWidth != null || maxHeight != null;
    return XFile(paths.first);
  }

  @override
  Future<List<XFile>> pickMultiImage({
    double? maxWidth,
    double? maxHeight,
    int? imageQuality,
    int? limit,
    bool requestFullMetadata = true,
  }) async {
    this.limit = limit;
    return [for (final path in paths) XFile(path)];
  }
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

  test('gives all pictures picked while Android had closed the app', () async {
    final lost = _LostPhotos(
      XFile('/cache/b/IMG_2.jpg'),
      others: [XFile('/cache/a/IMG_1.jpg')],
    );

    expect(await PhotoPicker(lost).lostPhotos(), [
      '/cache/a/IMG_1.jpg',
      '/cache/b/IMG_2.jpg',
    ]);
    expect(await PhotoPicker(_LostPhotos(null)).lostPhotos(), isEmpty);
  });

  test('takes a full photo as the camera made it', () async {
    final camera = _Pictures(['/cache/photo.jpg']);

    expect(await PhotoPicker(camera).takeFullPhoto(), '/cache/photo.jpg');
    expect(camera.madeSmaller, isFalse);
    expect(await PhotoPicker(camera).takePhoto(), '/cache/photo.jpg');
    expect(camera.madeSmaller, isTrue);
  });

  test('gives several pictures in the order they were taken', () async {
    final pictures = _Pictures([
      '/cache/c/IMG_20261225_101532.jpg',
      '/cache/a/IMG_20261225_101501.jpg',
      '/cache/b/IMG_20261224_235959.jpg',
    ]);

    expect(await PhotoPicker(pictures).choosePhotos(most: 12), [
      '/cache/b/IMG_20261224_235959.jpg',
      '/cache/a/IMG_20261225_101501.jpg',
      '/cache/c/IMG_20261225_101532.jpg',
    ]);
    expect(pictures.limit, 12);
    // With room for one, one is asked for.
    pictures.limit = null;
    expect(await PhotoPicker(pictures).choosePhotos(most: 1), [
      '/cache/c/IMG_20261225_101532.jpg',
    ]);
    expect(pictures.limit, isNull);
    expect(pictures.madeSmaller, isFalse);

    // Names that aren't alike don't tell.
    for (final mixed in [
      ['/z/page two.jpg', '/a/IMG_1.jpg'],
      ['/a/9.jpg', '/a/10.jpg'],
      <String>[],
    ]) {
      expect(PhotoPicker.inOrder(mixed), mixed);
    }
  });

  test("keeps the app's copy of a photo, and leaves the phone's own", () async {
    final kept = p.join(pictures.path, 'kept', 'photo');
    final copy = file(temporary, '$folder/IMG_1.jpg');

    await picker.keep(copy.path, kept);

    expect(File(kept).readAsStringSync(), 'photo');
    expect(copy.existsSync(), isFalse);
    expect(Directory(p.join(temporary.path, folder)).existsSync(), isFalse);

    final own = file(pictures, 'IMG_1.jpg');
    await picker.keep(own.path, '$kept 2');
    expect(File('$kept 2').readAsStringSync(), 'photo');
    expect(own.existsSync(), isTrue);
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
