import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/services/picture_decoder.dart';

/// A real PNG file of [width] by [height] pixels, in one color.
Future<Uint8List> _png(int width, int height) async {
  final recorder = ui.PictureRecorder();
  ui.Canvas(recorder).drawColor(const ui.Color(0xFF336699), ui.BlendMode.src);
  final picture = recorder.endRecording();
  final image = picture.toImageSync(width, height);
  picture.dispose();
  try {
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    return data!.buffer.asUint8List();
  } finally {
    image.dispose();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const decoder = PictureDecoder();

  test('measures images', () async {
    expect(await decoder.sizeOf(await _png(30, 20)), (width: 30, height: 20));
  });

  test("throws for what isn't an image", () async {
    await expectLater(
      decoder.sizeOf(Uint8List.fromList([1, 2, 3, 4])),
      throwsA(anything),
    );
  });

  test('writes images as smaller PNG files', () async {
    final png = await decoder.toPng(await _png(400, 100), maxPixels: 10000);

    expect(png.sublist(0, 4), [0x89, 0x50, 0x4E, 0x47]);
    expect(await decoder.sizeOf(png), (width: 200, height: 50));
  });

  test('decodes files to draw, within the pixel limit', () async {
    final temp = await Directory.systemTemp.createTemp('picture_decoder_test');
    addTearDown(() => temp.delete(recursive: true));
    final file = File('${temp.path}/a.png')
      ..writeAsBytesSync(await _png(400, 100));

    final image = await decoder.decode(file.path, maxPixels: 10000);
    addTearDown(image.dispose);

    expect((image.width, image.height), (200, 50));
  });
}
