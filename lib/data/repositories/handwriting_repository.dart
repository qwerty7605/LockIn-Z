import 'dart:math' as math;

import '../../domain/models/placed_words.dart';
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

  /// The tools people write with, unlike highlighting, tape or a shape.
  static const writingTools = {
    StrokeTool.pen,
    StrokeTool.pencil,
    StrokeTool.brush,
    StrokeTool.fineliner,
    StrokeTool.fountain,
    StrokeTool.calligraphy,
    StrokeTool.marker,
  };

  /// Whether [stroke] is handwriting.
  static bool isWriting(Stroke stroke) => writingTools.contains(stroke.tool);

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
  }) async => [
    for (final (line: _, :text) in await readLines(strokes, language: language))
      text,
  ].join('\n');

  /// The lines [readLines] gives, and where each of their words is, in page
  /// points.
  Future<List<PlacedWords>> readPlaced(
    Iterable<Stroke> strokes, {
    required String language,
  }) async => [
    for (final (:line, :text) in await readLines(strokes, language: language))
      placedOnLine(text, line),
  ];

  /// Reads each line of the handwriting among [strokes] in [language],
  /// leaving out those that can't be read.
  Future<List<({HandwritingLine line, String text})>> readLines(
    Iterable<Stroke> strokes, {
    required String language,
  }) async {
    final read = <({HandwritingLine line, String text})>[];
    for (final line in handwritingLines(strokes.where(isWriting))) {
      final before = [for (final (line: _, :text) in read) text].join('\n');
      final text = await _reader.read(
        line,
        language: language,
        before: before.substring(math.max(0, before.length - _contextLength)),
      );
      if (text.trim().isNotEmpty) read.add((line: line, text: text));
    }
    return read;
  }
}
