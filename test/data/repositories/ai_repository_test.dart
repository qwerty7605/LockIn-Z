import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/ai_repository.dart';
import 'package:lockin_z/data/repositories/settings_repository.dart';
import 'package:lockin_z/domain/models/ai_usage.dart';

import '../../helpers/ai.dart';

void main() {
  late AppDatabase db;
  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    await SettingsRepository(db).setStudyCode(testStudyCode);
  });
  tearDown(() => db.close());

  AiRepository repository(FakeOpenAi openAi) =>
      AiRepository(SettingsRepository(db), openAi: openAi);

  Future<AiAnswer> ask(AiRepository ai) => ai.ask(
    instructions: 'Summarize.',
    text: 'Notes',
    schemaName: 'summary',
    schema: const {},
  );

  test('says whether this build has an AI server', () {
    expect(repository(FakeOpenAi()).isAvailable, isTrue);
    expect(repository(FakeOpenAi.withoutServer()).isAvailable, isFalse);
  });

  test('without a server, asks no one', () async {
    final openAi = FakeOpenAi.withoutServer();

    await expectLater(
      ask(repository(openAi)),
      throwsA(
        isA<AiException>().having(
          (e) => e.problem,
          'problem',
          AiProblem.noServer,
        ),
      ),
    );
    expect(openAi.requests, isEmpty);
  });

  test('asks gpt-6-luna, thinking a little', () async {
    final openAi = FakeOpenAi((_) => chatAnswer({}));

    await ask(repository(openAi));

    expect(openAi.chats.single['model'], 'gpt-6-luna');
    expect(openAi.chats.single['reasoning_effort'], 'low');
  });

  test('counts what every request uses, failed ones too', () async {
    var call = 0;
    final ai = repository(
      FakeOpenAi(
        (_) => ++call == 3
            ? chatAnswer({}, finish: 'length', input: 10, output: 20)
            : chatAnswer({}, input: 1000, output: 200),
      ),
    );

    await Future.wait([ask(ai), ask(ai)]);
    await expectLater(ask(ai), throwsA(isA<AiException>()));
    final usage = await ai.usage();

    expect(usage.requests, 3);
    expect(usage.tokens.input, 2010);
    expect(usage.tokens.output, 420);
    expect(usage.since, isNotNull);
    // 2010 × $0.10 + 420 × $0.50 per million.
    expect(usage.costWith('gpt-6-luna'), closeTo(0.000411, 1e-9));
    // 2010 × $0.15 + 420 × $0.60 per million.
    expect(usage.costWith('gpt-4o-mini'), closeTo(0.0005535, 1e-9));
    expect(usage.costWith('some-new-model'), isNull);

    await ai.resetUsage();
    expect((await ai.usage()).requests, 0);
    expect((await ai.usage()).since, isNull);
  });

  test('counts what OpenAI kept and reused, at their own prices', () async {
    var call = 0;
    final ai = repository(
      FakeOpenAi(
        (_) => ++call == 1
            // The first time, OpenAI keeps the notes for the next request.
            ? chatAnswer({}, input: 20000, stored: 19900, output: 1000)
            : chatAnswer({}, input: 20000, reused: 19900, output: 1000),
      ),
    );

    await ask(ai);
    await ask(ai);
    final usage = await ai.usage();

    expect(usage.tokens.input, 40000);
    expect(usage.tokens.reused, 19900);
    expect(usage.tokens.stored, 19900);
    // 200 × $0.10 + 19,900 × $0.125 + 19,900 × $0.01 + 2,000 × $0.50 per
    // million.
    expect(usage.costWith('gpt-6-luna'), closeTo(0.0037065, 1e-9));
    // gpt-4o-mini charges nothing more to keep: 20,100 × $0.15 + 19,900 ×
    // $0.075 + 2,000 × $0.60 per million.
    expect(usage.costWith('gpt-4o-mini'), closeTo(0.0057075, 1e-9));
  });

  test('keeps its count of reused tokens', () async {
    final ai = repository(
      FakeOpenAi((_) => chatAnswer({}, input: 5000, reused: 4000)),
    );

    await ask(ai);

    expect(AiUsage.fromJson((await ai.usage()).toJson()).tokens.reused, 4000);
    // Counts kept before reused tokens were counted still read.
    expect(
      AiUsage.fromJson({'requests': 2, 'input': 10, 'output': 5}).tokens.reused,
      0,
    );
  });

  final locked = isA<AiException>().having(
    (e) => e.problem,
    'problem',
    AiProblem.locked,
  );

  test('without a code, asks no one: the study tools are closed', () async {
    await SettingsRepository(db).setStudyCode(null);
    final openAi = FakeOpenAi((_) => chatAnswer({}));
    final ai = repository(openAi);

    expect(await ai.isUnlocked(), isFalse);
    await expectLater(ask(ai), throwsA(locked));
    expect(openAi.requests, isEmpty);
  });

  test('sends the code with each request', () async {
    final openAi = FakeOpenAi((_) => chatAnswer({}));

    await ask(repository(openAi));

    expect(openAi.requests.single.headers['X-Study-Code'], testStudyCode);
  });

  test('keeps a code only if the server takes it', () async {
    await SettingsRepository(db).setStudyCode(null);
    final openAi = FakeOpenAi(
      (request) => accessAnswer(request, works: 'GOOD-CODE-1234'),
    );
    final ai = repository(openAi);

    await expectLater(ai.unlock('WRONG-CODE-0000'), throwsA(locked));
    await expectLater(ai.unlock('   '), throwsA(locked));
    expect(await ai.isUnlocked(), isFalse);

    await ai.unlock(' GOOD-CODE-1234 ');
    expect(await ai.isUnlocked(), isTrue);
    expect(openAi.requests.last.url.path, '/v1/access');
  });

  test('forgets a code the server no longer takes', () async {
    final ai = repository(
      FakeOpenAi((_) => http.Response('{"error": {"code": "locked"}}', 403)),
    );

    await expectLater(ask(ai), throwsA(locked));
    expect(await ai.isUnlocked(), isFalse);
  });
}
