import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/domain/models/study_plan.dart';

import '../../helpers/plans.dart';

void main() {
  const basic = {
    'plan': 'basic',
    'every': 'month',
    'pdfs': 15,
    'left': 12.37,
    'usedUp': false,
    'again': '2027-01-27T09:00:00.000Z',
    'until': '2027-01-27T09:00:00.000Z',
    'renews': true,
    'next': null,
    'unpaid': false,
    'ended': false,
    'refill': null,
    'refillUntil': '2027-01-27T09:00:00.000Z',
  };
  final then = DateTime.utc(2027, 1, 27, 9);

  test('a plan is read as the server tells it', () {
    final plan = MyPlan.fromJson(basic)!;
    expect(plan.paid, basicMonthly);
    expect((plan.pdfs, plan.left), (15, 12.37));
    expect((plan.newOnesAt, plan.until), (then, then));
    expect(plan.newRefillUntil, then);
    expect((plan.renews, plan.isUnpaid, plan.hasEnded), (true, false, false));
    expect(plan.canMakeAt(then), isTrue);
    expect(plan.isTrial, isFalse);
  });

  test('a free try has no months and no end', () {
    final plan = MyPlan.fromJson(const {
      'plan': 'trial',
      'every': null,
      'pdfs': 5,
      'left': 5,
      'usedUp': false,
      'again': null,
      'until': null,
    })!;
    expect((plan.isTrial, plan.paid, plan.until), (true, null, null));
    expect(plan.canMakeAt(then), isTrue);
  });

  test('a refill and a change to come are read too', () {
    final plan = MyPlan.fromJson({
      ...basic,
      'plan': 'plus',
      'refill': {'left': 34.5, 'until': '2027-01-27T09:00:00.000Z'},
      'next': {'plan': 'basic', 'every': 'year'},
    })!;
    expect((plan.refillLeft, plan.refillUntil), (34.5, then));
    expect(plan.next, basicYearly);
  });

  test("what's kept is read as it was", () {
    for (final json in <Map<String, Object?>>[
      basic,
      const {'plan': 'trial', 'pdfs': 5, 'left': 0, 'usedUp': true},
      {
        ...basic,
        'plan': 'plus',
        'every': 'year',
        'unpaid': true,
        'ended': true,
        'refill': {'left': 1, 'until': '2027-01-27T09:00:00.000Z'},
        'next': {'plan': 'basic', 'every': 'month'},
      },
    ]) {
      final plan = MyPlan.fromJson(json)!;
      expect(MyPlan.fromJson(plan.toJson())!.toJson(), plan.toJson());
    }
    final overview = PlansOverview.fromJson(const {
      'on': true,
      'trial': {'pdfs': 5},
      'plans': [
        {'plan': 'basic', 'pdfs': 15},
        {'plan': 'plus', 'pdfs': 50},
      ],
      'refill': {'pdfs': 35},
      'yours': basic,
    });
    expect(overview.isOn, isTrue);
    expect(overview.trialPdfs, 5);
    expect(overview.pdfs, {StudyPlan.basic: 15, StudyPlan.plus: 50});
    expect(overview.refillPdfs, 35);
    expect(overview.yours!.plan, StudyPlan.basic);
    expect(
      PlansOverview.fromJson(overview.toJson()).toJson(),
      overview.toJson(),
    );
  });

  test('nothing the server says can break the app', () {
    for (final json in <Object?>[
      null,
      7,
      'basic',
      const <Object?>[],
      const <String, Object?>{},
      // Neither a plan with no period nor a free try with one makes sense.
      {...basic, 'every': null},
      {...basic, 'plan': 'trial'},
      {...basic, 'plan': 'gold'},
      {...basic, 'plan': 7},
      {...basic, 'every': 'week'},
    ]) {
      expect(MyPlan.fromJson(json), isNull, reason: '$json');
      expect(PlansOverview.fromJson(json).isOn, isFalse, reason: '$json');
    }
    final odd = MyPlan.fromJson({
      ...basic,
      'pdfs': double.infinity,
      'left': -3,
      'usedUp': 'yes',
      'again': 'soon',
      'until': '+275760-09-13T00:00:00.000Z',
      'renews': 1,
      'next': {'plan': 'trial', 'every': 'month'},
      'refill': [1, 2],
      'refillUntil': 12,
    })!;
    expect((odd.pdfs, odd.left, odd.refillLeft), (0, 0, 0));
    expect((odd.isUsedUp, odd.renews, odd.next), (false, false, null));
    expect((odd.newOnesAt, odd.newRefillUntil), (null, null));
    // Within what the phone can count with.
    expect(odd.until!.year, 2200);
    expect(
      PlansOverview.fromJson(const {
        'on': true,
        'trial': 5,
        'plans': [
          {'plan': 'basic', 'pdfs': 'many'},
          {'plan': 'trial', 'pdfs': 5},
          7,
        ],
        'refill': null,
      }).isOn,
      isFalse,
    );
  });

  test('a used up plan can make something once it has new PDFs', () {
    final used = MyPlan.fromJson({...basic, 'left': 0, 'usedUp': true})!;
    expect(used.canMakeAt(then.subtract(const Duration(hours: 1))), isFalse);
    expect(used.canMakeAt(then), isTrue);
    final ended = MyPlan.fromJson({...basic, 'ended': true})!;
    expect(ended.canMakeAt(then), isFalse);
  });

  test('more starts at once, less when what was paid for is over', () {
    bool atOnce(PaidPlan from, PaidPlan to) => startsAtOnce(from: from, to: to);
    expect(atOnce(basicMonthly, plusMonthly), isTrue);
    expect(atOnce(basicMonthly, basicYearly), isTrue);
    expect(atOnce(basicMonthly, plusYearly), isTrue);
    expect(atOnce(basicYearly, plusMonthly), isTrue);
    expect(atOnce(plusMonthly, basicMonthly), isFalse);
    expect(atOnce(plusMonthly, basicYearly), isFalse);
    expect(atOnce(plusYearly, plusMonthly), isFalse);
    expect(atOnce(basicYearly, basicMonthly), isFalse);
    expect(atOnce(basicMonthly, basicMonthly), isFalse);
  });
}
