import 'package:lockin_z/data/services/handwriting_lines.dart';
import 'package:lockin_z/data/services/handwriting_reader.dart';

/// Reads each line as the next of [answers], or as "text".
class FakeHandwritingReader implements HandwritingReader {
  final ready = {'en'};
  final answers = <String>[];
  final lines = <HandwritingLine>[];
  final before = <String>[];
  final languages = <String>{};

  /// What the next download throws, if anything.
  Object? error;

  @override
  Future<bool> isReady(String language) async => ready.contains(language);

  @override
  Future<void> download(String language) async {
    if (error case final error?) {
      this.error = null;
      throw error;
    }
    ready.add(language);
  }

  @override
  Future<String> read(
    HandwritingLine line, {
    required String language,
    required String before,
  }) async {
    lines.add(line);
    this.before.add(before);
    languages.add(language);
    return answers.isEmpty ? 'text' : answers.removeAt(0);
  }
}
