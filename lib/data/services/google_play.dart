import 'dart:async';

import 'package:in_app_purchase_android/billing_client_wrappers.dart';
import 'package:in_app_purchase_android/in_app_purchase_android.dart';
import 'package:in_app_purchase_platform_interface/in_app_purchase_platform_interface.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../domain/models/study_plan.dart';
import 'shop.dart';

/// Plans bought in Google Play.
///
/// In the Play Console there are two subscriptions, called as in [StudyPlan],
/// each with a base plan for every [PlanPeriod], and a one-time product for
/// the [_refill]. The server asks Google itself what was paid for (see
/// `server/ai/src/google_play.js`).
class GooglePlay implements Shop {
  GooglePlay({
    InAppPurchasePlatform? play,
    InAppPurchaseAndroidPlatformAddition? more,
    this._open = _openPage,
    this._longest = const Duration(seconds: 6),
  }) : _givenPlay = play,
       _givenMore = more;

  static const _app = 'io.github.qwerty7605.lockin_z';
  static const _refill = 'refill';
  static const _sold = [StudyPlan.basic, StudyPlan.plus];

  final InAppPurchasePlatform? _givenPlay;
  final InAppPurchaseAndroidPlatformAddition? _givenMore;
  final Future<bool> Function(Uri) _open;

  /// How long Google Play may take to answer. Where it isn't signed in or
  /// isn't there, it would never.
  final Duration _longest;

  Future<T> _soon<T>(Future<T> answer) =>
      answer.timeout(_longest, onTimeout: () => throw const _Silent());

  /// Google Play's package has to be started, and talks to Google Play from
  /// then on, so that's only done once plans are asked about.
  static final InAppPurchasePlatform _started = () {
    InAppPurchaseAndroidPlatform.registerPlatform();
    return InAppPurchasePlatform.instance;
  }();

  InAppPurchasePlatform get _play => _givenPlay ?? _started;

  InAppPurchaseAndroidPlatformAddition get _more {
    if (_givenMore case final more?) return more;
    _play;
    return InAppPurchasePlatformAddition.instance!
        as InAppPurchaseAndroidPlatformAddition;
  }

  /// What Google Play sells, by [ShopOffer.id].
  Map<String, GooglePlayProductDetails> _products = const {};

  @override
  String get id => 'google';

  @override
  String get name => 'Google Play';

  static Future<bool> _openPage(Uri page) =>
      launchUrl(page, mode: LaunchMode.externalApplication);

  @override
  Future<List<ShopOffer>> offers() async {
    if (!await _soon(_play.isAvailable())) throw const _Silent();
    final answer = await _soon(
      _play.queryProductDetails({for (final plan in _sold) plan.name, _refill}),
    );
    if (answer.error != null) throw const _Silent();
    final products = <String, GooglePlayProductDetails>{};
    final offers = <ShopOffer>[];
    for (final product in answer.productDetails) {
      if (product is! GooglePlayProductDetails) continue;
      final PaidPlan? plan;
      if (product.id == _refill) {
        plan = null;
      } else {
        plan = _planOf(product);
        if (plan == null) continue;
      }
      final id = plan == null
          ? _refill
          : '${plan.plan.name} ${plan.period.name}';
      if (products.containsKey(id)) continue;
      products[id] = product;
      offers.add(
        ShopOffer(
          id: id,
          plan: plan,
          price: product.price,
          amount: product.rawPrice,
        ),
      );
    }
    _products = products;
    return offers;
  }

  /// The plan [product] is, at its usual price: null for anything else, such
  /// as a special offer, which not everyone may take.
  PaidPlan? _planOf(GooglePlayProductDetails product) {
    final index = product.subscriptionIndex;
    if (index == null) return null;
    final offer = product.productDetails.subscriptionOfferDetails![index];
    if (offer.offerId != null) return null;
    final plan = _sold.where((plan) => plan.name == product.id).firstOrNull;
    final period = PlanPeriod.values.asNameMap()[offer.basePlanId];
    return plan == null || period == null ? null : (plan: plan, period: period);
  }

  @override
  Future<void> buy(ShopOffer offer, {PaidPlan? from}) async {
    final product = _products[offer.id];
    if (product == null) throw const _Silent();
    final plan = offer.plan;
    final before = plan == null ? null : await _planBefore();
    final opened = await _play.buyNonConsumable(
      purchaseParam: GooglePlayPurchaseParam(
        productDetails: product,
        offerToken: product.offerToken,
        changeSubscriptionParam: before == null
            ? null
            : ChangeSubscriptionParam(
                oldPurchaseDetails: before,
                replacementMode: _howToChange(before, from, plan!),
              ),
      ),
    );
    if (!opened) throw const _Silent();
  }

  /// The plan the user pays for in Google Play now, if any. Buying another
  /// has to take its place, or both would be paid for.
  Future<GooglePlayPurchaseDetails?> _planBefore() async => (await _bought())
      .where(
        (purchase) =>
            purchase.status == PurchaseStatus.purchased &&
            _sold.any((plan) => plan.name == purchase.productID),
      )
      .firstOrNull;

  /// More starts at once, and the rest when what was paid for is over. Google
  /// Play doesn't say if [before] is paid by the month or the year, but the
  /// server did: [from].
  static ReplacementMode _howToChange(
    GooglePlayPurchaseDetails before,
    PaidPlan? from,
    PaidPlan to,
  ) {
    final plan = _sold.firstWhere((plan) => plan.name == before.productID);
    final had = from != null && from.plan == plan
        ? from
        : (plan: plan, period: PlanPeriod.month);
    if (!startsAtOnce(from: had, to: to)) return ReplacementMode.deferred;
    // Google Play takes only the difference where each day costs more than
    // before. A year costs less a day than its months, so it's paid in full,
    // and what's left of the month is added to it.
    return to.plan == plan
        ? ReplacementMode.chargeFullPrice
        : ReplacementMode.chargeProratedPrice;
  }

  Future<List<GooglePlayPurchaseDetails>> _bought() async {
    final answer = await _soon(_more.queryPastPurchases());
    if (answer.error != null) throw const _Silent();
    return answer.pastPurchases;
  }

  @override
  late final Stream<ShopPurchase> purchases = _play.purchaseStream
      .asyncExpand(_told)
      .asBroadcastStream();

  Stream<ShopPurchase> _told(List<PurchaseDetails> all) async* {
    for (final purchase in all) {
      final state = switch (purchase.status) {
        PurchaseStatus.purchased ||
        PurchaseStatus.restored => PurchaseState.paid,
        PurchaseStatus.pending => PurchaseState.waiting,
        PurchaseStatus.canceled => PurchaseState.cancelled,
        PurchaseStatus.error => PurchaseState.failed,
      };
      if (state != PurchaseState.paid) {
        yield ShopPurchase(state);
      } else if (_proofOf(purchase) case final proof?) {
        yield ShopPurchase(
          state,
          proof: proof,
          isRefill: purchase.productID == _refill,
        );
      } else {
        // It went well, but Google Play doesn't say what with, such as for a
        // change that waits.
        try {
          yield* Stream.fromIterable(await past());
        } on Object {
          // It's found the next time the app asks.
        }
      }
    }
  }

  static String? _proofOf(PurchaseDetails purchase) {
    final token = purchase.verificationData.serverVerificationData;
    if (token.isEmpty) return null;
    return switch (purchase.productID) {
      _refill => 'refill:$token',
      final id when _sold.any((plan) => plan.name == id) => 'plan:$token',
      _ => null,
    };
  }

  @override
  Future<List<ShopPurchase>> past() async => [
    for (final purchase in await _bought())
      if (purchase.status == PurchaseStatus.purchased)
        if (_proofOf(purchase) case final proof?)
          ShopPurchase(
            PurchaseState.paid,
            proof: proof,
            isRefill: purchase.productID == _refill,
          ),
  ];

  /// The server has told Google already. This is for when it couldn't, as
  /// Google gives the money back after three days without it.
  @override
  Future<void> finish(ShopPurchase purchase) async {
    for (final bought in await _bought()) {
      if (_proofOf(bought) != purchase.proof) continue;
      if (purchase.isRefill) {
        await _soon(_more.consumePurchase(bought));
      } else if (bought.pendingCompletePurchase) {
        await _soon(_play.completePurchase(bought));
      }
    }
  }

  @override
  Future<void> manage() async {
    final page = Uri.https('play.google.com', '/store/account/subscriptions', {
      'package': _app,
    });
    if (!await _open(page)) throw const _Silent();
  }
}

/// Google Play can't be asked now, or can't sell anything on this device.
class _Silent implements Exception {
  const _Silent();

  @override
  String toString() => "Google Play can't be reached.";
}
