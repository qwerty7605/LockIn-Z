import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/ai_repository.dart';
import 'package:lockin_z/data/repositories/plan_repository.dart';
import 'package:lockin_z/data/repositories/settings_repository.dart';
import 'package:lockin_z/data/services/pretend_plans.dart';
import 'package:lockin_z/domain/models/ai_usage.dart';

import '../../helpers/ai.dart';
import '../../helpers/plans.dart';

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

  group('once a plan is needed', () {
    late TryPlans tryout;
    late TroubledPlanServer server;
    late PlanRepository plans;
    late FakeOpenAi openAi;

    /// Asks as the real server answers: each answer costs half a PDF.
    late AiRepository ai;

    setUp(() {
      tryout = TryPlans(SettingsRepository(db));
      server = TroubledPlanServer(tryout.server);
      plans = tryout.open(server: server);
      openAi = FakeOpenAi((_) => chatAnswer({}, input: 0, output: 13000));
      ai = AiRepository(
        SettingsRepository(db),
        openAi: PretendlyPaidAi(
          tryout.server,
          server: testServer,
          newClient: openAi.newClient,
        ),
        plans: plans,
      );
    });
    tearDown(() => plans.dispose());

    Matcher refuses(AiProblem problem) => throwsA(
      isA<AiException>().having((e) => e.problem, 'problem', problem),
    );

    test('the first request starts the free try, and is made', () async {
      await ask(ai);
      expect(openAi.requests, hasLength(1));
      expect(plans.plans.yours!.isTrial, isTrue);
      expect(plans.plans.yours!.left, closeTo(4.5, 1e-9));
    });

    test('it goes on until that is used up', () async {
      for (var i = 0; i < 10; i++) {
        await ask(ai);
      }
      expect(plans.canMake, isFalse);
      await expectLater(ask(ai), refuses(AiProblem.trialUsed));
      expect(openAi.requests, hasLength(10));

      await tryout.buy(plans, basicMonthly);
      await ask(ai);
      expect(plans.plans.yours!.left, closeTo(14.5, 1e-9));
      tryout.server.use(14.5);
      await expectLater(ask(ai), refuses(AiProblem.usedUp));
      expect(plans.canMake, isFalse);
      tryout.now = tryout.now.add(const Duration(days: 40));
      expect(plans.canMake, isTrue);
      await ask(ai);
      expect(plans.plans.yours!.left, closeTo(14.5, 1e-9));
    });

    test("it says why the free try can't start", () async {
      server.problem = PlanProblem.tooOften;
      await plans.refresh();
      server.problem = null;
      await plans.refresh();
      server.problem = PlanProblem.tooOften;
      await expectLater(ask(ai), refuses(AiProblem.tooManyTrials));
      server.problem = PlanProblem.offline;
      await expectLater(ask(ai), refuses(AiProblem.offline));
      expect(openAi.requests, isEmpty);
    });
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
}
