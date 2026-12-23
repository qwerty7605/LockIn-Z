import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart' show getCrc32;
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:lockin_z/data/services/picture_bytes.dart';
import 'package:lockin_z/domain/models/page_image.dart';

import '../../helpers/images.dart';

/// A picture with something in it, so its pixels can be compared.
img.Image _picture({int width = 40, int height = 30}) {
  final picture = img.Image(width: width, height: height);
  for (final pixel in picture) {
    pixel
      ..r = pixel.x * 6
      ..g = pixel.y * 8
      ..b = 120;
  }
  return picture;
}

/// The PNG part called [name] with [content].
List<int> _part(String name, List<int> content) {
  final named = [...ascii.encode(name), ...content];
  final numbers = ByteData(8)
    ..setUint32(0, content.length)
    ..setUint32(4, getCrc32(named));
  final bytes = numbers.buffer.asUint8List();
  return [...bytes.take(4), ...named, ...bytes.skip(4)];
}

bool _holds(Uint8List bytes, String text) =>
    latin1.decode(bytes).contains(text);

void main() {
  group('the size a file says', () {
    test('is read from PNG and JPEG files, without decoding them', () {
      final png = img.encodePng(_picture());
      final jpeg = photoWithDetails();

      expect(headerOf(png), (
        format: ImageFormat.png,
        width: 40,
        height: 30,
        progressive: false,
      ));
      expect(headerOf(jpeg), (
        format: ImageFormat.jpeg,
        width: 40,
        height: 30,
        progressive: false,
      ));

      final temp = Directory.systemTemp.createTempSync('picture_bytes');
      addTearDown(() => temp.deleteSync(recursive: true));
      final file = File('${temp.path}/photo')..writeAsBytesSync(jpeg);
      expect(headerOfFile(file.path), headerOf(jpeg));
      expect(headerOfFile((file..writeAsBytesSync(png)).path), headerOf(png));
      expect(headerOfFile((file..writeAsBytesSync([])).path), isNull);
    });

    test('is missing from other files, and from damaged ones', () {
      expect(headerOf(Uint8List(0)), isNull);
      expect(headerOf(ascii.encode('%PDF-1.7 and something more')), isNull);
      final jpeg = photoWithDetails();
      for (var length = 0; length < 150; length++) {
        expect(
          headerOf(Uint8List.sublistView(jpeg, 0, length)),
          isNull,
          reason: '$length bytes',
        );
      }
      // Nothing but the filler between parts, which would go on and on.
      final filler = Uint8List(1 << 20)..fillRange(0, 1 << 20, 0xFF);
      filler[1] = 0xD8;
      expect(headerOf(filler), isNull);
    });
  });

  test('tells pictures that would fill the memory', () {
    PictureHeader header(int width, int height, {bool? progressive}) => (
      format: progressive == null ? ImageFormat.png : ImageFormat.jpeg,
      width: width,
      height: height,
      progressive: progressive ?? false,
    );

    // A screenshot, a poster and the biggest photo phones take.
    expect(isOpenable(header(1080, 2400)), isTrue);
    expect(isOpenable(header(7016, 9933)), isTrue);
    expect(isOpenable(header(16320, 12240, progressive: false)), isTrue);

    expect(isOpenable(header(60000, 60000)), isFalse);
    expect(isOpenable(header(0xFFFFFFFF, 0xFFFFFFFF)), isFalse);
    expect(isOpenable(header(16320, 12240, progressive: true)), isFalse);
    expect(isOpenable(header(65500, 65500, progressive: false)), isFalse);
    expect(isOpenable(header(0, 100)), isFalse);
  });

  group('without details', () {
    test('a photo no longer tells where it was taken', () {
      final photo = photoWithDetails();
      expect(_holds(photo, 'Secret Phone'), isTrue);
      expect(img.decodeJpgExif(photo)!.gpsIfd.isEmpty, isFalse);

      final clean = withoutDetails(photo);

      expect(_holds(clean, 'Secret Phone'), isFalse);
      final exif = img.decodeJpgExif(clean)!;
      expect(exif.gpsIfd.isEmpty, isTrue);
      // Which way up it goes, and nothing else.
      expect(exif.imageIfd.orientation, 6);
      expect(exif.imageIfd.values, hasLength(1));
      expect(headerOf(clean), headerOf(photo));
      expect(
        img.decodeJpg(clean)!.getBytes(),
        img.decodeJpg(photo)!.getBytes(),
      );
      expect(withoutDetails(clean), clean);
    });

    test('a photo the right way up says nothing at all', () {
      final clean = withoutDetails(photoWithDetails(orientation: 1));
      expect(_holds(clean, 'Exif'), isFalse);
      expect(img.decodeJpg(clean), isNotNull);
    });

    test('the video some phones hide after a photo goes', () {
      final photo = withoutDetails(photoWithDetails());
      final motion = Uint8List.fromList([
        ...photo,
        ...ascii.encode('ftypmp42 a video with sound'),
      ]);
      expect(withoutDetails(motion), photo);
    });

    test("a photo's comments go, and its colors stay", () {
      final photo = withoutDetails(photoWithDetails(orientation: 1));
      List<int> part(int kind, String text) => [
        ...[0xFF, kind, 0, text.length + 2],
        ...ascii.encode(text),
      ];
      final colors = part(0xE2, 'ICC_PROFILE\u0000 colors');
      final telling = Uint8List.fromList([
        ...photo.take(2),
        ...part(0xE1, 'http://ns.adobe.com/xap/1.0/ my name'),
        ...colors,
        ...part(0xE2, 'MPF\u0000 a second picture'),
        ...part(0xED, 'Photoshop 3.0 my name'),
        ...part(0xFE, 'my name'),
        ...photo.skip(2),
      ]);

      expect(withoutDetails(telling), [
        ...photo.take(2),
        ...colors,
        ...photo.skip(2),
      ]);
    });

    test('a PNG picture loses its notes and what follows it', () {
      final png = img.encodePng(_picture());
      final transparent = _part('tRNS', [0, 0, 0, 0, 0, 0]);
      final end = png.length - 12;
      final telling = Uint8List.fromList([
        ...png.take(33),
        ..._part('tEXt', ascii.encode('Author\u0000my name')),
        ..._part('iTXt', ascii.encode('XML:com.adobe.xmp my name')),
        ..._part('eXIf', ascii.encode('MM\u0000*\u0000\u0000')),
        ...transparent,
        ...png.getRange(33, end),
        ..._part('tIME', [7, 234, 12, 23, 9, 0, 0]),
        ...png.skip(end),
        // What was cropped off, left behind by the phone's own cropper.
        ...ascii.encode('the rest of the old picture'),
      ]);

      expect(withoutDetails(telling), [
        ...png.take(33),
        ...transparent,
        ...png.skip(33),
      ]);
    });

    test('files that are not as expected stay as they are', () {
      final photo = photoWithDetails();
      final png = img.encodePng(_picture());
      for (final bytes in [
        Uint8List(0),
        ascii.encode('GIF89a and so on'),
        // Cut off in the middle of its first parts.
        Uint8List.sublistView(photo, 0, 60),
        Uint8List.sublistView(png, 0, 60),
        Uint8List.fromList([...photo.take(4), 0, 0, ...photo.skip(6)]),
      ]) {
        expect(withoutDetails(bytes), same(bytes));
      }
    });

    test('damaged files never stop it', () {
      final random = [
        for (var i = 1; i <= 400; i++) (i * 7919 % 997, i * 104729 % 256),
      ];
      for (final file in [photoWithDetails(), img.encodePng(_picture())]) {
        for (final (at, value) in random) {
          final damaged = Uint8List.fromList(file)..[at % file.length] = value;
          withoutDetails(damaged);
          headerOf(damaged);
        }
      }
    });
  });
}
