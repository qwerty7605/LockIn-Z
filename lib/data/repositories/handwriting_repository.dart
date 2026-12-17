import 'dart:math' as math;

import '../../domain/models/stroke.dart';
import '../services/handwriting_lines.dart';
import '../services/handwriting_reader.dart';

/// Turns handwriting into text, on the device.
class HandwritingRepository {
  const HandwritingRepository({this._reader = const HandwritingReader()});

  final HandwritingReader _reader;

  /// How long a language may take to download. Without internet it would
  /// wait forever.
  static const downloadTimeout = Duration(minutes: 3);

  /// How many characters before a line help to read it.
  static const _contextLength = 20;

  /// Whether [stroke] is handwriting, not highlighting, tape or a shape.
  static bool isWriting(Stroke stroke) => switch (stroke.tool) {
    StrokeTool.pen || StrokeTool.pencil || StrokeTool.brush => true,
    _ => false,
  };

  /// Whether [language] is on the device, ready to read.
  Future<bool> isReady(String language) => _reader.isReady(language);

  /// Downloads [language], which needs internet, once.
  Future<void> download(String language) =>
      _reader.download(language).timeout(downloadTimeout);

  /// What the handwriting among [strokes] says in [language], with its
  /// lines as they were written. Empty if it can't be read.
  Future<String> read(
    Iterable<Stroke> strokes, {
    required String language,
  }) async {
    final read = <String>[];
    for (final line in handwritingLines(strokes.where(isWriting))) {
      final before = read.join('\n');
      final text = await _reader.read(
        line,
        language: language,
        before: before.substring(math.max(0, before.length - _contextLength)),
      );
      if (text.isNotEmpty) read.add(text);
    }
    return read.join('\n');
  }
}
