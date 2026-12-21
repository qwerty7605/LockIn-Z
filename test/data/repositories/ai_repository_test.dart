import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/ai_repository.dart';
import 'package:lockin_z/data/repositories/settings_repository.dart';

import '../../helpers/ai.dart';

void main() {
  late AppDatabase db;
  setUp(() => db = AppDatabase(NativeDatabase.memory()));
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
}
