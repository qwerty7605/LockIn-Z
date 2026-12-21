import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../../domain/models/ai_usage.dart';

/// Why the AI couldn't answer.
enum AiProblem {
  /// This build of the app has no AI server to ask.
  noServer,

  /// The AI server has no OpenAI key, or OpenAI doesn't accept it.
  serverKey,

  /// The OpenAI account has no credit left, or reached its spending limit.
  noCredit,

  /// Too many requests at once, or OpenAI is busy or down. Trying later
  /// helps.
  busy,

  /// OpenAI has no model by the name asked for, or the server doesn't
  /// allow it.
  unknownModel,

  offline,

  /// It took too long to answer.
  slow,

  /// The AI declined to answer.
  refused,

  /// The answer was longer than the AI can write at once, so it was cut off.
  tooLong,

  /// The study tools are closed to this device: it has no code, or the
  /// server doesn't take its code.
  locked,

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

/// Talks to OpenAI's chat API through the app's AI server (see
/// `server/ai/`), which adds the developer's key, so no key is in the app.
/// The server's address comes from `AI_SERVER_URL` at build time, kept out
/// of the public repo.
class OpenAi {
  OpenAi({Uri? server, http.Client Function()? newClient})
    : _server = server ?? configuredServer,
      _newClient = newClient ?? http.Client.new;

  final Uri? _server;
  final http.Client Function() _newClient;

  /// The server this build was made with; null if none.
  static final Uri? configuredServer = serverFrom(
    const String.fromEnvironment('AI_SERVER_URL'),
  );

  /// [address] as a server address: https, or null if it's no such thing.
  static Uri? serverFrom(String address) {
    final uri = Uri.tryParse(address.trim());
    return uri != null && uri.isScheme('https') && uri.host.isNotEmpty
        ? uri
        : null;
  }

  /// Long notes can take a minute or more to answer.
  static const timeout = Duration(minutes: 3);

  /// Whether there's a server to ask.
  bool get isSetUp => _server != null;

  /// [path] on the server. Throws [AiException] if there's none.
  Uri _uri(String path) {
    final server = _server;
    if (server == null) throw const AiException(AiProblem.noServer);
    final base = server.path.endsWith('/')
        ? server.path.substring(0, server.path.length - 1)
        : server.path;
    return server.replace(path: '$base$path');
  }

  /// Checks that [code] opens the study tools, without asking the AI
  /// anything. Throws [AiException]: [AiProblem.locked] if it doesn't.
  Future<void> checkCode(String code) async {
    final uri = _uri('/v1/access');
    await _send(
      (client) => client.get(uri, headers: {'X-Study-Code': code}),
    );
  }

  /// Gives [model] the [instructions], the [text] to work on and then the
  /// [task], and asks for an answer shaped like the JSON [schema], named
  /// [schemaName]. A model that thinks before it answers does so with the
  /// [effort] given, such as 'low'; leave it out for one that can't think.
  /// The [code] opens the study tools on the server. Throws [AiException]
  /// if it can't answer.
  ///
  /// OpenAI keeps what a request starts with for a while, and reads it
  /// again at a tenth of the price when the next request starts the same,
  /// shape included. So what changes from one request to the next goes in
  /// the [task], after the [text].
  Future<AiAnswer> ask({
    required String model,
    required String instructions,
    required String text,
    required String schemaName,
    required Map<String, Object?> schema,
    String? task,
    String? effort,
    String? code,
  }) async {
    final uri = _uri('/v1/chat/completions');
    final body = await _send(
      (client) => client.post(
        uri,
        headers: {'Content-Type': 'application/json', 'X-Study-Code': ?code},
        body: jsonEncode({
          'model': model,
          'messages': [
            {'role': 'system', 'content': instructions},
            {'role': 'user', 'content': text},
            if (task != null) {'role': 'system', 'content': task},
          ],
          'response_format': {
            'type': 'json_schema',
            'json_schema': {
              'name': schemaName,
              'strict': true,
              'schema': schema,
            },
          },
          'reasoning_effort': ?effort,
        }),
      ),
    );
    final usage = body['usage'];
    final read = usage is Map ? usage['prompt_tokens_details'] : null;
    final tokens = usage is Map
        ? AiTokens(
            input: _count(usage['prompt_tokens']),
            output: _count(usage['completion_tokens']),
            reused: read is Map ? _count(read['cached_tokens']) : 0,
            stored: read is Map ? _count(read['cache_write_tokens']) : 0,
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
      _ when code == 'locked' => AiProblem.locked,
      401 => AiProblem.serverKey,
      _ when code == 'no_server_key' => AiProblem.serverKey,
      429 when code == 'insufficient_quota' => AiProblem.noCredit,
      429 || >= 500 => AiProblem.busy,
      404 => AiProblem.unknownModel,
      _ when code == 'model_not_found' => AiProblem.unknownModel,
      _ => AiProblem.failed,
    }, detail: detail);
  }
}
