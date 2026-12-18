import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/ai_repository.dart';
import 'package:lockin_z/data/repositories/settings_repository.dart';

import '../../helpers/ai.dart';

void main() {
  late AppDatabase db;
  late MemoryKeyStore keys;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    keys = MemoryKeyStore();
  });
  tearDown(() => db.close());

  AiRepository repository(FakeOpenAi openAi) =>
      AiRepository(SettingsRepository(db), keyStore: keys, openAi: openAi);

  Future<AiAnswer> ask(AiRepository ai) => ai.ask(
    instructions: 'Summarize.',
    text: 'Notes',
    schemaName: 'summary',
    schema: const {},
  );

  test('keeps a key only once OpenAI accepts it', () async {
    final bad = repository(FakeOpenAi((_) => openAiError(401)));
    await expectLater(
      bad.saveKey('sk-wrong'),
      throwsA(
        isA<AiException>().having(
          (e) => e.problem,
          'problem',
          AiProblem.badKey,
        ),
      ),
    );
    expect(await bad.hasKey(), isFalse);

    final good = repository(FakeOpenAi());
    await good.saveKey('  sk-proj-abcd1234  ');

    expect(keys.key, 'sk-proj-abcd1234');
    expect(await good.keyEnding(), '1234');

    await good.removeKey();
    expect(await good.hasKey(), isFalse);
  });

  test('needs a key to ask', () async {
    final openAi = FakeOpenAi((_) => chatAnswer({}));

    await expectLater(
      ask(repository(openAi)),
      throwsA(
        isA<AiException>().having((e) => e.problem, 'problem', AiProblem.noKey),
      ),
    );
    expect(openAi.requests, isEmpty);
  });

  test('uses gpt-4o-mini unless another model is picked', () async {
    keys.key = 'sk-test';
    final openAi = FakeOpenAi((_) => chatAnswer({}));
    final ai = repository(openAi);

    await ask(ai);
    await ai.setModel(' gpt-4.1-mini ');
    await ask(ai);
    await ai.setModel('');
    await ask(ai);

    expect(
      [for (final chat in openAi.chats) chat['model']],
      ['gpt-4o-mini', 'gpt-4.1-mini', 'gpt-4o-mini'],
    );
  });

  test('counts what every request uses, failed ones too', () async {
    keys.key = 'sk-test';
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
    // 2010 × $0.15 + 420 × $0.60 per million.
    expect(usage.costWith('gpt-4o-mini'), closeTo(0.0005535, 1e-9));
    expect(usage.costWith('some-new-model'), isNull);

    await ai.resetUsage();
    expect((await ai.usage()).requests, 0);
    expect((await ai.usage()).since, isNull);
  });
}
