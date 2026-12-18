import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/services/open_ai.dart';

import '../../helpers/ai.dart';

void main() {
  Future<AiAnswer> ask(FakeOpenAi openAi) => openAi.ask(
    key: ' sk-test ',
    model: 'gpt-4o-mini',
    instructions: 'Be brief.',
    text: 'Cells are small.',
    schemaName: 'summary',
    schema: {'type': 'object'},
  );

  test('asks for an answer shaped like the schema, with the key', () async {
    final openAi = FakeOpenAi((_) => chatAnswer({'summary': 'Small cells'}));

    final answer = await ask(openAi);

    expect(answer.json, {'summary': 'Small cells'});
    expect(answer.tokens.input, 1000);
    expect(answer.tokens.output, 200);
    final request = openAi.requests.single;
    expect(
      request.url.toString(),
      'https://api.openai.com/v1/chat/completions',
    );
    expect(request.headers['Authorization'], 'Bearer sk-test');
    final body = jsonDecode(request.body);
    expect(body['model'], 'gpt-4o-mini');
    expect(body['messages'], [
      {'role': 'system', 'content': 'Be brief.'},
      {'role': 'user', 'content': 'Cells are small.'},
    ]);
    expect(body['response_format'], {
      'type': 'json_schema',
      'json_schema': {
        'name': 'summary',
        'strict': true,
        'schema': {'type': 'object'},
      },
    });
  });

  test('checks a key without asking anything', () async {
    final openAi = FakeOpenAi();

    await openAi.checkKey('sk-test');

    expect(openAi.requests.single.method, 'GET');
    expect(openAi.requests.single.url.path, '/v1/models');
  });

  Future<AiException> failure(FakeOpenAi openAi) async {
    try {
      await ask(openAi);
    } on AiException catch (error) {
      return error;
    }
    fail('No exception');
  }

  test('tells what went wrong', () async {
    Future<AiProblem> problem(int status, [String? code]) async =>
        (await failure(FakeOpenAi((_) => openAiError(status, code: code))))
            .problem;

    expect(await problem(401, 'invalid_api_key'), AiProblem.badKey);
    expect(await problem(429, 'insufficient_quota'), AiProblem.noCredit);
    expect(await problem(429, 'rate_limit_exceeded'), AiProblem.busy);
    expect(await problem(503), AiProblem.busy);
    expect(await problem(404, 'model_not_found'), AiProblem.unknownModel);
    expect(await problem(400, 'model_not_found'), AiProblem.unknownModel);
    expect(await problem(400), AiProblem.failed);
    expect(
      (await failure(FakeOpenAi((_) => throw const SocketException('No'))))
          .problem,
      AiProblem.offline,
    );
  });

  test('keeps OpenAI\'s words about an error', () async {
    final error = await failure(
      FakeOpenAi((_) => openAiError(400, message: 'Bad schema')),
    );

    expect(error.detail, 'Bad schema');
  });

  test('says when the AI declined or was cut off, with what it used', () async {
    final refused = await failure(
      FakeOpenAi((_) => chatAnswer(null, refusal: "I can't help", output: 5)),
    );
    final cut = await failure(
      FakeOpenAi((_) => chatAnswer({'a': 1}, finish: 'length', output: 16000)),
    );

    expect(refused.problem, AiProblem.refused);
    expect(refused.detail, "I can't help");
    expect(refused.tokens.output, 5);
    expect(cut.problem, AiProblem.tooLong);
    expect(cut.tokens.output, 16000);
  });
}
