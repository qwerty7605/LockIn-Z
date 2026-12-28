import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:in_app_purchase_android/billing_client_wrappers.dart';
import 'package:in_app_purchase_android/in_app_purchase_android.dart';
import 'package:in_app_purchase_platform_interface/in_app_purchase_platform_interface.dart';
import 'package:lockin_z/data/services/google_play.dart';
import 'package:lockin_z/data/services/shop.dart';
import 'package:lockin_z/domain/models/study_plan.dart';

const _basicMonth = (plan: StudyPlan.basic, period: PlanPeriod.month);
const _basicYear = (plan: StudyPlan.basic, period: PlanPeriod.year);
const _plusMonth = (plan: StudyPlan.plus, period: PlanPeriod.month);
const _plusYear = (plan: StudyPlan.plus, period: PlanPeriod.year);

void main() {
  late _Play play;
  late GooglePlay shop;
  late List<Uri> opened;

  setUp(() {
    play = _Play();
    opened = [];
    shop = GooglePlay(
      play: play,
      more: _More(play),
      open: (page) async {
        opened.add(page);
        return true;
      },
    );
  });

  Future<ShopOffer> offerOf(PaidPlan? plan) async =>
      (await shop.offers()).singleWhere((offer) => offer.plan == plan);

  test('sells the plans and the refill at their usual price', () async {
    final offers = await shop.offers();

    expect(
      {for (final offer in offers) offer.plan: (offer.price, offer.amount)},
      {
        _basicMonth: ('₱50.00', 50),
        _basicYear: ('₱500.00', 500),
        _plusMonth: ('₱99.00', 99),
        _plusYear: ('₱990.00', 990),
        null: ('₱49.00', 49),
      },
    );
    expect(offers, hasLength(5), reason: 'no special offers, nothing odd');
    expect(offers.map((offer) => offer.id).toSet(), hasLength(5));
  });

  test("says so when it can't be asked", () async {
    play.isThere = false;
    await expectLater(shop.offers(), throwsException);
    play
      ..isThere = true
      ..isSilent = true;
    await expectLater(shop.offers(), throwsException);
    await expectLater(shop.past(), throwsException);
  });

  test("doesn't wait forever for an answer", () async {
    shop = GooglePlay(
      play: play,
      more: _More(play),
      longest: const Duration(milliseconds: 10),
    );
    play.neverAnswers = true;
    await expectLater(shop.offers(), throwsException);
    await expectLater(shop.past(), throwsException);
  });

  test("starts Google Play's package itself", () async {
    // As in the app, where nothing else does. Here it finds no Google Play.
    TestWidgetsFlutterBinding.ensureInitialized();
    final real = GooglePlay(longest: const Duration(milliseconds: 50));
    expect(real.purchases, isA<Stream<ShopPurchase>>());
    await expectLater(real.offers(), throwsA(anything));
    await expectLater(real.past(), throwsA(anything));
  });

  test('a first plan takes the place of none', () async {
    await shop.buy(await offerOf(_plusYear));

    expect(play.bought!.productDetails.id, 'plus');
    expect(play.bought!.offerToken, 'plus year token');
    expect(play.bought!.changeSubscriptionParam, isNull);
  });

  test('another plan takes the place of the one before', () async {
    play.past = [_purchase('plus', 'p1'), _purchase('refill', 'r1')];
    Future<ReplacementMode?> change(PaidPlan from, PaidPlan to) async {
      play.past = [_purchase(from.plan.name, 'p1')];
      await shop.buy(await offerOf(to), from: from);
      final change = play.bought!.changeSubscriptionParam!;
      expect(
        change.oldPurchaseDetails.verificationData.serverVerificationData,
        'p1',
      );
      return change.replacementMode;
    }

    const now = ReplacementMode.chargeProratedPrice;
    const later = ReplacementMode.deferred;
    expect(await change(_basicMonth, _plusMonth), now);
    expect(await change(_basicYear, _plusMonth), now);
    expect(await change(_plusMonth, _basicMonth), later);
    expect(await change(_plusMonth, _basicYear), later);
    expect(await change(_plusYear, _plusMonth), later);
    expect(
      await change(_basicMonth, _basicYear),
      ReplacementMode.chargeFullPrice,
    );
  });

  test('a refill leaves the plan alone', () async {
    play.past = [_purchase('basic', 'p1')];
    await shop.buy(await offerOf(null), from: _basicMonth);

    expect(play.bought!.productDetails.id, 'refill');
    expect(play.bought!.changeSubscriptionParam, isNull);
  });

  test("nothing is bought while Google Play can't say what's paid for "
      'already', () async {
    final offer = await offerOf(_plusMonth);
    play.isSilent = true;
    await expectLater(shop.buy(offer), throwsException);
    expect(play.bought, isNull);
  });

  test('tells what becomes of what is bought', () async {
    final told = <ShopPurchase>[];
    shop.purchases.listen(told.add);
    play.stream
      ..add([_purchase('basic', 'token-1')])
      ..add([_purchase('refill', 'token-2')])
      ..add([_purchase('plus', 'token-3', state: PurchaseStatus.pending)])
      ..add([_nothing(PurchaseStatus.canceled)])
      ..add([_nothing(PurchaseStatus.error)])
      ..add([_purchase('other', 'token-4')]);
    await pumpEventQueue();

    expect(
      [for (final one in told) (one.state, one.proof, one.isRefill)],
      [
        (PurchaseState.paid, 'plan:token-1', false),
        (PurchaseState.paid, 'refill:token-2', true),
        (PurchaseState.waiting, '', false),
        (PurchaseState.cancelled, '', false),
        (PurchaseState.failed, '', false),
      ],
    );
  });

  test('finds a change that Google Play only says went well', () async {
    final told = <ShopPurchase>[];
    shop.purchases.listen(told.add);
    play
      ..past = [_purchase('basic', 'new')]
      ..stream.add([_nothing(PurchaseStatus.purchased)]);
    await pumpEventQueue();
    expect(told.single.proof, 'plan:new');

    // It goes on after Google Play couldn't be asked.
    play
      ..isSilent = true
      ..stream.add([_nothing(PurchaseStatus.purchased)])
      ..stream.add([_purchase('plus', 'next')]);
    await pumpEventQueue();
    expect(told.last.proof, 'plan:next');
  });

  test('brings back only what was paid for', () async {
    play.past = [
      _purchase('basic', 'a'),
      _purchase('plus', 'b', state: PurchaseStatus.pending),
      _purchase('other', 'c'),
    ];
    expect([for (final one in await shop.past()) one.proof], ['plan:a']);
  });

  test('tells Google Play what arrived', () async {
    play.past = [
      _purchase('basic', 'a'),
      _purchase('refill', 'b'),
      _purchase('plus', 'c', isKnown: true),
    ];
    Future<void> finish(String proof, {bool isRefill = false}) => shop.finish(
      ShopPurchase(PurchaseState.paid, proof: proof, isRefill: isRefill),
    );
    await finish('plan:a');
    await finish('refill:b', isRefill: true);
    await finish('plan:c');
    await finish('plan:gone');
    expect(play.acknowledged, ['a']);
    expect(play.consumed, ['b']);
  });

  test("opens Google Play's page to end a plan", () async {
    await shop.manage();
    expect(
      opened.single.toString(),
      'https://play.google.com/store/account/subscriptions'
      '?package=io.github.qwerty7605.lockin_z',
    );
  });
}

GooglePlayPurchaseDetails _purchase(
  String product,
  String token, {
  PurchaseStatus state = PurchaseStatus.purchased,
  bool isKnown = false,
}) => GooglePlayPurchaseDetails(
  productID: product,
  verificationData: PurchaseVerificationData(
    localVerificationData: '',
    serverVerificationData: token,
    source: 'google_play',
  ),
  transactionDate: null,
  billingClientPurchase: PurchaseWrapper(
    orderId: '',
    packageName: '',
    purchaseTime: 0,
    purchaseToken: token,
    signature: '',
    products: [product],
    isAutoRenewing: true,
    originalJson: '',
    isAcknowledged: isKnown,
    purchaseState: PurchaseStateWrapper.purchased,
  ),
  status: state,
);

PurchaseDetails _nothing(PurchaseStatus status) => PurchaseDetails(
  productID: '',
  verificationData: PurchaseVerificationData(
    localVerificationData: '',
    serverVerificationData: '',
    source: 'google_play',
  ),
  transactionDate: null,
  status: status,
);

SubscriptionOfferDetailsWrapper _base(
  String plan,
  String period,
  int price, {
  String? offer,
}) => SubscriptionOfferDetailsWrapper(
  basePlanId: period,
  offerId: offer,
  offerTags: const [],
  offerIdToken: '$plan $period token',
  pricingPhases: [
    PricingPhaseWrapper(
      billingCycleCount: 0,
      billingPeriod: period == 'month' ? 'P1M' : 'P1Y',
      formattedPrice: '₱$price.00',
      priceAmountMicros: price * 1000000,
      priceCurrencyCode: 'PHP',
      recurrenceMode: RecurrenceMode.infiniteRecurring,
    ),
  ],
);

ProductDetailsWrapper _subscription(
  String id,
  List<SubscriptionOfferDetailsWrapper> offers,
) => ProductDetailsWrapper(
  description: '',
  name: id,
  productId: id,
  productType: ProductType.subs,
  title: id,
  subscriptionOfferDetails: offers,
);

class _Play extends InAppPurchasePlatform {
  bool isThere = true;
  bool isSilent = false;
  bool neverAnswers = false;
  final stream = StreamController<List<PurchaseDetails>>.broadcast();
  List<GooglePlayPurchaseDetails> past = [];
  GooglePlayPurchaseParam? bought;
  final acknowledged = <String>[];
  final consumed = <String>[];

  @override
  Stream<List<PurchaseDetails>> get purchaseStream => stream.stream;

  @override
  Future<bool> isAvailable() =>
      neverAnswers ? Completer<bool>().future : Future.value(isThere);

  @override
  Future<ProductDetailsResponse> queryProductDetails(Set<String> ids) async {
    expect(ids, {'basic', 'plus', 'refill'});
    return ProductDetailsResponse(
      productDetails: [
        for (final product in [
          _subscription('basic', [
            _base('basic', 'month', 1, offer: 'first-month'),
            _base('basic', 'month', 50),
            _base('basic', 'year', 500),
            _base('basic', 'week', 15),
          ]),
          _subscription('plus', [
            _base('plus', 'month', 99),
            _base('plus', 'year', 990),
          ]),
          const ProductDetailsWrapper(
            description: '',
            name: 'refill',
            productId: 'refill',
            productType: ProductType.inapp,
            title: 'refill',
            oneTimePurchaseOfferDetails: OneTimePurchaseOfferDetailsWrapper(
              formattedPrice: '₱49.00',
              priceAmountMicros: 49000000,
              priceCurrencyCode: 'PHP',
            ),
          ),
        ])
          ...GooglePlayProductDetails.fromProductDetails(product),
      ],
      notFoundIDs: const [],
      error: isSilent ? IAPError(source: '', code: '', message: '') : null,
    );
  }

  @override
  Future<bool> buyNonConsumable({required PurchaseParam purchaseParam}) async {
    bought = purchaseParam as GooglePlayPurchaseParam;
    return true;
  }

  @override
  Future<void> completePurchase(PurchaseDetails purchase) async =>
      acknowledged.add(purchase.verificationData.serverVerificationData);
}

class _More implements InAppPurchaseAndroidPlatformAddition {
  _More(this._play);

  final _Play _play;

  @override
  Future<QueryPurchaseDetailsResponse> queryPastPurchases({
    String? applicationUserName,
  }) async {
    if (_play.neverAnswers) await Completer<void>().future;
    return QueryPurchaseDetailsResponse(
      pastPurchases: _play.isSilent ? const [] : _play.past,
      error: _play.isSilent
          ? IAPError(source: '', code: '', message: '')
          : null,
    );
  }

  @override
  Future<BillingResultWrapper> consumePurchase(PurchaseDetails purchase) async {
    _play.consumed.add(purchase.verificationData.serverVerificationData);
    return const BillingResultWrapper(responseCode: BillingResponse.ok);
  }

  @override
  Object? noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
