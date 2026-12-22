import 'dart:math' as math;

import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

import '../../domain/models/schedule_reading.dart';

/// Reads the text in a picture on the device. Nothing is sent anywhere.
abstract interface class TextScanner {
  /// The lines of text in the picture at [path], and where they are.
  Future<List<ScannedLine>> scan(String path);
}

/// [TextScanner] with Google's ML Kit, whose model for Latin letters comes
/// with the app, so it works offline.
class MlKitTextScanner implements TextScanner {
  const MlKitTextScanner();

  @override
  Future<List<ScannedLine>> scan(String path) async {
    final recognizer = TextRecognizer();
    try {
      final text = await recognizer.processImage(InputImage.fromFilePath(path));
      return [
        for (final block in text.blocks)
          for (final line in block.lines) _lineOf(line),
      ];
    } finally {
      await recognizer.close();
    }
  }

  /// [line]'s middle, size and slant, from its corners: their box would
  /// be taller than the line on a crooked photo.
  static ScannedLine _lineOf(TextLine line) {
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
      );
    }
    final box = line.boundingBox;
    return ScannedLine.box(line.text, box.left, box.top, box.right, box.bottom);
  }
}
