import 'package:google_mlkit_digital_ink_recognition/google_mlkit_digital_ink_recognition.dart'
    as mlkit;

import 'handwriting_lines.dart';

/// Reads handwriting with Google's ML Kit, on the device: the writing never
/// leaves it. Each language is downloaded once, about 20 MB.
class HandwritingReader {
  const HandwritingReader();

  static mlkit.DigitalInkRecognizerModelManager get _models =>
      mlkit.DigitalInkRecognizerModelManager();

  /// Whether [language] is on the device.
  Future<bool> isReady(String language) => _models.isModelDownloaded(language);

  Future<void> download(String language) async {
    if (!await _models.downloadModel(language, isWifiRequired: false)) {
      throw StateError("Couldn't download $language");
    }
  }

  /// What [line] says in [language], or empty if it can't be read. [before]
  /// is the text before it, which helps.
  Future<String> read(
    HandwritingLine line, {
    required String language,
    required String before,
  }) async {
    final ink = mlkit.Ink();
    final start = line.strokes.first.startedAt;
    var last = -1;
    for (final stroke in line.strokes) {
      final since = stroke.startedAt.difference(start).inMilliseconds;
      final points = <mlkit.StrokePoint>[];
      for (final point in stroke.points) {
        // Time must go on, even in ink copied from a sticker, which all
        // starts at once.
        final time = since + point.time;
        last = time > last ? time : last + 1;
        points.add(mlkit.StrokePoint(x: point.x, y: point.y, t: last));
      }
      ink.strokes.add(mlkit.Stroke()..points = points);
    }
    final recognizer = mlkit.DigitalInkRecognizer(languageCode: language);
    try {
      final candidates = await recognizer.recognize(
        ink,
        context: mlkit.DigitalInkRecognitionContext(
          preContext: before,
          writingArea: mlkit.WritingArea(
            width: line.width + 1,
            height: line.height + 1,
          ),
        ),
      );
      return candidates.isEmpty ? '' : candidates.first.text.trim();
    } finally {
      await recognizer.close();
    }
  }
}
