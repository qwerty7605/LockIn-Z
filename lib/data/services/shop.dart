import '../../domain/models/study_plan.dart';

/// Something a [Shop] sells.
class ShopOffer {
  const ShopOffer({
    required this.id,
    required this.plan,
    required this.price,
    required this.amount,
  });

  /// What the shop calls it.
  final String id;

  /// The plan it is; null for a refill of the plan the user has.
  final PaidPlan? plan;

  /// What it costs, in the shop's own words and the user's own money, such as
  /// "₱50.00". Each time it's paid, for a plan.
  final String price;

  /// [price] in numbers, to compare with the others.
  final double amount;
}

/// How a purchase stands.
enum PurchaseState {
  /// It's paid, now or some time ago.
  paid,

  /// The shop waits for the money, such as when it's paid in a store later.
  waiting,

  /// The user changed their mind.
  cancelled,

  /// It couldn't be paid.
  failed,
}

/// What a [Shop] says about something the user buys, or bought before.
class ShopPurchase {
  const ShopPurchase(this.state, {this.proof = '', this.isRefill = false});

  final PurchaseState state;

  /// What the server asks the shop about it with. Only for what's
  /// [PurchaseState.paid].
  final String proof;

  final bool isRefill;
}

/// Where plans are bought. The app only passes on what the shop says: whether
/// a purchase counts is for the server to find out (see
/// `server/ai/src/shops.js`).
///
/// On Android that's `GooglePlay`, and elsewhere [NoShop] for now.
abstract interface class Shop {
  /// What the server calls it.
  String get id;

  /// What people call it.
  String get name;

  /// What it sells; empty if it can't sell anything on this device. Throws if
  /// it can't be asked now.
  Future<List<ShopOffer>> offers();

  /// Opens the shop's own page to pay for [offer]. A plan takes the place of
  /// the one bought here before, if any, which is [from] as far as the server
  /// knows: at once if [startsAtOnce], otherwise
  /// when that ends. What comes of it is told by [purchases]. Throws if the
  /// page can't be opened.
  Future<void> buy(ShopOffer offer, {PaidPlan? from});

  /// What becomes of what's bought, also when it's paid for much later.
  Stream<ShopPurchase> get purchases;

  /// What the user bought before and still counts, such as on another phone.
  /// Throws if the shop can't be asked now.
  Future<List<ShopPurchase>> past();

  /// Tells the shop that [purchase] arrived. It gives the money back for
  /// what never does.
  Future<void> finish(ShopPurchase purchase);

  /// Opens the shop's page where plans are ended, and the way to pay is
  /// changed.
  Future<void> manage();
}

/// No shop at all.
class NoShop implements Shop {
  const NoShop();

  @override
  String get id => 'none';

  @override
  String get name => 'Google Play';

  @override
  Future<List<ShopOffer>> offers() async => const [];

  @override
  Future<void> buy(ShopOffer offer, {PaidPlan? from}) =>
      throw UnsupportedError('No shop');

  @override
  Stream<ShopPurchase> get purchases => const Stream.empty();

  @override
  Future<List<ShopPurchase>> past() async => const [];

  @override
  Future<void> finish(ShopPurchase purchase) async {}

  @override
  Future<void> manage() async {}
}
