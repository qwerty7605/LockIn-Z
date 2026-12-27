import 'package:lockin_z/data/services/handwriting_lines.dart';
import 'package:lockin_z/data/services/handwriting_reader.dart';

/// Reads each line as the next of [answers], or as "text".
class FakeHandwritingReader implements HandwritingReader {
  final ready = {'en'};
  final answers = <String>[];
  final lines = <HandwritingLine>[];
  final before = <String>[];
  final languages = <String>{};

  /// Run as each line is read, before its answer.
  void Function()? onRead;

  /// What the next download throws, if anything.
  Object? error;

  /// How many times it was asked whether a language is ready, and what the
  /// answer waits for, if anything.
  int asked = 0;
  Future<void>? wait;

  @override
  Future<bool> isReady(String language) async {
    asked++;
    await wait;
    return ready.contains(language);
  }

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
    onRead?.call();
    return answers.isEmpty ? 'text' : answers.removeAt(0);
  }
}
