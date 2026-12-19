import '../../domain/models/ai_usage.dart';
import '../services/open_ai.dart';
import 'settings_repository.dart';

export '../services/open_ai.dart' show AiAnswer, AiException, AiProblem;

/// The AI the study tools use: OpenAI, through the app's AI server, which
/// holds the developer's key. Counts what each request uses, to compare
/// with the bill.
class AiRepository {
  AiRepository(this._settings, {OpenAi? openAi}) : _openAi = openAi ?? OpenAi();

  final SettingsRepository _settings;
  final OpenAi _openAi;

  /// Cheap, and good enough for notes. The server must allow it.
  static const model = 'gpt-4o-mini';

  Future<void> _counting = Future.value();

  /// Whether this build has an AI server to ask.
  bool get isAvailable => _openAi.isSetUp;

  Future<AiUsage> usage() => _settings.aiUsage();

  /// Starts counting from zero.
  Future<void> resetUsage() =>
      _count(() => _settings.setAiUsage(const AiUsage()));

  /// Gives the AI the [instructions] and the [text] to work on, and asks for
  /// an answer shaped like the JSON [schema], named [schemaName]. Counts
  /// what it uses, even when it fails. Throws [AiException] if it can't
  /// answer.
  Future<AiAnswer> ask({
    required String instructions,
    required String text,
    required String schemaName,
    required Map<String, Object?> schema,
  }) async {
    try {
      final answer = await _openAi.ask(
        model: model,
        instructions: instructions,
        text: text,
        schemaName: schemaName,
        schema: schema,
      );
      await _add(answer.tokens);
      return answer;
    } on AiException catch (error) {
      if (error.tokens.total > 0) await _add(error.tokens);
      rethrow;
    }
  }

  Future<void> _add(AiTokens tokens) => _count(() async {
    final usage = await _settings.aiUsage();
    await _settings.setAiUsage(usage.plus(tokens, DateTime.now().toUtc()));
  });

  /// Runs [change] after the changes before it, so none are lost.
  Future<void> _count(Future<void> Function() change) {
    final done = _counting.then((_) => change());
    _counting = done.catchError((_) {});
    return done;
  }
}
