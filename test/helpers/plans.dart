import 'package:lockin_z/data/repositories/plan_repository.dart';
import 'package:lockin_z/data/repositories/settings_repository.dart';
import 'package:lockin_z/data/services/free_try_device.dart';
import 'package:lockin_z/data/services/plan_server.dart';
import 'package:lockin_z/data/services/pretend_plans.dart';
import 'package:lockin_z/data/services/shop.dart';
import 'package:lockin_z/domain/models/study_plan.dart';

const basicMonthly = (plan: StudyPlan.basic, period: PlanPeriod.month);
const basicYearly = (plan: StudyPlan.basic, period: PlanPeriod.year);
const plusMonthly = (plan: StudyPlan.plus, period: PlanPeriod.month);
const plusYearly = (plan: StudyPlan.plus, period: PlanPeriod.year);

/// Plans in a pretend shop, counted by a pretend server, on [now]. There's a
/// free try of [trialPdfs] before them, which the real server has none of
/// for now.
class TryPlans {
  TryPlans(this.settings, {this.trialPdfs = 5});

  final SettingsRepository settings;
  final int trialPdfs;
  DateTime now = DateTime.utc(2026, 12, 27, 9);
  final phone = FakeFreeTryDevice();
  late final shop = PretendShop(clock: () => now);
  late final server = PretendPlanServer(clock: () => now, trialPdfs: trialPdfs);

  /// The app's side of it, as after the app starts.
  PlanRepository open({
    PlanServer? server,
    Shop? shop,
    Duration firstRetry = const Duration(hours: 1),
  }) => PlanRepository(
    settings,
    server: server ?? this.server,
    shop: shop ?? this.shop,
    device: phone,
    firstRetry: firstRetry,
    clock: () => now,
  );

  Future<ShopOffer> offer(PaidPlan? plan) async =>
      (await shop.offers()).singleWhere((offer) => offer.plan == plan);

  /// Has the user pay for [plan], or for a refill if that's null.
  Future<void> buy(
    PlanRepository plans,
    PaidPlan? plan, {
    PurchaseState becomes = PurchaseState.paid,
  }) async {
    await plans.buy(await offer(plan));
    shop.answer(becomes);
    await settled();
  }

  /// Until everything that was started is done, also in a widget test, whose
  /// timers stand still.
  static Future<void> settled() async {
    for (var i = 0; i < 500; i++) {
      await Future<void>.value();
    }
  }
}

/// A phone with [stands] to stand for it, or without such a thing.
class FakeFreeTryDevice implements FreeTryDevice {
  /// What stands for it.
  String? stands;

  @override
  Future<String?> word() async => stands;
}

/// Fails as [problem] says, as long as there is one.
class TroubledPlanServer implements PlanServer {
  TroubledPlanServer(this._server);

  final PlanServer _server;
  PlanProblem? problem;

  /// What it was asked, in order.
  final asked = <String>[];

  void _ask(String what) {
    asked.add(what);
    if (problem case final problem?) throw PlanException(problem);
  }

  @override
  bool get isSetUp => _server.isSetUp;

  @override
  Future<PlansOverview> overview({String? pass}) async {
    _ask('overview');
    return _server.overview(pass: pass);
  }

  @override
  Future<GivenPlan> startTrial(String fingerprint) async {
    _ask('trial $fingerprint');
    return _server.startTrial(fingerprint);
  }

  @override
  Future<GivenPlan?> claim({
    required String shop,
    required String proof,
    String? pass,
  }) async {
    _ask('claim');
    return _server.claim(shop: shop, proof: proof, pass: pass);
  }
}
