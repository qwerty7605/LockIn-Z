import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:lockin_z/data/services/key_store.dart';
import 'package:lockin_z/data/services/open_ai.dart';

/// Keeps the key in memory instead of the phone's keystore.
class MemoryKeyStore implements KeyStore {
  MemoryKeyStore([this.key]);

  String? key;

  @override
  Future<String?> read() async => key;

  @override
  Future<void> write(String key) async => this.key = key;

  @override
  Future<void> delete() async => key = null;
}

/// An [OpenAi] whose requests [answer] answers, and that keeps them in
/// [requests].
class FakeOpenAi extends OpenAi {
  FakeOpenAi([FutureOr<http.Response> Function(http.Request request)? answer])
    : this._(<http.Request>[], answer);

  FakeOpenAi._(
    this.requests,
    FutureOr<http.Response> Function(http.Request)? answer,
  ) : super(
        newClient: () => MockClient((request) async {
          requests.add(request);
          return (answer ?? (_) => modelsList())(request);
        }),
      );

  final List<http.Request> requests;

  /// What the chat requests asked, as JSON.
  List<Map<String, Object?>> get chats => [
    for (final request in requests)
      if (request.url.path.endsWith('/chat/completions'))
        jsonDecode(request.body) as Map<String, Object?>,
  ];
}

/// OpenAI's answer to a key check.
http.Response modelsList() =>
    http.Response('{"object": "list", "data": []}', 200);

/// OpenAI's answer to a chat request, with [json] as what the AI wrote.
http.Response chatAnswer(
  Object? json, {
  int input = 1000,
  int output = 200,
  String finish = 'stop',
  String? refusal,
}) => http.Response.bytes(
  utf8.encode(
    jsonEncode({
      'id': 'chatcmpl-1',
      'object': 'chat.completion',
      'choices': [
        {
          'index': 0,
          'message': {
            'role': 'assistant',
            'content': refusal == null ? jsonEncode(json) : null,
            'refusal': refusal,
          },
          'finish_reason': finish,
        },
      ],
      'usage': {
        'prompt_tokens': input,
        'completion_tokens': output,
        'total_tokens': input + output,
      },
    }),
  ),
  200,
  headers: {'content-type': 'application/json'},
);

/// An error from OpenAI.
http.Response openAiError(int status, {String? code, String message = 'No'}) =>
    http.Response(
      jsonEncode({
        'error': {'message': message, 'type': 'error', 'code': code},
      }),
      status,
    );
