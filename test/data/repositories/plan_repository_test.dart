import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/plan_repository.dart';
import 'package:lockin_z/data/repositories/settings_repository.dart';
import 'package:lockin_z/data/services/plan_server.dart';
import 'package:lockin_z/data/services/shop.dart';
import 'package:lockin_z/domain/models/study_plan.dart';

import '../../helpers/plans.dart';

void main() {
  late AppDatabase db;
  late SettingsRepository settings;
  late TryPlans tryout;
  late TroubledPlanServer server;
  late PlanRepository plans;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    settings = SettingsRepository(db);
    tryout = TryPlans(settings);
    server = TroubledPlanServer(tryout.server);
    plans = tryout.open(server: server);
  });
  tearDown(() async {
    plans.dispose();
    await db.close();
  });

  /// Closes the app and opens it again.
  Future<void> reopen() async {
    plans.dispose();
    plans = tryout.open(server: server);
    await plans.start();
    await TryPlans.settled();
  }

  Future<void> buy(
    PaidPlan? plan, {
    PurchaseState becomes = PurchaseState.paid,
  }) => tryout.buy(plans, plan, becomes: becomes);

  group('while plans are off', () {
    setUp(() {
      plans.dispose();
      server = TroubledPlanServer(_NoPlans());
      plans = tryout.open(server: server);
    });

    test('everyone can make things, and nothing is kept', () async {
      expect(plans.canMake, isTrue);
      await plans.start();
      await plans.refresh();
      expect(plans.plans.isOn, isFalse);
      expect(plans.canMake, isTrue);
      expect(await plans.pass(), isNull);
      expect(await settings.studyPlan(), isNull);
    });

    test("the server isn't asked again for a while", () async {
      await plans.refresh();
      await plans.refresh();
      expect(server.asked, ['overview']);
      tryout.now = tryout.now.add(PlanRepository.offFor);
      await plans.refresh();
      expect(server.asked, ['overview', 'overview']);
    });

    test('nobody starts a free try', () async {
      expect(await plans.getStarted(), isFalse);
      expect(server.asked, ['overview']);
    });
  });

  group('the free try', () {
    test('starts by itself, and what is left counts down', () async {
      await plans.refresh();
      expect(plans.plans.isOn, isTrue);
      expect(plans.plans.yours, isNull);
      expect(plans.canMake, isTrue);

      expect(await plans.getStarted(), isTrue);
      expect(plans.plans.yours!.left, 5);
      expect(await plans.pass(), isNotNull);

      tryout.server.use(5);
      await plans.told(tryout.server.yours);
      expect(plans.plans.yours!.isUsedUp, isTrue);
      expect(plans.canMake, isFalse);
    });

    test('is one for each phone, by a word that stands for it', () async {
      tryout.phone.stands = 'ab' * 32;
      await plans.getStarted();
      expect(server.asked, contains('trial ${'ab' * 32}'));
    });

    test('has a made-up word where the phone has none, always the '
        'same', () async {
      for (final word in [null, 'odd']) {
        tryout.phone.stands = word;
        await plans.getStarted();
        await reopen();
      }
      final words = {
        for (final what in server.asked)
          if (what.startsWith('trial ')) what,
      };
      expect(words.single, matches(RegExp(r'^trial [0-9a-f]{64}$')));
    });

    test("doesn't start when there is none", () async {
      plans.dispose();
      server = TroubledPlanServer(_NoTrial());
      plans = tryout.open(server: server);
      await plans.refresh();
      expect(plans.canMake, isFalse);
      expect(await plans.getStarted(), isFalse);
    });

    test('says so when it has to wait', () async {
      await plans.refresh();
      server.problem = PlanProblem.tooOften;
      await expectLater(plans.getStarted(), throwsA(isA<PlanException>()));
    });
  });

  group('a plan', () {
    test('is there as soon as it is paid', () async {
      await plans.refresh();
      final seen = <Buying>[];
      plans.addListener(() => seen.add(plans.buying));
      await buy(basicMonthly);
      expect(plans.plans.yours!.paid, basicMonthly);
      expect(plans.plans.yours!.left, 15);
      expect(seen, containsAllInOrder([Buying.settingUp, Buying.done]));
      expect(plans.buying, Buying.done);
      plans.seen();
      expect(plans.buying, Buying.nothing);
    });

    test('stays when the app is opened again, also without '
        'internet', () async {
      await plans.refresh();
      await buy(plusYearly);
      final pass = await plans.pass();
      server.problem = PlanProblem.offline;
      await reopen();
      await plans.refresh();
      expect(plans.plans.yours!.paid, plusYearly);
      expect(await plans.pass(), pass);
      expect(plans.canMake, isTrue);
    });

    test('comes instead of the free try, with all its PDFs', () async {
      await plans.getStarted();
      tryout.server.use(3);
      await buy(basicMonthly);
      expect(plans.plans.yours!.paid, basicMonthly);
      expect(plans.plans.yours!.left, 15);
    });

    test('starts late if it is paid late', () async {
      await plans.refresh();
      await buy(basicMonthly, becomes: PurchaseState.waiting);
      expect(plans.buying, Buying.waiting);
      expect(plans.plans.yours, isNull);
    });

    test('says when it could not be paid, and nothing when the user '
        'changed their mind', () async {
      await plans.refresh();
      await buy(basicMonthly, becomes: PurchaseState.failed);
      expect(plans.buying, Buying.failed);
      await buy(basicMonthly, becomes: PurchaseState.cancelled);
      expect(plans.buying, Buying.nothing);
      expect(server.asked, isNot(contains('claim')));
    });
  });

  group('what was paid for is never lost', () {
    test('when the server is away just then', () async {
      await plans.refresh();
      server.problem = PlanProblem.offline;
      await buy(basicMonthly);
      expect(plans.buying, Buying.late);
      expect(plans.plans.yours, isNull);
      // What it says stays until it's done.
      plans.seen();
      expect(plans.buying, Buying.late);

      server.problem = null;
      await plans.tryAgain();
      expect(plans.plans.yours!.paid, basicMonthly);
      expect(plans.buying, Buying.done);
    });

    test('when the shop is slow to tell the server', () async {
      await plans.refresh();
      server.problem = PlanProblem.shopSilent;
      await buy(basicMonthly);
      expect(plans.buying, Buying.late);
      server.problem = null;
      await plans.refresh();
      expect(plans.plans.yours!.paid, basicMonthly);
    });

    test('when the app is closed before the server knows', () async {
      await plans.refresh();
      server.problem = PlanProblem.offline;
      await buy(plusMonthly);
      server.problem = null;
      await reopen();
      expect(plans.plans.yours!.paid, plusMonthly);
      expect((await settings.studyPlan())!['unsent'], isEmpty);
    });

    test('on another phone, where it comes back by itself', () async {
      await plans.refresh();
      await buy(plusMonthly);
      tryout.server.use(10);
      final other = PlanRepository(
        SettingsRepository(db),
        server: server,
        shop: tryout.shop,
        device: tryout.phone,
        clock: () => tryout.now,
      );
      await settings.setStudyPlan(const {});
      await other.refresh();
      expect(other.plans.yours!.paid, plusMonthly);
      expect(other.plans.yours!.left, 40);
      expect(other.buying, Buying.nothing);
      other.dispose();
    });

    test('and comes back when the user asks for it', () async {
      await plans.refresh();
      expect(await plans.bringBack(), isFalse);
      await buy(plusMonthly);
      await settings.setStudyPlan(const {});
      tryout.shop.isSilent = true;
      await reopen();
      await plans.refresh();
      expect(plans.plans.yours, isNull);
      await expectLater(plans.bringBack(), throwsStateError);

      tryout.shop.isSilent = false;
      server.problem = PlanProblem.offline;
      await expectLater(plans.bringBack(), throwsA(isA<PlanException>()));
      server.problem = null;
      expect(await plans.bringBack(), isTrue);
      expect(plans.plans.yours!.paid, plusMonthly);
    });

    test('before a free try is started', () async {
      await plans.refresh();
      await buy(basicMonthly);
      // As when ten other phones use the same plan since.
      tryout.server.restore({
        ...tryout.server.toJson()! as Map<String, Object?>,
        'pass': 'ef' * 32,
      });
      expect(await plans.getStarted(), isTrue);
      expect(plans.plans.yours!.paid, basicMonthly);
      expect(server.asked.where((what) => what.startsWith('trial')), isEmpty);
    });
  });

  test('a purchase nobody made gives nothing', () async {
    await plans.refresh();
    server.problem = PlanProblem.notBought;
    await buy(basicMonthly);
    expect(plans.buying, Buying.refused);
    expect(plans.plans.yours, isNull);
    // It isn't shown again and again.
    server.asked.clear();
    await plans.tryAgain();
    expect(server.asked, isEmpty);
  });

  group('a refill', () {
    test('adds to a plan that is used up', () async {
      await plans.refresh();
      await buy(basicMonthly);
      tryout.server.use(15);
      await plans.refresh();
      expect(plans.canMake, isFalse);
      await buy(null);
      final yours = plans.plans.yours!;
      expect((yours.left, yours.refillLeft), (0, 35));
      expect(yours.refillUntil, yours.newOnesAt);
      expect(plans.canMake, isTrue);
      // The shop knows it's counted, so it can be bought once more.
      expect((await tryout.shop.past()).where((it) => it.isRefill), isEmpty);
    });

    test('says so when the plan was over by then', () async {
      await plans.refresh();
      await buy(null);
      expect(plans.buying, Buying.refillLost);
    });

    test('comes after the plan it is for', () async {
      await plans.refresh();
      server.problem = PlanProblem.offline;
      await buy(null);
      await buy(basicMonthly);
      server.problem = null;
      await plans.tryAgain();
      final yours = plans.plans.yours!;
      expect((yours.paid, yours.refillLeft), (basicMonthly, 35));
    });
  });

  test('an answer made while the server is asked has the last word', () async {
    await plans.getStarted();
    final asking = plans.refresh();
    tryout.server.use(2);
    await plans.told(tryout.server.yours);
    await asking;
    expect(plans.plans.yours!.left, 3);
  });

  test('odd things in the settings are left alone', () async {
    for (final odd in <Map<String, Object?>>[
      {'pass': 7, 'device': 'x', 'plans': 'no', 'unsent': 3},
      {
        'pass': '../..',
        'plans': {'on': true},
        'unsent': [
          7,
          {'proof': 7},
        ],
      },
    ]) {
      await settings.setStudyPlan(odd);
      await reopen();
      expect(await plans.pass(), isNull);
      expect(plans.plans.isOn, isFalse);
    }
  });

  test('it is tried again by itself, less and less often', () async {
    plans.dispose();
    const wait = Duration(milliseconds: 20);
    plans = tryout.open(server: server, firstRetry: wait);
    await plans.refresh();
    server.problem = PlanProblem.offline;
    await buy(basicMonthly);
    server.asked.clear();
    await Future<void>.delayed(wait * 3);
    expect(server.asked, ['claim']);
    server.problem = null;
    await Future<void>.delayed(wait * 6);
    expect(server.asked, ['claim', 'claim']);
    expect(plans.plans.yours!.paid, basicMonthly);
  });
}

/// A server from before there were plans.
class _NoPlans extends _NoTrial {
  @override
  Future<PlansOverview> overview({String? pass}) async => const PlansOverview();
}

/// A server where plans count, and nothing is free.
class _NoTrial implements PlanServer {
  @override
  bool get isSetUp => true;

  @override
  Future<PlansOverview> overview({String? pass}) async =>
      const PlansOverview(isOn: true, pdfs: {StudyPlan.basic: 15});

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
