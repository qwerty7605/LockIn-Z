import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/domain/models/study_plan.dart';
import 'package:lockin_z/ui/core/plan_text.dart';

void main() {
  String left(double left, {double refill = 0, bool trial = false}) =>
      pdfsLeftText(
        MyPlan(
          plan: trial ? StudyPlan.trial : StudyPlan.basic,
          period: trial ? null : PlanPeriod.month,
          pdfs: trial ? 5 : 15,
          left: left,
          refillLeft: refill,
        ),
      );

  test("what's left is said in whole PDFs", () {
    expect(left(15), 'All 15 PDFs left this month');
    expect(left(12.37), 'About 12 of 15 PDFs left this month');
    expect(left(1.2), 'About 1 of 15 PDFs left this month');
    expect(left(0.8), 'Less than 1 of 15 PDFs left this month');
  });

  test('free ones have no month', () {
    expect(left(5, trial: true), 'All 5 free PDFs left');
    expect(left(3.4, trial: true), 'About 3 of 5 free PDFs left');
  });

  test('a refill counts along', () {
    expect(left(0, refill: 34.6), 'About 35 PDFs left');
    expect(left(2, refill: 35), 'About 37 PDFs left');
    expect(left(0, refill: 1.3), 'About 1 PDF left');
    expect(left(0, refill: 0.4), 'Less than 1 PDF left');
  });
}
