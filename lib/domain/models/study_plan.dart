import 'outside_values.dart';

/// What people use the study tools with once those aren't free for everyone:
/// the free try, or a plan they pay for. The app's server says who has which
/// and what's left of it (see `server/ai/src/plans.js`).
enum StudyPlan {
  trial('Free try'),
  pro('Pro'),
  max('Max');

  const StudyPlan(this.label);

  final String label;

  static StudyPlan? _named(Object? name) =>
      name is String ? values.asNameMap()[name] : null;
}

/// How often a plan is paid for.
enum PlanPeriod {
  month('a month'),
  year('a year');

  const PlanPeriod(this.label);

  /// To say behind a price.
  final String label;

  static PlanPeriod? _named(Object? name) =>
      name is String ? values.asNameMap()[name] : null;
}

/// A plan as it's sold.
typedef PaidPlan = ({StudyPlan plan, PlanPeriod period});

/// Whether changing [from] one plan [to] another starts at once: getting more
/// does, and so does paying for longer. Everything else starts when what was
/// paid for is over.
bool startsAtOnce({required PaidPlan from, required PaidPlan to}) =>
    to.plan.index > from.plan.index ||
    (to.plan == from.plan && to.period.index > from.period.index);

/// What one of the PDFs plans are counted in costs, in US dollars, as in
/// `server/ai/src/plans.js`.
const dollarsOfPdf = 0.013;

/// The most PDFs the app believes a plan has.
const _mostPdfs = 100000.0;

double _pdfs(Object? value) =>
    value is num && value.isFinite ? value.clamp(0, _mostPdfs).toDouble() : 0;

DateTime? _time(Object? value) {
  final time = value is String ? DateTime.tryParse(value) : null;
  return time == null ? null : safeTime(time.toUtc());
}

PaidPlan? _paidPlan(Object? json) {
  if (json is! Map<String, Object?>) return null;
  final plan = StudyPlan._named(json['plan']);
  final period = PlanPeriod._named(json['every']);
  return plan == null || plan == StudyPlan.trial || period == null
      ? null
      : (plan: plan, period: period);
}

/// The plan the user has, and what's left of it, counted in PDFs of some 50
/// pages with a summary, flashcards and a quiz.
class MyPlan {
  const MyPlan({
    required this.plan,
    this.period,
    required this.pdfs,
    required this.left,
    this.isUsedUp = false,
    this.newOnesAt,
    this.until,
    this.renews = false,
    this.next,
    this.isUnpaid = false,
    this.hasEnded = false,
    this.refillLeft = 0,
    this.refillUntil,
    this.newRefillUntil,
  });

  /// The plan the server tells of in [json]; null if it's none.
  static MyPlan? fromJson(Object? json) {
    if (json is! Map<String, Object?>) return null;
    final plan = StudyPlan._named(json['plan']);
    final period = PlanPeriod._named(json['every']);
    if (plan == null || (period == null) != (plan == StudyPlan.trial)) {
      return null;
    }
    final refill = switch (json['refill']) {
      final Map<String, Object?> refill => refill,
      _ => const <String, Object?>{},
    };
    return MyPlan(
      plan: plan,
      period: period,
      pdfs: _pdfs(json['pdfs']),
      left: _pdfs(json['left']),
      isUsedUp: json['usedUp'] == true,
      newOnesAt: _time(json['again']),
      until: _time(json['until']),
      renews: json['renews'] == true,
      next: _paidPlan(json['next']),
      isUnpaid: json['unpaid'] == true,
      hasEnded: json['ended'] == true,
      refillLeft: _pdfs(refill['left']),
      refillUntil: _time(refill['until']),
      newRefillUntil: _time(json['refillUntil']),
    );
  }

  /// As the server tells it, to keep.
  Map<String, Object?> toJson() => {
    'plan': plan.name,
    'every': period?.name,
    'pdfs': pdfs,
    'left': left,
    'usedUp': isUsedUp,
    'again': newOnesAt?.toIso8601String(),
    'until': until?.toIso8601String(),
    'renews': renews,
    'next': switch (next) {
      (:final plan, :final period) => {'plan': plan.name, 'every': period.name},
      null => null,
    },
    'unpaid': isUnpaid,
    'ended': hasEnded,
    'refill': refillLeft > 0
        ? {'left': refillLeft, 'until': refillUntil?.toIso8601String()}
        : null,
    'refillUntil': newRefillUntil?.toIso8601String(),
  };

  final StudyPlan plan;

  /// Null for the free try, which is had once.
  final PlanPeriod? period;

  /// How many it has each month, or in all for the free try.
  final double pdfs;

  /// How many of [pdfs] are left.
  final double left;

  /// Whether nothing is left, of a refill either.
  final bool isUsedUp;

  /// When it has all its [pdfs] again; null if it won't.
  final DateTime? newOnesAt;

  /// When it ends, or is paid for again if it [renews]. Null for the free
  /// try.
  final DateTime? until;

  final bool renews;

  /// What it becomes then, if that's something else.
  final PaidPlan? next;

  /// Whether the last payment for it failed. It goes on for a few days.
  final bool isUnpaid;

  final bool hasEnded;

  /// How many of a refill's PDFs are left. They're used first.
  final double refillLeft;

  /// When those are gone.
  final DateTime? refillUntil;

  /// When a refill bought now would end; null if it can't have one.
  final DateTime? newRefillUntil;

  bool get isTrial => plan == StudyPlan.trial;

  /// Whether the study tools can make something with it at [now], as far as
  /// the app knows. The server has the last word.
  bool canMakeAt(DateTime now) =>
      !hasEnded &&
      (!isUsedUp || (newOnesAt != null && !now.isBefore(newOnesAt!)));

  /// What was bought; null for the free try.
  PaidPlan? get paid => switch (period) {
    final period? => (plan: plan, period: period),
    null => null,
  };
}

/// Whether plans count at all, what there is, and what the user has.
class PlansOverview {
  const PlansOverview({
    this.isOn = false,
    this.trialPdfs = 0,
    this.pdfs = const {},
    this.refillPdfs = 0,
    this.yours,
  });

  /// As the server answers. Whatever can't be read is left out, and without
  /// any plan there's nothing to need one for.
  factory PlansOverview.fromJson(Object? json) {
    if (json is! Map<String, Object?> || json['on'] != true) {
      return const PlansOverview();
    }
    int pdfsOf(Object? json) =>
        json is Map<String, Object?> ? _pdfs(json['pdfs']).floor() : 0;
    final plans = json['plans'];
    final pdfs = <StudyPlan, int>{
      for (final plan in plans is List<Object?> ? plans : const <Object?>[])
        if (plan is Map<String, Object?>)
          if (StudyPlan._named(plan['plan']) case final named?
              when named != StudyPlan.trial && pdfsOf(plan) > 0)
            named: pdfsOf(plan),
    };
    return PlansOverview(
      isOn: pdfs.isNotEmpty,
      trialPdfs: pdfsOf(json['trial']),
      pdfs: pdfs,
      refillPdfs: pdfsOf(json['refill']),
      yours: MyPlan.fromJson(json['yours']),
    );
  }

  /// As long as they're off, everyone uses the study tools for free.
  final bool isOn;

  /// How many PDFs the study tools can be tried with for free, once; 0 if
  /// they can't.
  final int trialPdfs;

  /// How many PDFs each plan has in a month.
  final Map<StudyPlan, int> pdfs;

  /// How many more a refill has.
  final int refillPdfs;

  /// Null if the user has no plan, and hasn't started the free try.
  final MyPlan? yours;

  /// As the server tells it, to keep.
  Map<String, Object?> toJson() => {
    'on': isOn,
    'trial': {'pdfs': trialPdfs},
    'plans': [
      for (final MapEntry(key: plan, value: pdfs) in pdfs.entries)
        {'plan': plan.name, 'pdfs': pdfs},
    ],
    'refill': {'pdfs': refillPdfs},
    'yours': yours?.toJson(),
  };

  PlansOverview withYours(MyPlan? yours) => PlansOverview(
    isOn: isOn,
    trialPdfs: trialPdfs,
    pdfs: pdfs,
    refillPdfs: refillPdfs,
    yours: yours,
  );
}
