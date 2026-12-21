import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:lockin_z/data/services/open_ai.dart';

/// An [OpenAi] asking [testServer], whose requests [answer] answers, and that keeps them in
/// [requests].
class FakeOpenAi extends OpenAi {
  FakeOpenAi([FutureOr<http.Response> Function(http.Request request)? answer])
    : this._(<http.Request>[], answer, testServer);

  /// One that has no AI server, as builds made without one.
  FakeOpenAi.withoutServer() : this._(<http.Request>[], null, null);

  FakeOpenAi._(
    this.requests,
    FutureOr<http.Response> Function(http.Request)? answer,
    Uri? server,
  ) : super(
        server: server,
        newClient: () => MockClient((request) async {
          requests.add(request);
          return (answer ?? (_) => openAiError(500))(request);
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

/// The AI server tests ask.
final testServer = Uri.parse('https://ai.example.test/');

/// The code the tests' study tools are opened with.
const testStudyCode = 'TEST-CODE-1234';

/// The AI server's answer to a check of a code: it takes only [works].
http.Response accessAnswer(http.Request request, {required String works}) =>
    request.headers['X-Study-Code'] == works
    ? http.Response(jsonEncode({'open': true}), 200)
    : openAiError(403, code: 'locked');

/// What a [chat] request said before the notes, the same every time.
String instructionsOf(Map<String, Object?> chat) => _message(chat, 0);

/// The notes a [chat] request sent.
String notesOf(Map<String, Object?> chat) => _message(chat, 1);

/// What a [chat] request asked to make from the notes, after them.
String taskOf(Map<String, Object?> chat) => _message(chat, 2);

String _message(Map<String, Object?> chat, int index) =>
    ((chat['messages'] as List)[index] as Map)['content'] as String;

/// OpenAI's answer to a chat request, with [json] as what the AI wrote.
http.Response chatAnswer(
  Object? json, {
  int input = 1000,
  int output = 200,
  int reused = 0,
  int stored = 0,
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
        'prompt_tokens_details': {
          'cached_tokens': reused,
          'cache_write_tokens': stored,
          'audio_tokens': 0,
        },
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
