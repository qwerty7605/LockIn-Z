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

  /// OpenAI's cheapest model, and good enough for notes. It replaces
  /// gpt-4o-mini, which OpenAI turns off on 2027-01-14. The server must
  /// allow it.
  static const model = 'gpt-6-luna';

  /// How long [model] thinks before it answers: a little, so it checks
  /// its work without keeping people waiting. Thinking is paid for like
  /// writing. The server must allow it.
  static const effort = 'low';

  Future<void> _counting = Future.value();

  /// Whether this build has an AI server to ask.
  bool get isAvailable => _openAi.isSetUp;

  /// Whether a code has opened the study tools on this device. They're
  /// closed to everyone else, as each use is paid for by the developer.
  Future<bool> isUnlocked() async => await _settings.studyCode() != null;

  /// Checks [code] with the server, and keeps it if it opens the study
  /// tools. Throws [AiException]: [AiProblem.locked] if it doesn't.
  Future<void> unlock(String code) async {
    final typed = code.trim();
    if (typed.isEmpty) throw const AiException(AiProblem.locked);
    await _openAi.checkCode(typed);
    await _settings.setStudyCode(typed);
  }

  Future<AiUsage> usage() => _settings.aiUsage();

  /// Starts counting from zero.
  Future<void> resetUsage() =>
      _count(() => _settings.setAiUsage(const AiUsage()));

  /// Gives the AI the [instructions], the [text] to work on and then the
  /// [task], and asks for an answer shaped like the JSON [schema], named
  /// [schemaName]. What changes between requests goes in the [task], so
  /// OpenAI can reuse the rest (see [OpenAi.ask]). Counts what it uses,
  /// even when it fails. Throws [AiException] if it can't answer, with
  /// [AiProblem.locked] when no code has opened the study tools here.
  Future<AiAnswer> ask({
    required String instructions,
    required String text,
    required String schemaName,
    required Map<String, Object?> schema,
    String? task,
  }) async {
    if (!isAvailable) throw const AiException(AiProblem.noServer);
    final code = await _settings.studyCode();
    if (code == null) throw const AiException(AiProblem.locked);
    try {
      final answer = await _openAi.ask(
        model: model,
        effort: effort,
        instructions: instructions,
        text: text,
        task: task,
        schemaName: schemaName,
        schema: schema,
        code: code,
      );
      await _add(answer.tokens);
      return answer;
    } on AiException catch (error) {
      if (error.tokens.total > 0) await _add(error.tokens);
      // The server doesn't take the code anymore.
      if (error.problem == AiProblem.locked) await _settings.setStudyCode(null);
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
