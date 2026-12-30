import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../../domain/models/ai_usage.dart';
import '../../domain/models/outside_values.dart';
import '../../domain/models/study_plan.dart';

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

  /// The study tools were used as much as the server lets them be in a day,
  /// by this home or by everyone together.
  dayLimit,

  /// As [dayLimit], in a month.
  monthLimit,

  /// The study tools need a plan, and the user has none.
  needsPlan,

  /// The user's plan ended.
  planEnded,

  /// The free try is used up.
  trialUsed,

  /// The plan is used up until it has new PDFs, or a refill.
  usedUp,

  /// What's left of the plan may all go to what's being made with it now.
  oneAtATime,

  /// Too many people started a free try on this network today.
  tooManyTrials,

  /// The notes sent are longer than the server takes.
  notesTooLong,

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

  /// It answered, but with nothing the user doesn't have yet.
  nothingNew,

  /// Anything else; see [AiException.detail].
  failed,
}

class AiException implements Exception {
  const AiException(
    this.problem, {
    this.detail,
    this.tokens = const AiTokens(),
    this.plan,
  });

  final AiProblem problem;

  /// OpenAI's own words about it, if any.
  final String? detail;

  /// What was used, and charged, before it failed.
  final AiTokens tokens;

  /// What's left of the user's plan, if the server says.
  final MyPlan? plan;

  @override
  String toString() =>
      'AiException: ${problem.name}${detail == null ? '' : ': $detail'}';
}

/// What the AI answered, and what it used.
class AiAnswer {
  const AiAnswer(this.json, this.tokens, {this.plan});

  /// The answer, in the shape the request asked for.
  final Map<String, Object?> json;
  final AiTokens tokens;

  /// What's left of the user's plan, if the server says.
  final MyPlan? plan;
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

  /// Gives [model] the [instructions], the [text] to work on and then the
  /// [task], and asks for an answer shaped like the JSON [schema], named
  /// [schemaName]. A model that thinks before it answers does so with the
  /// [effort] given, such as 'low'; leave it out for one that can't think.
  /// The [pass] shows which plan it's for, once the study tools need one.
  /// Throws [AiException] if it can't answer.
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
    String? pass,
  }) async {
    final server = _server;
    if (server == null) throw const AiException(AiProblem.noServer);
    final path = server.path.endsWith('/')
        ? server.path.substring(0, server.path.length - 1)
        : server.path;
    final (:body, :plan) = await _send(
      (client) => client.post(
        server.replace(path: '$path/v1/chat/completions'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': ?(pass == null ? null : 'Bearer $pass'),
        },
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
    AiException failed(AiProblem problem, [String? detail]) =>
        AiException(problem, detail: detail, tokens: tokens, plan: plan);
    if (message is! Map) throw failed(AiProblem.failed, 'No answer');
    final refusal = message['refusal'];
    if (refusal is String && refusal.isNotEmpty) {
      throw failed(AiProblem.refused, refusal);
    }
    if (choice['finish_reason'] == 'length') throw failed(AiProblem.tooLong);
    try {
      final json = safeJson(jsonDecode(message['content'] as String));
      if (json is Map<String, Object?>) {
        return AiAnswer(json, tokens, plan: plan);
      }
    } on Object {
      // Below.
    }
    throw failed(AiProblem.failed, 'Unreadable answer');
  }

  static int _count(Object? value) => value is int && value > 0 ? value : 0;

  /// Sends a request with a new client and reads the JSON it gets back, and
  /// what's left of the user's plan if that comes along.
  Future<({Map<String, Object?> body, MyPlan? plan})> _send(
    Future<http.Response> Function(http.Client client) request,
  ) async {
    final client = _newClient();
    final http.Response response;
    try {
      response = await request(client).timeout(timeout);
    } on TimeoutException {
      throw const AiException(AiProblem.slow);
    } on IOException {
      // Also what a Wi-Fi's sign-in page does to a safe connection.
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
    if (response.statusCode == 200) {
      return (body: body, plan: _planIn(response.headers['x-plan']));
    }
    final error = body['error'];
    final code = error is Map ? error['code'] : null;
    final detail = error is Map && error['message'] is String
        ? error['message'] as String
        : 'HTTP ${response.statusCode}';
    throw AiException(
      switch (response.statusCode) {
        _ when code == 'needs_plan' => AiProblem.needsPlan,
        _ when code == 'plan_ended' => AiProblem.planEnded,
        _ when code == 'trial_used' => AiProblem.trialUsed,
        _ when code == 'used_up' => AiProblem.usedUp,
        _ when code == 'one_at_a_time' => AiProblem.oneAtATime,
        401 => AiProblem.serverKey,
        _ when code == 'no_server_key' => AiProblem.serverKey,
        429 when code == 'insufficient_quota' => AiProblem.noCredit,
        429 when code == 'daily_limit' => AiProblem.dayLimit,
        429 when code == 'monthly_limit' => AiProblem.monthLimit,
        429 || >= 500 => AiProblem.busy,
        413 => AiProblem.notesTooLong,
        404 => AiProblem.unknownModel,
        _ when code == 'model_not_found' => AiProblem.unknownModel,
        _ => AiProblem.failed,
      },
      detail: detail,
      plan: MyPlan.fromJson(body['yours']),
    );
  }

  static MyPlan? _planIn(String? header) {
    if (header == null) return null;
    try {
      return MyPlan.fromJson(jsonDecode(header));
    } on FormatException {
      return null;
    }
  }
}
