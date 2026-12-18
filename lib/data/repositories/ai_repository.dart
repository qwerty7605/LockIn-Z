import '../../domain/models/ai_usage.dart';
import '../services/key_store.dart';
import '../services/open_ai.dart';
import 'settings_repository.dart';

export '../services/open_ai.dart' show AiAnswer, AiException, AiProblem;

/// The AI the study tools use: OpenAI, with the user's own key, which only
/// this phone keeps. Counts what each request uses, to compare with the
/// bill.
class AiRepository {
  AiRepository(
    this._settings, {
    this._keyStore = const KeyStore(),
    OpenAi? openAi,
  }) : _openAi = openAi ?? OpenAi();

  final SettingsRepository _settings;
  final KeyStore _keyStore;
  final OpenAi _openAi;

  /// Cheap, and good enough for notes.
  static const defaultModel = 'gpt-4o-mini';

  Future<void> _counting = Future.value();

  Future<bool> hasKey() async => (await _key()) != null;

  /// The key's last four characters, to tell keys apart; null if there's
  /// none.
  Future<String?> keyEnding() async {
    final key = await _key();
    return key?.substring(key.length < 4 ? 0 : key.length - 4);
  }

  /// Checks [key] with OpenAI, then keeps it. Throws [AiException] if
  /// OpenAI doesn't accept it.
  Future<void> saveKey(String key) async {
    final trimmed = key.trim();
    if (trimmed.isEmpty) throw const AiException(AiProblem.noKey);
    await _openAi.checkKey(trimmed);
    await _keyStore.write(trimmed);
  }

  Future<void> removeKey() => _keyStore.delete();

  /// The OpenAI model to use.
  Future<String> model() async => await _settings.aiModel() ?? defaultModel;

  /// Uses [model], or [defaultModel] if it's blank.
  Future<void> setModel(String model) {
    final trimmed = model.trim();
    return _settings.setAiModel(
      trimmed.isEmpty || trimmed == defaultModel ? null : trimmed,
    );
  }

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
    final key = await _key();
    if (key == null) throw const AiException(AiProblem.noKey);
    try {
      final answer = await _openAi.ask(
        key: key,
        model: await model(),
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

  Future<String?> _key() async {
    final key = (await _keyStore.read())?.trim();
    return key == null || key.isEmpty ? null : key;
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
