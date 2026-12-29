import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/domain/models/study_plan.dart';
import 'package:lockin_z/ui/core/plan_text.dart';

void main() {
  MyPlan plan(
    double left, {
    double refill = 0,
    bool trial = false,
    int? resetsIn,
  }) => MyPlan(
    plan: trial ? StudyPlan.trial : StudyPlan.pro,
    period: trial ? null : PlanPeriod.month,
    pdfs: trial ? 5 : 20,
    left: left,
    refillLeft: refill,
    newOnesAt: resetsIn == null ? null : DateTime.utc(2027, resetsIn, 27),
  );

  PlansOverview overview(MyPlan yours) => PlansOverview(
    isOn: true,
    pdfs: const {StudyPlan.pro: 20, StudyPlan.max: 45},
    refillPdfs: 15,
    yours: yours,
  );

  group('percent', () {
    String used(double left, double all) =>
        usedPercentText(left: left, all: all);

    test('are whole ones', () {
      expect(used(20, 20), '0%');
      expect(used(18.7, 20), '6%');
      expect(used(10, 20), '50%');
      expect(used(0, 20), '100%');
    });

    test('of a little are less than one', () {
      expect(used(19.99, 20), 'less than 1%');
    });

    test('only say 100 once nothing is left', () {
      expect(used(0.01, 20), '99%');
      expect(used(0.0000000001, 20), '99%');
    });

    test("are right where a double isn't quite", () {
      for (var percent = 1; percent < 100; percent++) {
        expect(used(100 - percent.toDouble(), 100), '$percent%');
        expect(used((100 - percent) / 100, 1), '$percent%');
        expect(used((100 - percent) * 0.45, 45), '$percent%');
      }
    });

    test('hold for numbers that make no sense', () {
      expect(used(20, 15), '0%');
      expect(used(-1, 20), '100%');
      expect(used(0, 0), '100%');
      expect(aboutPercentText(1, 0), '100%');
    });

    test('of an example are the nearest', () {
      expect(aboutPercentText(0.55, 20), '3%');
      expect(aboutPercentText(1, 45), '2%');
      expect(aboutPercentText(0.1, 45), 'less than 1%');
    });
  });

  test('what a plan is enough for is told in handouts', () {
    String many(int handouts) =>
        'Such as $handouts handouts of 20 pages, each with a summary, 50 '
        'flashcards and a quiz.';
    // Many are about as many, and never more than there are.
    expect(handoutsText(20), many(35));
    expect(handoutsText(45), many(80));
    expect(handoutsText(11), many(20));
    expect(handoutsText(5), many(9));
  });

  group("how much of a plan is used", () {
    String used(double left, {double refill = 0, bool trial = false}) =>
        planUsedText(overview(plan(left, refill: refill, trial: trial)));

    test('is said for the month', () {
      expect(used(20), '0% used this month');
      expect(used(19.99), 'Less than 1% used this month');
      expect(used(12.3), '38% used this month');
      expect(used(0.01), '99% used this month');
      expect(used(0), '100% used this month');
    });

    test('is said for the free try, which has no month', () {
      expect(used(5, trial: true), '0% of your free try used');
      expect(used(3.4, trial: true), '32% of your free try used');
    });

    test('is said for a refill first', () {
      expect(used(0, refill: 15), '0% of your refill used');
      expect(used(0, refill: 14.9), 'Less than 1% of your refill used');
      expect(
        used(16, refill: 3),
        '80% of your refill used, and 20% of this month',
      );
    });
  });

  group('what something just used', () {
    String? just(MyPlan? before, MyPlan after) =>
        justUsedText(before, overview(after));

    test('is told of the month', () {
      expect(just(plan(12.3), plan(11.5)), 'That used 4%.');
      expect(just(plan(12.3), plan(12.29)), 'That used less than 1%.');
      expect(just(plan(1), plan(0)), 'That used 5%.');
    });

    test('adds up with what is shown before and after', () {
      int shown(double left) => int.parse(
        RegExp(r'\d+').stringMatch(planUsedText(overview(plan(left))))!,
      );
      for (var left = 19.0; left > 1; left -= 0.37) {
        expect(
          just(plan(left), plan(left - 0.97)),
          'That used ${shown(left - 0.97) - shown(left)}%.',
          reason: '$left',
        );
      }
    });

    test('is something also when it is too little to count', () {
      expect(just(plan(12.3), plan(12.3)), 'That used less than 1%.');
    });

    test('is told of a refill', () {
      expect(just(plan(0, refill: 15), plan(0, refill: 12)), 'That used 20%.');
    });

    test("isn't told where it can't be known", () {
      // The free try started with it.
      expect(just(null, plan(4, trial: true)), isNull);
      // A new month came, also when less was used of the last one.
      expect(just(plan(1), plan(19.5)), isNull);
      expect(just(plan(19.9, resetsIn: 1), plan(18.7, resetsIn: 2)), isNull);
      expect(
        just(plan(19.9, resetsIn: 1), plan(18.7, resetsIn: 1)),
        'That used 6%.',
      );
      // The refill ran out in the middle of it, or came just then.
      expect(just(plan(3, refill: 0.2), plan(2.6)), isNull);
      expect(just(plan(0.1), plan(0, refill: 14)), isNull);
      // Another plan took its place.
      expect(just(plan(4, trial: true), plan(19)), isNull);
      expect(justUsedText(plan(3), const PlansOverview(isOn: true)), isNull);
    });
  });

  group('about how much something will use', () {
    test('is told of the month', () {
      String about(double part) => aboutUseText(overview(plan(12)), part);
      expect(about(0.4), 'Making this uses about 2% of this month.');
      expect(about(0.01), 'Making this uses less than 1% of this month.');
    });

    test('is told of a refill, which is used first', () {
      expect(
        aboutUseText(overview(plan(12, refill: 9)), 0.4),
        'Making this uses about 3% of your refill.',
      );
    });

    test('is told of the free try, also before it started', () {
      const about = 'Making this uses about 8% of your free try.';
      expect(aboutUseText(overview(plan(4, trial: true)), 0.4), about);
      expect(
        aboutUseText(const PlansOverview(isOn: true, trialPdfs: 5), 0.4),
        about,
      );
    });
  });
}
