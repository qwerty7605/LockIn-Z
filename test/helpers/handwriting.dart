import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/page_repository.dart';
import 'package:lockin_z/data/services/handwriting_lines.dart';
import 'package:lockin_z/data/services/handwriting_reader.dart';
import 'package:lockin_z/domain/models/page_change.dart';
import 'package:lockin_z/domain/models/stroke.dart';

/// Writes a line by hand on the first page of the notebook [notebookId], [y]
/// from its top.
Future<void> writeByHand(
  AppDatabase db,
  String notebookId, {
  double y = 400,
}) async {
  final pages = PageRepository(db);
  final page = (await pages.getPages(notebookId)).first;
  await pages.applyChange(
    PageChange(
      addedStrokes: [
        Stroke(
          id: 'by hand $y',
          pageId: page.id,
          tool: StrokeTool.pen,
          color: 0xFF000000,
          width: 2,
          points: [
            StrokePoint(x: 40, y: y, pressure: 0.5),
            StrokePoint(x: 140, y: y + 10, pressure: 0.5, time: 50),
          ],
          startedAt: DateTime.utc(2026, 12, 19),
        ),
      ],
    ),
  );
}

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
