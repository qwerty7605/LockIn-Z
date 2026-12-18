import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../../domain/models/ai_usage.dart';

/// Why the AI couldn't answer.
enum AiProblem {
  /// No OpenAI key has been pasted yet.
  noKey,

  /// OpenAI doesn't accept the key: mistyped, deleted, or of no project.
  badKey,

  /// The OpenAI account has no credit left, or reached its spending limit.
  noCredit,

  /// Too many requests at once, or OpenAI is busy or down. Trying later
  /// helps.
  busy,

  /// OpenAI has no model by the name picked, or the key can't use it.
  unknownModel,

  offline,

  /// It took too long to answer.
  slow,

  /// The AI declined to answer.
  refused,

  /// The answer was longer than the AI can write at once, so it was cut off.
  tooLong,

  /// Anything else; see [AiException.detail].
  failed,
}

class AiException implements Exception {
  const AiException(
    this.problem, {
    this.detail,
    this.tokens = const AiTokens(),
  });

  final AiProblem problem;

  /// OpenAI's own words about it, if any.
  final String? detail;

  /// What was used, and charged, before it failed.
  final AiTokens tokens;

  @override
  String toString() =>
      'AiException: ${problem.name}${detail == null ? '' : ': $detail'}';
}

/// What the AI answered, and what it used.
class AiAnswer {
  const AiAnswer(this.json, this.tokens);

  /// The answer, in the shape the request asked for.
  final Map<String, Object?> json;
  final AiTokens tokens;
}

/// Talks to OpenAI's API with the user's own key.
class OpenAi {
  OpenAi({http.Client Function()? newClient})
    : _newClient = newClient ?? http.Client.new;

  final http.Client Function() _newClient;

  static const _host = 'api.openai.com';

  /// Long notes can take a minute or more to answer.
  static const timeout = Duration(minutes: 3);

  /// Checks that OpenAI accepts [key], without using any tokens. Throws
  /// [AiException] if not.
  Future<void> checkKey(String key) => _send(
    (client) =>
        client.get(Uri.https(_host, '/v1/models'), headers: _headers(key)),
  ).then((_) {});

  /// Gives [model] the [instructions] and the [text] to work on, and asks
  /// for an answer shaped like the JSON [schema], named [schemaName].
  /// Throws [AiException] if it can't answer.
  Future<AiAnswer> ask({
    required String key,
    required String model,
    required String instructions,
    required String text,
    required String schemaName,
    required Map<String, Object?> schema,
  }) async {
    final body = await _send(
      (client) => client.post(
        Uri.https(_host, '/v1/chat/completions'),
        headers: {..._headers(key), 'Content-Type': 'application/json'},
        body: jsonEncode({
          'model': model,
          'messages': [
            {'role': 'system', 'content': instructions},
            {'role': 'user', 'content': text},
          ],
          'response_format': {
            'type': 'json_schema',
            'json_schema': {
              'name': schemaName,
              'strict': true,
              'schema': schema,
            },
          },
        }),
      ),
    );
    final usage = body['usage'];
    final tokens = usage is Map
        ? AiTokens(
            input: _count(usage['prompt_tokens']),
            output: _count(usage['completion_tokens']),
          )
        : const AiTokens();
    final choices = body['choices'];
    final choice = choices is List && choices.isNotEmpty ? choices.first : null;
    final message = choice is Map ? choice['message'] : null;
    if (message is! Map) {
      throw AiException(AiProblem.failed, detail: 'No answer', tokens: tokens);
    }
    final refusal = message['refusal'];
    if (refusal is String && refusal.isNotEmpty) {
      throw AiException(AiProblem.refused, detail: refusal, tokens: tokens);
    }
    if (choice['finish_reason'] == 'length') {
      throw AiException(AiProblem.tooLong, tokens: tokens);
    }
    try {
      final json = jsonDecode(message['content'] as String);
      if (json is Map<String, Object?>) return AiAnswer(json, tokens);
    } on Object {
      // Below.
    }
    throw AiException(
      AiProblem.failed,
      detail: 'Unreadable answer',
      tokens: tokens,
    );
  }

  static Map<String, String> _headers(String key) => {
    'Authorization': 'Bearer ${key.trim()}',
  };

  static int _count(Object? value) => value is int && value > 0 ? value : 0;

  /// Sends a request with a new client and reads the JSON it gets back.
  Future<Map<String, Object?>> _send(
    Future<http.Response> Function(http.Client client) request,
  ) async {
    final client = _newClient();
    final http.Response response;
    try {
      response = await request(client).timeout(timeout);
    } on TimeoutException {
      throw const AiException(AiProblem.slow);
    } on SocketException {
      throw const AiException(AiProblem.offline);
    } on http.ClientException catch (error) {
      throw AiException(AiProblem.offline, detail: error.message);
    } finally {
      client.close();
    }
    Object? json;
    try {
      json = jsonDecode(utf8.decode(response.bodyBytes));
    } on FormatException {
      json = null;
    }
    final body = json is Map<String, Object?>
        ? json
        : const <String, Object?>{};
    if (response.statusCode == 200) return body;
    final error = body['error'];
    final code = error is Map ? error['code'] : null;
    final detail = error is Map && error['message'] is String
        ? error['message'] as String
        : 'HTTP ${response.statusCode}';
    throw AiException(switch (response.statusCode) {
      401 => AiProblem.badKey,
      429 when code == 'insufficient_quota' => AiProblem.noCredit,
      429 || >= 500 => AiProblem.busy,
      404 => AiProblem.unknownModel,
      _ when code == 'model_not_found' => AiProblem.unknownModel,
      _ => AiProblem.failed,
    }, detail: detail);
  }
}
