import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/plan_repository.dart';
import 'package:lockin_z/data/repositories/settings_repository.dart';
import 'package:lockin_z/data/services/shop.dart';
import 'package:lockin_z/domain/models/study_plan.dart';
import 'package:lockin_z/ui/plans/view_models/plans_view_model.dart';

import '../../helpers/plans.dart';

void main() {
  late AppDatabase db;
  late TryPlans tryout;
  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    tryout = TryPlans(SettingsRepository(db));
  });
  tearDown(() => db.close());

  /// The screen's model, with what [shop] sells.
  Future<PlansViewModel> open({Shop? shop, PlanRepository? plans}) async {
    final repository = plans ?? tryout.open(shop: shop);
    final viewModel = PlansViewModel(planRepository: repository);
    addTearDown(() {
      viewModel.dispose();
      repository.dispose();
    });
    await viewModel.load();
    return viewModel;
  }

  test(
    "says how many months a year is cheaper by, in anyone's money",
    () async {
      for (final (basic, plus, free) in const [
        ((50.0, 500.0), (99.0, 990.0), 2),
        // Rounded the way shops do.
        ((0.99, 9.99), (1.99, 19.99), 1),
        ((49.0, 490.0), (99.0, 880.0), 2),
        ((50.0, 600.0), (99.0, 990.0), 0),
        ((50.0, 700.0), (99.0, 990.0), 0),
        ((0.0, 500.0), (99.0, 990.0), 0),
        ((50.0, null), (99.0, 990.0), 0),
      ]) {
        final viewModel = await open(shop: _PricedShop(basic, plus));
        expect(viewModel.monthsFree, free, reason: '$basic $plus');
      }
    },
  );

  test('says when each plan would start', () async {
    final plans = tryout.open();
    final viewModel = await open(plans: plans);
    for (final plan in [basicMonthly, basicYearly, plusMonthly, plusYearly]) {
      expect(viewModel.startOf(plan), isNull);
    }

    await tryout.buy(plans, basicYearly);
    final ends = DateTime.utc(2027, 12, 27, 9);
    expect(viewModel.startOf(basicMonthly), ends);
    expect(viewModel.startOf(plusMonthly), isNull);
    expect(viewModel.startOf(plusYearly), isNull);

    await tryout.buy(plans, plusYearly);
    expect(viewModel.startOf(basicMonthly), ends);
    expect(viewModel.startOf(basicYearly), ends);
    expect(viewModel.startOf(plusMonthly), ends);

    // Over, so anything starts at once.
    tryout.shop.setGoesOn(false);
    await TryPlans.settled();
    tryout.now = DateTime.utc(2028);
    await viewModel.load();
    expect(viewModel.yours!.hasEnded, isTrue);
    expect(viewModel.startOf(basicMonthly), isNull);
  });

  test(
    'shows prices for as long as the user pays now, until they pick',
    () async {
      final plans = tryout.open();
      final viewModel = await open(plans: plans);
      expect(viewModel.period, PlanPeriod.month);
      await tryout.buy(plans, basicYearly);
      expect(viewModel.period, PlanPeriod.year);
      viewModel.period = PlanPeriod.month;
      expect(viewModel.period, PlanPeriod.month);
    },
  );

  test('buys one thing at a time', () async {
    final shop = _SlowShop();
    final viewModel = await open(shop: shop);
    final offer = viewModel.offerOf(basicMonthly)!;
    final first = viewModel.buy(offer);
    expect(viewModel.isBusy, isTrue);
    await viewModel.buy(offer);
    await first;
    expect(shop.bought, 1);
    expect(viewModel.isBusy, isFalse);
  });
}

/// Sells both plans, for what they cost by the month and by the year.
class _PricedShop extends NoShop {
  const _PricedShop(this.basic, this.plus);

  final (double, double?) basic;
  final (double, double?) plus;

  @override
  Future<List<ShopOffer>> offers() async => [
    for (final (plan, (month, year)) in [
      (StudyPlan.basic, basic),
      (StudyPlan.plus, plus),
    ])
      for (final (period, amount) in [
        (PlanPeriod.month, month),
        (PlanPeriod.year, year),
      ])
        if (amount != null)
          ShopOffer(
            id: '$plan $period',
            plan: (plan: plan, period: period),
            price: '$amount',
            amount: amount,
          ),
  ];
}

/// Takes a while to open its page.
class _SlowShop extends _PricedShop {
  _SlowShop() : super((50, 500), (99, 990));

  int bought = 0;

  @override
  Future<void> buy(ShopOffer offer, {PaidPlan? from}) async {
    bought++;
    await Future<void>.delayed(const Duration(milliseconds: 1));
  }
}
