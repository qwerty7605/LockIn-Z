import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../data/repositories/plan_repository.dart';
import '../../../domain/models/study_plan.dart';

/// The Plans screen: the user's plan for the study tools, and those they can
/// buy.
class PlansViewModel extends ChangeNotifier {
  PlansViewModel({required this._planRepository}) {
    _planRepository.addListener(notifyListeners);
    // Not at once: this is made while the screen is built, when nothing else
    // may be told to change.
    scheduleMicrotask(_planRepository.seen);
    unawaited(load());
  }

  final PlanRepository _planRepository;
  bool _isDisposed = false;

  bool _isLoading = true;
  List<ShopOffer> _offers = const [];
  bool _isShopSilent = false;
  bool _isOpening = false;
  PlanPeriod? _period;

  bool get isLoading => _isLoading;

  PlansOverview get plans => _planRepository.plans;

  DateTime get now => _planRepository.now;

  MyPlan? get yours => plans.yours;

  Buying get buying => _planRepository.buying;

  String get shopName => _planRepository.shopName;

  /// Whether the shop couldn't be asked what it sells.
  bool get isShopSilent => _isShopSilent;

  /// Whether the shop has anything to sell on this device.
  bool get canBuy => _offers.isNotEmpty;

  /// Whether to show plans paid for by the month or the year: as the user
  /// picked, or as they pay now.
  PlanPeriod get period => _period ?? yours?.period ?? PlanPeriod.month;

  set period(PlanPeriod period) {
    _period = period;
    notifyListeners();
  }

  /// What the shop asks for [plan]; null if it doesn't sell it.
  ShopOffer? offerOf(PaidPlan plan) =>
      _offers.where((offer) => offer.plan == plan).firstOrNull;

  /// What it asks for a refill; null if it doesn't sell one.
  ShopOffer? get refill =>
      _offers.where((offer) => offer.plan == null).firstOrNull;

  /// How many months a year of every plan is cheaper than twelve single ones,
  /// at least. It can differ from one country's prices to another's.
  int get monthsFree {
    int? least;
    for (final plan in plans.pdfs.keys) {
      final month = offerOf((plan: plan, period: PlanPeriod.month))?.amount;
      final year = offerOf((plan: plan, period: PlanPeriod.year))?.amount;
      if (month == null || year == null || month <= 0) return 0;
      final free = 12 - (year / month - 0.05).ceil();
      if (least == null || free < least) least = free;
    }
    return least == null || least < 0 ? 0 : least;
  }

  /// When [plan] would start if it was bought now: null for at once, which
  /// also goes for the first plan.
  DateTime? startOf(PaidPlan plan) {
    final yours = this.yours;
    final paid = yours?.paid;
    if (paid == null || yours!.hasEnded || paid == plan) return null;
    return startsAtOnce(from: paid, to: plan) ? null : yours.until;
  }

  /// Asks the server and the shop.
  Future<void> load() async {
    await _planRepository.refresh();
    if (plans.isOn) await _loadOffers();
    _isLoading = false;
    _notify();
  }

  Future<void> _loadOffers() async {
    try {
      _offers = await _planRepository.offers();
      _isShopSilent = false;
    } on Object {
      _isShopSilent = true;
    }
  }

  /// Whether something is being bought, or was paid for and isn't set up yet,
  /// so nothing else can be: nobody should pay twice.
  bool get isBusy =>
      _isOpening || buying == Buying.settingUp || buying == Buying.late;

  /// Opens the shop's page to pay for [offer]. Throws if it can't be opened.
  Future<void> buy(ShopOffer offer) async {
    if (isBusy) return;
    _isOpening = true;
    _notify();
    try {
      await _planRepository.buy(offer);
    } finally {
      _isOpening = false;
      _notify();
    }
  }

  /// Looks for a plan the user has on another device. Returns whether there
  /// is one. Throws if the shop or the server can't be asked.
  Future<bool> bringBack() => _planRepository.bringBack();

  /// Opens the shop's page where plans are ended.
  Future<void> manage() => _planRepository.manage();

  /// Has what's paid for set up now.
  Future<void> setUpAgain() => _planRepository.tryAgain();

  void _notify() {
    if (!_isDisposed) notifyListeners();
  }

  @override
  void dispose() {
    _isDisposed = true;
    _planRepository.removeListener(notifyListeners);
    super.dispose();
  }
}
