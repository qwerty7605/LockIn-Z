import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../../domain/models/study_plan.dart';
import 'open_ai.dart';
import 'plan_server.dart';
import 'shop.dart';

// Plans to try before there's a shop: nothing is paid, and nothing leaves the
// app. The app people get has none of this in it, only builds made with
// `--dart-define=PLANS_PREVIEW=true`, and tests.

/// Whether this build shows how plans will be.
const isPlansPreview = bool.fromEnvironment('PLANS_PREVIEW');

/// A shop where everything is free. What it would show as its own pages is
/// what it [asks], which the app shows instead.
class PretendShop extends ChangeNotifier implements Shop {
  PretendShop({DateTime Function()? clock}) : _clock = clock ?? DateTime.now;

  final DateTime Function() _clock;

  static const _pesos = <PaidPlan, int>{
    (plan: StudyPlan.basic, period: PlanPeriod.month): 50,
    (plan: StudyPlan.basic, period: PlanPeriod.year): 500,
    (plan: StudyPlan.plus, period: PlanPeriod.month): 99,
    (plan: StudyPlan.plus, period: PlanPeriod.year): 990,
  };

  static const _refill = ShopOffer(
    id: 'refill',
    plan: null,
    price: '₱49.00',
    amount: 49,
  );

  final _purchases = StreamController<ShopPurchase>.broadcast();

  /// The plan bought last, as [PretendPlanServer] and the server's own
  /// pretend shop read it.
  Map<String, Object?>? _plan;

  /// Refills no server knows of yet.
  final _refills = <String>{};

  PretendPage? _asks;

  /// Whether it can't be reached, to see what the app does then.
  bool isSilent = false;

  /// The page it would show now; null if none.
  PretendPage? get asks => _asks;

  /// Whether the plan bought last goes on after what's paid for; null if
  /// none was bought.
  bool? get goesOn => _plan == null ? null : _plan!['renews'] == true;

  @override
  String get id => 'pretend';

  @override
  String get name => 'Google Play';

  @override
  Stream<ShopPurchase> get purchases => _purchases.stream;

  @override
  Future<List<ShopOffer>> offers() async {
    _throwIfSilent();
    return [
      for (final MapEntry(key: plan, value: pesos) in _pesos.entries)
        ShopOffer(
          id: '${plan.plan.name}-${plan.period.name}',
          plan: plan,
          price: '₱$pesos.00',
          amount: pesos.toDouble(),
        ),
      _refill,
    ];
  }

  @override
  Future<void> buy(ShopOffer offer, {PaidPlan? from}) async {
    _throwIfSilent();
    _asks = PretendPage(offer);
    notifyListeners();
  }

  @override
  Future<void> manage() async {
    _asks = const PretendPage(null);
    notifyListeners();
  }

  @override
  Future<List<ShopPurchase>> past() async {
    _throwIfSilent();
    return [
      if (_plan case final plan?)
        ShopPurchase(PurchaseState.paid, proof: jsonEncode(plan)),
      for (final proof in _refills)
        ShopPurchase(PurchaseState.paid, proof: proof, isRefill: true),
    ];
  }

  @override
  Future<void> finish(ShopPurchase purchase) async {
    if (_refills.remove(purchase.proof)) notifyListeners();
  }

  void _throwIfSilent() {
    if (isSilent) throw StateError('The pretend shop is silent');
  }

  /// The user closed its page, after saying what becomes of the payment.
  void answer(PurchaseState state) {
    final offer = _asks?.offer;
    _asks = null;
    if (offer != null) {
      switch (state) {
        case PurchaseState.paid when offer.plan == null:
          final proof = jsonEncode({'refill': true, 'id': _newId()});
          _refills.add(proof);
          _purchases.add(ShopPurchase(state, proof: proof, isRefill: true));
        case PurchaseState.paid:
          _sell(_bought(offer.plan!));
        default:
          _purchases.add(ShopPurchase(state));
      }
    }
    notifyListeners();
  }

  /// Has the plan go on or not after what's paid for, as the user picked on
  /// the page for that.
  void setGoesOn(bool goesOn) {
    _asks = null;
    if (PretendPlan.read(_plan, _clock()) case final had?) {
      _sell({
        ..._words(had.plan, had.from),
        'renews': goesOn,
        'paid': had.times,
      });
    }
    notifyListeners();
  }

  Map<String, Object?> _bought(PaidPlan plan) {
    final now = _clock().toUtc();
    final had = PretendPlan.read(_plan, now);
    if (had == null || !had.until.isAfter(now)) {
      return {..._words(plan, now), 'renews': true};
    }
    if (!startsAtOnce(from: had.plan, to: plan)) {
      return {
        ..._words(had.plan, had.from),
        'next': _words(plan, had.until),
        'renews': true,
      };
    }
    // More of the same period is paid for until that ends, as it was.
    final isSamePeriod = had.plan.period == plan.period;
    return {..._words(plan, isSamePeriod ? had.from : now), 'renews': true};
  }

  static Map<String, Object?> _words(PaidPlan plan, DateTime from) => {
    'plan': plan.plan.name,
    'every': plan.period.name,
    'from': from.toIso8601String(),
  };

  void _sell(Map<String, Object?> plan) {
    _plan = {...plan, 'id': _newId()};
    _purchases.add(ShopPurchase(PurchaseState.paid, proof: jsonEncode(_plan)));
  }

  static String _newId() => '${math.Random().nextInt(1 << 31)}';

  /// What was bought, to keep.
  Object? toJson() => {
    'plan': _plan,
    'refills': [..._refills],
  };

  /// Has bought what [toJson] said, or nothing if that's null.
  void restore(Object? json) {
    _asks = null;
    _plan = null;
    _refills.clear();
    if (json case {'plan': final Map<String, Object?>? plan}) _plan = plan;
    if (json case {'refills': final List<Object?> refills}) {
      _refills.addAll(refills.whereType());
    }
    notifyListeners();
  }

  @override
  void dispose() {
    unawaited(_purchases.close());
    super.dispose();
  }
}

/// A page of the [PretendShop]: to pay for [offer], or if that's null to end
/// the plan.
class PretendPage {
  const PretendPage(this.offer);

  final ShopOffer? offer;
}

/// A plan as the [PretendShop] sold it: which it is, [from] when that's
/// counted, how many [times] it was paid for, and [until] when that lasts.
class PretendPlan {
  const PretendPlan._({
    required this.plan,
    required this.from,
    required this.times,
    required this.until,
    required this.renews,
    this.next,
  });

  /// What [proof] says at [now]; null if that's nothing.
  static PretendPlan? read(Map<String, Object?>? proof, DateTime now) {
    final (:plan, :from) = _named(proof);
    if (plan == null || from == null) return null;
    final (plan: next, from: nextFrom) = switch (proof!['next']) {
      final Map<String, Object?> next => _named(next),
      _ => (plan: null, from: null),
    };
    final hasChanged = nextFrom != null && !nextFrom.isAfter(now);
    final (nowPlan, start) = hasChanged ? (next!, nextFrom) : (plan, from);
    final months = nowPlan.period == PlanPeriod.year ? 12 : 1;
    final renews = proof['renews'] == true;
    var times = switch (proof['paid']) {
      final int paid when !hasChanged && paid > 0 => paid,
      _ => 1,
    };
    while (renews && !addMonths(start, times * months).isAfter(now)) {
      times++;
    }
    return PretendPlan._(
      plan: nowPlan,
      from: start,
      times: times,
      until: addMonths(start, times * months),
      renews: renews,
      next: hasChanged ? null : next,
    );
  }

  static ({PaidPlan? plan, DateTime? from}) _named(
    Map<String, Object?>? words,
  ) {
    final plan = StudyPlan.values.asNameMap()[words?['plan']];
    final period = PlanPeriod.values.asNameMap()[words?['every']];
    return (
      plan: plan == null || period == null
          ? null
          : (plan: plan, period: period),
      from: DateTime.tryParse('${words?['from']}')?.toUtc(),
    );
  }

  final PaidPlan plan;
  final DateTime from;
  final int times;
  final DateTime until;
  final bool renews;
  final PaidPlan? next;
}

/// [months] after [time]: on the same day of the month, or its last.
DateTime addMonths(DateTime time, int months) {
  final first = DateTime.utc(time.year, time.month + months);
  final days = DateTime.utc(first.year, first.month + 1, 0).day;
  return DateTime.utc(
    first.year,
    first.month,
    math.min(time.day, days),
    time.hour,
    time.minute,
    time.second,
  );
}

/// Counts what's left of one user's plan, by the main rules of
/// `server/ai/src/plans.js`.
class PretendPlanServer implements PlanServer {
  PretendPlanServer({DateTime Function()? clock, this.trialPdfs = 0})
    : _clock = clock ?? DateTime.now;

  final DateTime Function() _clock;

  /// How big the free try is. There's none for now.
  final int trialPdfs;

  static const refillPdfs = 35;
  static const pdfs = {StudyPlan.basic: 15, StudyPlan.plus: 50};

  /// What one PDF costs, in US dollars.
  static const dollars = 0.013;

  /// Whether it can't be reached, to see what the app does then.
  bool isOffline = false;

  /// Told whenever what it counts changes.
  VoidCallback? onChanged;

  String? _pass;
  Map<String, Object?>? _proof;

  /// How many of the month's PDFs are used, or of the free ones.
  double _used = 0;
  DateTime? _month;
  double _refill = 0;
  DateTime? _refillUntil;

  @override
  bool get isSetUp => true;

  @override
  Future<PlansOverview> overview({String? pass}) async {
    _throwIfOffline();
    return PlansOverview(
      isOn: true,
      trialPdfs: trialPdfs,
      pdfs: pdfs,
      refillPdfs: refillPdfs,
      yours: pass != null && pass == _pass && _hasSome ? yours : null,
    );
  }

  @override
  Future<GivenPlan> startTrial(String fingerprint) async {
    _throwIfOffline();
    if (trialPdfs == 0) throw const PlanException(PlanProblem.noPlan);
    return _given();
  }

  @override
  Future<GivenPlan?> claim({
    required String shop,
    required String proof,
    String? pass,
  }) async {
    _throwIfOffline();
    final said = jsonDecode(proof) as Map<String, Object?>;
    if (said['refill'] == true) {
      final until = yours.newRefillUntil;
      if (until == null) throw const PlanException(PlanProblem.noPlan);
      _refill += refillPdfs;
      _refillUntil = until;
    } else {
      final had = _plan;
      _proof = said;
      if (had == null) _used = 0;
    }
    return _given();
  }

  GivenPlan _given() {
    final given = (plan: yours, pass: _pass ??= _newPass());
    onChanged?.call();
    return given;
  }

  void _throwIfOffline() {
    if (isOffline) throw const PlanException(PlanProblem.offline);
  }

  /// Whether there's a plan, or a free try.
  bool get _hasSome => trialPdfs > 0 || _plan != null;

  PretendPlan? get _plan => PretendPlan.read(_proof, _clock());

  /// What's left, brought up to now.
  MyPlan get yours {
    final now = _clock().toUtc();
    final plan = _plan;
    if (plan == null) {
      return MyPlan(
        plan: StudyPlan.trial,
        pdfs: trialPdfs.toDouble(),
        left: math.max(0, trialPdfs - _used),
        isUsedUp: trialPdfs - _used < 0.01,
      );
    }
    var back = 1;
    while (addMonths(plan.until, -back).isAfter(now)) {
      back++;
    }
    final month = addMonths(plan.until, -back);
    final monthEnds = addMonths(plan.until, 1 - back);
    if (_month != month) {
      _used = _month == null ? _used : 0;
      _month = month;
    }
    if (!(_refillUntil?.isAfter(now) ?? false)) _refill = 0;
    final all = pdfs[plan.plan.plan]!.toDouble();
    final left = math.max(0.0, all - _used);
    final hasEnded = !plan.until.isAfter(now);
    final refillEnds = plan.plan.period == PlanPeriod.month
        ? monthEnds
        : DateTime.fromMillisecondsSinceEpoch(
            math.min(
              addMonths(now, 1).millisecondsSinceEpoch,
              plan.until.millisecondsSinceEpoch,
            ),
            isUtc: true,
          );
    return MyPlan(
      plan: plan.plan.plan,
      period: plan.plan.period,
      pdfs: all,
      left: left,
      isUsedUp: left + _refill < 0.01,
      newOnesAt: !hasEnded && (plan.renews || monthEnds.isBefore(plan.until))
          ? monthEnds
          : null,
      until: plan.until,
      renews: plan.renews,
      next: plan.next,
      hasEnded: hasEnded,
      refillLeft: _refill,
      refillUntil: _refill > 0 ? _refillUntil : null,
      newRefillUntil: hasEnded ? null : refillEnds,
    );
  }

  /// Counts [pdfs] as used, of a refill first.
  void use(double pdfs) {
    // Brings what's counted up to this month.
    yours;
    final ofRefill = math.min(_refill, pdfs);
    _refill -= ofRefill;
    _used += pdfs - ofRefill;
    onChanged?.call();
  }

  /// Why nothing can be made with [pass] now; null if something can.
  AiProblem? refusal(String? pass) {
    if (pass == null || pass != _pass || !_hasSome) return AiProblem.needsPlan;
    final yours = this.yours;
    return yours.hasEnded
        ? AiProblem.planEnded
        : !yours.isUsedUp
        ? null
        : yours.isTrial
        ? AiProblem.trialUsed
        : AiProblem.usedUp;
  }

  static String _newPass() {
    final random = math.Random.secure();
    return [for (var i = 0; i < 64; i++) random.nextInt(16).toRadixString(16)]
        .join();
  }

  /// All it counted, to keep.
  Object? toJson() => {
    'pass': _pass,
    'proof': _proof,
    'used': _used,
    'month': _month?.toIso8601String(),
    'refill': _refill,
    'refillUntil': _refillUntil?.toIso8601String(),
  };

  /// Goes on with what [toJson] said, or starts anew if that's null.
  void restore(Object? json) {
    final kept = json is Map<String, Object?> ? json : const {};
    double number(Object? value) => value is num ? value.toDouble() : 0;
    _pass = kept['pass'] as String?;
    _proof = kept['proof'] as Map<String, Object?>?;
    _used = number(kept['used']);
    _month = DateTime.tryParse('${kept['month']}');
    _refill = number(kept['refill']);
    _refillUntil = DateTime.tryParse('${kept['refillUntil']}');
    onChanged?.call();
  }
}

/// The real AI, counted by [plans] as the server would.
class PretendlyPaidAi extends OpenAi {
  PretendlyPaidAi(this.plans, {super.server, super.newClient});

  final PretendPlanServer plans;

  @override
  Future<AiAnswer> ask({
    required String model,
    required String instructions,
    required String text,
    required String schemaName,
    required Map<String, Object?> schema,
    String? task,
    String? effort,
    String? pass,
  }) async {
    if (plans.refusal(pass) case final problem?) {
      throw AiException(
        problem,
        plan: problem == AiProblem.needsPlan ? null : plans.yours,
      );
    }
    final answer = await super.ask(
      model: model,
      instructions: instructions,
      text: text,
      schemaName: schemaName,
      schema: schema,
      task: task,
      effort: effort,
    );
    final cost = answer.tokens.costWith(model) ?? 0;
    plans.use(cost / PretendPlanServer.dollars);
    return AiAnswer(answer.json, answer.tokens, plan: plans.yours);
  }
}
