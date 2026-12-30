import '../../domain/models/ai_usage.dart';
import '../services/open_ai.dart';
import 'plan_repository.dart';
import 'settings_repository.dart';

export '../services/open_ai.dart' show AiAnswer, AiException, AiProblem;

/// Whether this is the developer's own copy of the app, built with
/// `--dart-define=SHOW_AI_COSTS=true`. Only that one tells what the AI costs,
/// and what's behind it when it doesn't work.
const showsAiCosts = bool.fromEnvironment('SHOW_AI_COSTS');

/// The AI the study tools use: OpenAI, through the app's AI server, which
/// holds the developer's key. Counts what each request uses, to compare
/// with the bill, and uses the plan in [plans] once the server asks for one.
class AiRepository {
  AiRepository(
    this._settings, {
    OpenAi? openAi,
    this._plans,
    this.showsCosts = showsAiCosts,
  }) : _openAi = openAi ?? OpenAi();

  final SettingsRepository _settings;
  final OpenAi _openAi;
  final PlanRepository? _plans;

  /// OpenAI's cheapest model, and good enough for notes. It replaces
  /// gpt-4o-mini, which OpenAI turns off on 2027-01-14. The server must
  /// allow it.
  static const model = 'gpt-6-luna';

  /// How long [model] thinks before it answers: a little, so it checks
  /// its work without keeping people waiting. Thinking is paid for like
  /// writing. The server must allow it.
  static const effort = 'low';

  Future<void> _counting = Future.value();

  /// Whether to tell what the AI costs, and what's behind it when it doesn't
  /// work; see [showsAiCosts].
  final bool showsCosts;

  /// Whether this build has an AI server to ask.
  bool get isAvailable => _openAi.isSetUp;

  Future<AiUsage> usage() => _settings.aiUsage();

  /// Starts counting from zero.
  Future<void> resetUsage() =>
      _count(() => _settings.setAiUsage(const AiUsage()));

  /// Gives the AI the [instructions], the [text] to work on and then the
  /// [task], and asks for an answer shaped like the JSON [schema], named
  /// [schemaName]. What changes between requests goes in the [task], so
  /// OpenAI can reuse the rest (see [OpenAi.ask]). Counts what it uses,
  /// even when it fails. Who needs a plan and has none gets the free try,
  /// if there is one.
  /// Throws [AiException] if it can't answer.
  Future<AiAnswer> ask({
    required String instructions,
    required String text,
    required String schemaName,
    required Map<String, Object?> schema,
    String? task,
  }) async {
    Future<AiAnswer> askOnce() async => _openAi.ask(
      model: model,
      effort: effort,
      instructions: instructions,
      text: text,
      task: task,
      schemaName: schemaName,
      schema: schema,
      pass: await _plans?.pass(),
    );
    try {
      final answer = await _withPlan(askOnce);
      await _add(answer.tokens);
      await _plans?.told(answer.plan);
      return answer;
    } on AiException catch (error) {
      if (error.tokens.total > 0) await _add(error.tokens);
      await _plans?.told(error.plan);
      rethrow;
    }
  }

  /// Has [ask] ask again if it turns out the user needs a plan, and there's
  /// one to get.
  Future<AiAnswer> _withPlan(Future<AiAnswer> Function() ask) async {
    try {
      return await ask();
    } on AiException catch (error) {
      if (error.problem != AiProblem.needsPlan || !await _getPlan()) rethrow;
    }
    return ask();
  }

  /// Gets the plan the user has elsewhere, or the free try. Returns whether
  /// they have one now.
  Future<bool> _getPlan() async {
    try {
      return await _plans?.getStarted() ?? false;
    } on PlanException catch (error) {
      throw AiException(switch (error.problem) {
        PlanProblem.offline => AiProblem.offline,
        PlanProblem.tooOften => AiProblem.tooManyTrials,
        _ => AiProblem.needsPlan,
      });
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
