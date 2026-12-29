import 'package:material_ui/material_ui.dart';

import '../../domain/models/study_plan.dart';

// The server counts in PDFs (see `server/ai/src/plans.js`). People are told
// pages and percent instead: nobody can tell how long "a PDF" is, or that a
// summary, flashcards and a quiz are all in it.

/// How many pages a PDF stands for, about.
const _pagesOfPdf = 50;

/// How much of a PDF a handout of 20 pages counts as, with a summary, 50
/// flashcards and a quiz of 50 questions.
const pdfsOfHandout = 0.55;

/// How much [pdfs] is, such as "1,000 pages".
String pagesText(BuildContext context, int pdfs, {bool more = false}) =>
    '${MaterialLocalizations.of(context).formatDecimal(pdfs * _pagesOfPdf)} '
    '${more ? 'more ' : ''}pages';

/// What [pdfs] are enough for, in handouts, with all that's made of each.
String handoutsText(int pdfs) {
  final count = (pdfs / pdfsOfHandout + 1e-6).floor();
  return 'Such as ${count < 30 ? count : count - count % 5} handouts of 20 '
      'pages, each with a summary, 50 flashcards and a quiz.';
}

/// How much of [all] is used when [left] is left, in whole percent, rounded
/// down: it's only 100 once nothing is left.
int _usedPercent(double left, double all) {
  if (left <= 0 || all <= 0) return 100;
  // Hundredths don't always fit in a double.
  return (100 - left / all * 100 + 1e-6).floor().clamp(0, 99);
}

/// How much of [all] is used when [left] is left, such as "38%".
String usedPercentText({required double left, required double all}) {
  final percent = _usedPercent(left, all);
  return percent == 0 && left < all ? 'less than 1%' : '$percent%';
}

/// About how much of [all] something takes that counts as [part].
String aboutPercentText(double part, num all) {
  final percent = all <= 0 ? 100 : (part / all * 100).round();
  return percent == 0 ? 'less than 1%' : '$percent%';
}

/// How much of the user's plan is used, such as "38% used this month". A
/// refill is used first.
String planUsedText(PlansOverview plans) {
  final yours = plans.yours!;
  final month = usedPercentText(
    left: yours.isUsedUp ? 0 : yours.left,
    all: yours.pdfs,
  );
  final refill = usedPercentText(
    left: yours.refillLeft,
    all: plans.refillPdfs.toDouble(),
  );
  return capital(
    yours.isTrial
        ? '$month of your free try used'
        : yours.refillLeft <= 0
        ? '$month used this month'
        : yours.left <= 0
        ? '$refill of your refill used'
        : '$refill of your refill used, and $month of this month',
  );
}

/// About how much of the user's plan making something takes that counts as
/// [part], such as "Making this uses about 2% of this month."
String aboutUseText(PlansOverview plans, double part) {
  final yours = plans.yours;
  final (all, what) = yours == null
      ? (plans.trialPdfs, 'your free try')
      : yours.refillLeft > 0
      ? (plans.refillPdfs, 'your refill')
      : (yours.pdfs, yours.isTrial ? 'your free try' : 'this month');
  final percent = aboutPercentText(part, all);
  final about = percent.startsWith('less') ? percent : 'about $percent';
  return 'Making this uses $about of $what.';
}

/// What making something used, such as "That used 4%.", from the user's plan
/// [before] it and [after]: as much as what's shown of the plan went up. Null
/// if that can't be told: the plan started with it, or a new month or the end
/// of a refill came in between.
String? justUsedText(MyPlan? before, PlansOverview after) {
  final now = after.yours;
  if (before == null || now == null) return null;
  if (before.pdfs != now.pdfs || before.newOnesAt != now.newOnesAt) return null;
  final hasRefill = now.refillLeft > 0;
  if (before.refillLeft > 0 != hasRefill) return null;
  int percent(MyPlan plan) => hasRefill
      ? _usedPercent(plan.refillLeft, after.refillPdfs.toDouble())
      : _usedPercent(plan.left, plan.pdfs);
  final used = percent(now) - percent(before);
  if (used < 0) return null;
  return 'That used ${used == 0 ? 'less than 1%' : '$used%'}.';
}

/// Why nothing can be made with [plan] [now].
String planOverText(
  BuildContext context,
  MyPlan plan, {
  required DateTime now,
}) {
  if (plan.isTrial) return "You've used 100% of your free try.";
  if (plan.hasEnded) {
    final until = plan.until;
    final when = until == null
        ? ''
        : ' on ${planDay(context, until, now: now)}';
    return 'Your ${plan.plan.label} plan ended$when.';
  }
  final again = plan.newOnesAt;
  return "You've used 100% of this month's plan."
      '${again == null ? '' : ' It resets on '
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

/// [plan] as it's called, such as "Pro, monthly".
String paidPlanText(PaidPlan plan) =>
    '${plan.plan.label}, ${periodText(plan.period)}';

/// How often a plan is paid: "monthly" or "yearly".
String periodText(PlanPeriod period) => switch (period) {
  PlanPeriod.month => 'monthly',
  PlanPeriod.year => 'yearly',
};

/// [text] with a capital letter in front.
String capital(String text) =>
    '${text.substring(0, 1).toUpperCase()}${text.substring(1)}';
