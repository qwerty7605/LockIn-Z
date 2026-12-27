import 'package:material_ui/material_ui.dart';

import '../../domain/models/study_plan.dart';

/// "1 PDF", or "35 PDFs".
String pdfsText(int pdfs) => '$pdfs ${pdfs == 1 ? 'PDF' : 'PDFs'}';

/// What's left of [plan], such as "About 12 of 15 PDFs left this month". It's
/// counted in more detail than anyone needs, so this rounds it.
String pdfsLeftText(MyPlan plan) {
  final all = plan.pdfs.round();
  final when = plan.isTrial ? '' : ' this month';
  final free = plan.isTrial ? 'free ' : '';
  final left = plan.left + plan.refillLeft;
  if (plan.refillLeft == 0 && left >= plan.pdfs) {
    return 'All $all ${free}PDFs left$when';
  }
  final number = left < 1 ? 'Less than 1' : 'About ${left.round()}';
  return plan.refillLeft > 0
      ? '$number ${left.round() <= 1 ? 'PDF' : 'PDFs'} left'
      : '$number of $all ${free}PDFs left$when';
}

/// Why nothing can be made with [plan] [now].
String planOverText(
  BuildContext context,
  MyPlan plan, {
  required DateTime now,
}) {
  final all = plan.pdfs.round();
  if (plan.isTrial) return "You've used your $all free PDFs.";
  if (plan.hasEnded) {
    final until = plan.until;
    final when = until == null
        ? ''
        : ' on ${planDay(context, until, now: now)}';
    return 'Your ${plan.plan.label} plan ended$when.';
  }
  final again = plan.newOnesAt;
  return "You've used this month's $all PDFs."
      '${again == null ? '' : ' You get $all new ones on '
                '${planDay(context, again, now: now)}.'}';
}

/// [time] as a day, such as "Jan 27". With its year if that's far from [now].
String planDay(BuildContext context, DateTime time, {required DateTime now}) {
  final day = time.toLocal();
  final localizations = MaterialLocalizations.of(context);
  return time.difference(now).inDays.abs() > 300
      ? localizations.formatShortDate(day)
      : localizations.formatShortMonthDay(day);
}

/// [plan] as it's called, such as "Basic, monthly".
String paidPlanText(PaidPlan plan) =>
    '${plan.plan.label}, ${periodText(plan.period)}';

/// How often a plan is paid: "monthly" or "yearly".
String periodText(PlanPeriod period) => switch (period) {
  PlanPeriod.month => 'monthly',
  PlanPeriod.year => 'yearly',
};
