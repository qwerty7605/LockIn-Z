import 'dart:convert';

import '../../domain/models/ai_usage.dart';
import '../../domain/models/notebook_text.dart';
import '../../domain/models/summary.dart';
import '../database/app_database.dart';
import 'ai_repository.dart';
import 'notebook_text_repository.dart';

/// Thrown when a notebook has no words for the AI to study.
class NothingToStudyException implements Exception {
  const NothingToStudyException(this.notebookText);

  /// What was read, to say why there was nothing.
  final NotebookText notebookText;
}

/// What the AI made, what it used, and what it read.
class Made<T> {
  const Made(this.value, {required this.tokens, required this.source});

  final T value;
  final AiTokens tokens;
  final NotebookText source;
}

/// Study material the AI makes from a notebook's notes, and keeps.
class StudyRepository {
  StudyRepository(
    this._db, {
    required this._aiRepository,
    required this._notebookTextRepository,
    DateTime Function()? clock,
  }) : _clock = clock ?? (() => DateTime.now().toUtc());

  final AppDatabase _db;
  final AiRepository _aiRepository;
  final NotebookTextRepository _notebookTextRepository;
  final DateTime Function() _clock;

  /// What every request tells the AI about the notes it gets.
  static const _aboutNotes =
      'You help a student study. You get the text of one of their '
      'notebooks, page by page: typed notes, handwriting read by a computer, '
      'which may have small reading mistakes, and the text of PDF pages. '
      "Use only what the notes say: don't add facts from elsewhere. Keep "
      'names, numbers, dates, formulas and definitions exactly as written, '
      'but fix obvious reading mistakes. Write in the language the notes '
      'are mostly in.';

  /// The latest summary of [notebookId]; null if there's none.
  Future<NotebookSummary?> summary(String notebookId) async {
    final row = await (_db.select(
      _db.summaries,
    )..where((row) => row.notebookId.equals(notebookId))).getSingleOrNull();
    if (row == null) return null;
    return NotebookSummary(
      notebookId: row.notebookId,
      sections: NotebookSummary.sectionsFromJson(jsonDecode(row.content)),
      createdAt: row.createdAt,
    );
  }

  /// Has the AI summarize [notebookId]'s notes, and keeps the summary in
  /// place of the one before. Throws [NothingToStudyException] if the
  /// notebook has no words, or [AiException] if the AI can't answer.
  Future<Made<NotebookSummary>> makeSummary(String notebookId) async {
    final notes = await _notes(notebookId);
    final answer = await _aiRepository.ask(
      instructions:
          '$_aboutNotes\n\nSummarize the main ideas for revising. Group them '
          'into sections, in the order the notes cover them, each with a '
          'short heading and a few short points of one sentence or less. '
          'Use more sections for longer notes, and leave nothing important '
          'out.',
      text: notes.text,
      schemaName: 'summary',
      schema: _object({
        'sections': _list(
          _object({'heading': _string, 'points': _list(_string)}),
        ),
      }),
    );
    final sections = NotebookSummary.sectionsFromJson(answer.json['sections']);
    if (sections.isEmpty) {
      throw AiException(
        AiProblem.failed,
        detail: 'The summary was empty',
        tokens: answer.tokens,
      );
    }
    final summary = NotebookSummary(
      notebookId: notebookId,
      sections: sections,
      createdAt: _clock(),
    );
    await _db
        .into(_db.summaries)
        .insertOnConflictUpdate(
          SummariesCompanion.insert(
            notebookId: notebookId,
            content: jsonEncode(summary.sectionsJson()),
            createdAt: summary.createdAt,
          ),
        );
    return Made(summary, tokens: answer.tokens, source: notes);
  }

  Future<NotebookText> _notes(String notebookId) async {
    final notes = await _notebookTextRepository.read(notebookId);
    if (notes.isEmpty) throw NothingToStudyException(notes);
    return notes;
  }

  // JSON schemas, in the strict form OpenAI's structured answers need:
  // every property required, and no others allowed.
  static const _string = {'type': 'string'};

  static Map<String, Object?> _list(Map<String, Object?> items) => {
    'type': 'array',
    'items': items,
  };

  static Map<String, Object?> _object(Map<String, Object?> properties) => {
    'type': 'object',
    'properties': properties,
    'required': properties.keys.toList(),
    'additionalProperties': false,
  };
}
