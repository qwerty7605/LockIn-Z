import 'dart:async';
import 'dart:math' as math;

import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

import '../../domain/models/schedule_reading.dart';
import 'pdf_reader.dart';

/// Reads the text in a picture on the device. Nothing is sent anywhere.
abstract interface class TextScanner {
  /// The lines of text in the picture at [path], and where they are.
  Future<List<ScannedLine>> scan(String path);

  /// The lines of text on the PDF page drawn as [picture], and where they
  /// are.
  Future<List<ScannedLine>> scanPixels(PagePixels picture);
}

/// [TextScanner] with Google's ML Kit, whose model for Latin letters comes
/// with the app, so it works offline.
class MlKitTextScanner implements TextScanner {
  const MlKitTextScanner();

  /// Kept until nothing has been read for [_keptFor], so that reading many
  /// pages doesn't get it ready again for each.
  static TextRecognizer? _recognizer;
  static const _keptFor = Duration(seconds: 10);
  static Timer? _closing;
  static int _readings = 0;

  @override
  Future<List<ScannedLine>> scan(String path) =>
      _read(InputImage.fromFilePath(path));

  // It expects red first, so red and blue change places: the letters stay
  // as dark as they were, near enough.
  @override
  Future<List<ScannedLine>> scanPixels(PagePixels picture) => _read(
    InputImage.fromBitmap(
      bitmap: picture.pixels,
      width: picture.width,
      height: picture.height,
    ),
  );

  static Future<List<ScannedLine>> _read(InputImage picture) async {
    _closing?.cancel();
    _readings++;
    final recognizer = _recognizer ??= TextRecognizer();
    try {
      final text = await recognizer.processImage(picture);
      return [
        for (final block in text.blocks)
          for (final line in block.lines) _lineOf(line),
      ];
    } finally {
      if (--_readings == 0) {
        _closing = Timer(_keptFor, () {
          _recognizer = null;
          unawaited(recognizer.close());
        });
      }
    }
  }

  /// [line]'s middle, size and slant, from its corners: their box would
  /// be taller than the line on a crooked photo.
  static ScannedLine _lineOf(TextLine line) {
    final words = [for (final word in line.elements) word.boundingBox];
    final corners = line.cornerPoints;
    if (corners.length == 4) {
      final [topLeft, topRight, _, bottomLeft] = corners;
      double distance(math.Point<int> a, math.Point<int> b) =>
          a.distanceTo(b).toDouble();
      return ScannedLine(
        line.text,
        x: corners.fold(0.0, (sum, point) => sum + point.x) / 4,
        y: corners.fold(0.0, (sum, point) => sum + point.y) / 4,
        width: distance(topLeft, topRight),
        height: distance(topLeft, bottomLeft),
        angle:
            math.atan2(topRight.y - topLeft.y, topRight.x - topLeft.x) *
            180 /
            math.pi,
        wordBoxes: words,
      );
    }
    final box = line.boundingBox;
    return ScannedLine(
      line.text,
      x: box.center.dx,
      y: box.center.dy,
      width: box.width,
      height: box.height,
      wordBoxes: words,
    );
  }
}
