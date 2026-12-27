import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:lockin_z/data/services/open_ai.dart';

import '../../helpers/ai.dart';
import '../../helpers/sign_in_page.dart';

void main() {
  Future<AiAnswer> ask(OpenAi openAi, {String? effort = 'low'}) => openAi.ask(
    model: 'gpt-6-luna',
    effort: effort,
    instructions: 'Be brief.',
    text: 'Cells are small.',
    schemaName: 'summary',
    schema: {'type': 'object'},
  );

  test(
    'puts the task after the text, so requests on it start the same',
    () async {
      final openAi = FakeOpenAi(
        (_) => chatAnswer({}, input: 3000, reused: 2900, output: 20),
      );

      final answer = await openAi.ask(
        model: 'gpt-6-luna',
        instructions: 'Be brief.',
        text: 'Cells are small.',
        task: 'Make a quiz.',
        schemaName: 'study',
        schema: {'type': 'object'},
      );

      expect(jsonDecode(openAi.requests.single.body)['messages'], [
        {'role': 'system', 'content': 'Be brief.'},
        {'role': 'user', 'content': 'Cells are small.'},
        {'role': 'system', 'content': 'Make a quiz.'},
      ]);
      // What OpenAI read again from the request before.
      expect(answer.tokens.reused, 2900);
      expect(answer.tokens.stored, 0);
    },
  );

  test('asks the server for an answer shaped like the schema', () async {
    final openAi = FakeOpenAi((_) => chatAnswer({'summary': 'Small cells'}));

    final answer = await ask(openAi);

    expect(answer.json, {'summary': 'Small cells'});
    expect(answer.tokens.input, 1000);
    expect(answer.tokens.output, 200);
    final request = openAi.requests.single;
    expect(
      request.url.toString(),
      'https://ai.example.test/v1/chat/completions',
    );
    // The server adds the key.
    expect(request.headers.containsKey('Authorization'), isFalse);
    final body = jsonDecode(request.body);
    expect(body['model'], 'gpt-6-luna');
    expect(body['reasoning_effort'], 'low');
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

  group('with a plan', () {
    const trial = {'plan': 'trial', 'pdfs': 5, 'left': 3.2};

    test('shows its pass, and reads what is left', () async {
      final openAi = FakeOpenAi((_) {
        final answer = chatAnswer({'summary': 'Small'});
        return http.Response.bytes(
          answer.bodyBytes,
          200,
          headers: {...answer.headers, 'x-plan': jsonEncode(trial)},
        );
      });
      final answer = await openAi.ask(
        model: 'gpt-6-luna',
        instructions: 'Be brief.',
        text: 'Cells are small.',
        schemaName: 'summary',
        schema: {'type': 'object'},
        pass: 'ab' * 32,
      );
      expect(
        openAi.requests.single.headers['Authorization'],
        'Bearer ${'ab' * 32}',
      );
      expect(answer.plan!.left, 3.2);
    });

    test('an odd word on what is left changes nothing', () async {
      for (final odd in ['', '{', '[1]', '{"plan":"gold"}']) {
        final openAi = FakeOpenAi((_) {
          final answer = chatAnswer({'summary': 'Small'});
          return http.Response.bytes(
            answer.bodyBytes,
            200,
            headers: {'x-plan': odd},
          );
        });
        final answer = await ask(openAi);
        expect(answer.json, {'summary': 'Small'});
        expect(answer.plan, isNull);
      }
    });

    test('says why it can make nothing, and what is left', () async {
      for (final (code, status, problem) in [
        ('needs_plan', 402, AiProblem.needsPlan),
        ('plan_ended', 402, AiProblem.planEnded),
        ('trial_used', 402, AiProblem.trialUsed),
        ('used_up', 402, AiProblem.usedUp),
        ('one_at_a_time', 429, AiProblem.oneAtATime),
      ]) {
        final openAi = FakeOpenAi(
          (_) => http.Response(
            jsonEncode({
              'error': {'message': 'No', 'code': code},
              'yours': trial,
            }),
            status,
          ),
        );
        await expectLater(
          ask(openAi),
          throwsA(
            isA<AiException>()
                .having((e) => e.problem, 'problem', problem)
                .having((e) => e.plan?.left, 'left', 3.2),
          ),
        );
      }
    });
  });

  test("doesn't ask a model that can't think to think", () async {
    final openAi = FakeOpenAi((_) => chatAnswer({}));

    await ask(openAi, effort: null);

    expect(openAi.chats.single.containsKey('reasoning_effort'), isFalse);
  });

  test('takes only https addresses as servers', () {
    expect(
      OpenAi.serverFrom(' https://lockin.example.workers.dev '),
      Uri.parse('https://lockin.example.workers.dev'),
    );
    expect(OpenAi.serverFrom(''), isNull);
    expect(OpenAi.serverFrom('http://lockin.example.dev'), isNull);
    expect(OpenAi.serverFrom('lockin.example.dev'), isNull);
    expect(OpenAi.configuredServer, isNull);
  });

  Future<AiException> failure(OpenAi openAi) async {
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

    expect(await problem(401, 'invalid_api_key'), AiProblem.serverKey);
    expect(await problem(500, 'no_server_key'), AiProblem.serverKey);
    expect(await problem(429, 'insufficient_quota'), AiProblem.noCredit);
    expect(await problem(429, 'rate_limit_exceeded'), AiProblem.busy);
    expect(await problem(429, 'daily_limit'), AiProblem.dayLimit);
    expect(await problem(429, 'monthly_limit'), AiProblem.monthLimit);
    expect(await problem(413, 'too_long'), AiProblem.notesTooLong);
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

  test('a Wi-Fi that wants a sign-in first counts as no internet', () async {
    final error = await failure(OpenAi(server: await signInPage()));

    expect(error.problem, AiProblem.offline);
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
