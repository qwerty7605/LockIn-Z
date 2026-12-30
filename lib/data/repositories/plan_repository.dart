import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../../domain/models/study_plan.dart';
import '../services/free_try_device.dart';
import '../services/plan_server.dart';
import '../services/shop.dart';
import 'settings_repository.dart';

export '../services/plan_server.dart' show PlanException, PlanProblem;
export '../services/shop.dart' show ShopOffer;

/// How what the user buys stands.
enum Buying {
  /// There's nothing to say about it.
  nothing,

  /// It counts once the shop has the money.
  waiting,

  /// It's paid, and the server is being told.
  settingUp,

  /// It's paid, but the server can't be told now. It's tried again.
  late,

  done,

  /// It couldn't be paid.
  failed,

  /// The server asked the shop, which doesn't know it.
  refused,

  /// It was a refill, and by then the plan was over.
  refillLost,
}

/// The user's plan for the study tools: what the server says of it, and what
/// the shop says was bought.
///
/// Plans count only once the server says so. Until then everyone uses the
/// study tools for free, and nothing here ever shows.
///
/// The app only shows what's left. The server counts it, and asks the shop
/// itself what was paid for, so an app that was tampered with gets nothing
/// more.
class PlanRepository extends ChangeNotifier {
  PlanRepository(
    this._settings, {
    PlanServer? server,
    this._shop = const NoShop(),
    this._device = const FreeTryDevice(),
    this._firstRetry = const Duration(seconds: 5),
    DateTime Function()? clock,
    math.Random? random,
  }) : _server = server ?? HttpPlanServer(),
       _clock = clock ?? DateTime.now,
       _random = random ?? math.Random.secure();

  final SettingsRepository _settings;
  final PlanServer _server;
  final Shop _shop;
  final FreeTryDevice _device;

  /// How long after the server couldn't be told of a purchase it's tried
  /// again. Then each time it takes 4 times as long, for [mostTries].
  final Duration _firstRetry;
  static const mostTries = 6;

  final DateTime Function() _clock;
  final math.Random _random;

  /// How long the app believes that plans are off.
  static const offFor = Duration(minutes: 10);

  PlansOverview _plans = const PlansOverview();

  /// The key to the user's plan. See [PlanServer].
  String? _pass;

  /// Stands for this device where the phone has no such thing.
  String? _madeUp;

  /// What's paid for and the server doesn't know of. Kept until it does, so
  /// nothing anyone paid for gets lost.
  List<ShopPurchase> _unsent = const [];

  Buying _buying = Buying.nothing;

  /// Whether the user is at buying something, so they're told what becomes of
  /// it. What was bought before is only set up again.
  bool _isBuying = false;

  DateTime? _askedAt;
  bool _lookedForPast = false;
  int _tries = 0;
  Timer? _retry;
  bool _isDisposed = false;

  /// How often [plans] changed other than by asking for all of it.
  int _changes = 0;

  StreamSubscription<ShopPurchase>? _purchases;

  /// What the settings have, to only write what changed.
  String? _kept;
  late final Future<void> _loaded = _load();
  Future<void> _sending = Future.value();

  /// Whether plans count, what there is, and what the user has, as the
  /// server last said.
  PlansOverview get plans => _plans;

  Buying get buying => _buying;

  /// What people call the shop.
  String get shopName => _shop.name;

  /// Whether the study tools can make something now, as far as the app knows.
  /// Who has no plan yet can start the free try, if there is one.
  bool get canMake =>
      !_plans.isOn ||
      (_plans.yours?.canMakeAt(_clock()) ?? _plans.trialPdfs > 0);

  DateTime get now => _clock();

  /// Goes on where the app was closed: what was paid for just before may not
  /// be set up yet.
  Future<void> start() async {
    await _loaded;
    if (_isDisposed || !_plans.isOn) return;
    _listen();
    await _sendAll();
  }

  /// Asks the server whether plans count, and what's left of the user's.
  /// While it can't be asked, what it said last stays.
  Future<void> refresh() async {
    await _loaded;
    if (_isDisposed || !_server.isSetUp) return;
    final askedAt = _askedAt;
    if (!_plans.isOn &&
        askedAt != null &&
        _clock().difference(askedAt).abs() < offFor) {
      return;
    }
    await _ask();
    if (_isDisposed || !_plans.isOn) return;
    _listen();
    await _sendAll();
    await _lookForPast();
  }

  Future<void> _ask() async {
    final before = _changes;
    final PlansOverview plans;
    try {
      plans = await _server.overview(pass: _pass);
    } on PlanException {
      return;
    }
    if (_isDisposed) return;
    _askedAt = _clock();
    // An answer that was made meanwhile says more exactly what's left.
    await _change(before == _changes ? plans : plans.withYours(_plans.yours));
  }

  /// What the user shows the server to use their plan; null if they have
  /// none. It's as good as a password.
  Future<String?> pass() async {
    await _loaded;
    return _pass;
  }

  /// Gets the user something to make with, once the server says they need it:
  /// what they paid for before, such as on another phone, or else the free
  /// try, if there is one. Returns whether they have something now. Throws [PlanException].
  Future<bool> getStarted() async {
    await _loaded;
    await _ask();
    if (!_plans.isOn) return false;
    _listen();
    await _sendAll();
    // Also if it was done before: the server may not know this device's pass
    // any more, once the same plan is used on many others.
    _lookedForPast = false;
    await _lookForPast();
    if (_plans.yours?.paid != null) return true;
    if (_plans.trialPdfs == 0) return false;
    await _take(await _server.startTrial(await _fingerprint()));
    return true;
  }

  /// Notes what the server says is left, with an answer or a refusal.
  Future<void> told(MyPlan? yours) async {
    if (yours == null || _isDisposed) return;
    _changes++;
    await _change(_plans.withYours(yours));
  }

  /// What the shop sells. Throws if it can't be asked now.
  Future<List<ShopOffer>> offers() => _shop.offers();

  /// Opens the shop's page to pay for [offer]. What becomes of it shows in
  /// [buying]. Throws if the page can't be opened.
  Future<void> buy(ShopOffer offer) async {
    _listen();
    _isBuying = true;
    _setBuying(Buying.nothing);
    await _shop.buy(offer, from: _plans.yours?.paid);
  }

  /// The user has seen what became of what they bought.
  void seen() {
    if (_buying case Buying.settingUp || Buying.late) return;
    _setBuying(Buying.nothing);
  }

  /// Looks for what the user paid for before, such as on another phone.
  /// Returns whether they have a plan now. Throws if the shop can't be asked,
  /// or a [PlanException] if the server can't.
  Future<bool> bringBack() async {
    await _loaded;
    await _add(await _shop.past());
    await _sendAll();
    if (_unsent.isNotEmpty) throw const PlanException(PlanProblem.offline);
    final yours = _plans.yours;
    return yours?.paid != null && !yours!.hasEnded;
  }

  /// Opens the shop's page where plans are ended, and the way to pay is
  /// changed.
  Future<void> manage() => _shop.manage();

  /// Tells the server now of what it couldn't be told before.
  Future<void> tryAgain() {
    _tries = 0;
    return _sendAll();
  }

  Future<void> _lookForPast() async {
    final yours = _plans.yours;
    final hasOne = yours?.paid != null && !yours!.hasEnded;
    if (hasOne || _lookedForPast || _isDisposed) return;
    _lookedForPast = true;
    try {
      await _add(await _shop.past());
    } on Object {
      // The user can still look for it themselves.
      return;
    }
    await _sendAll();
  }

  void _listen() => _purchases ??= _shop.purchases.listen(_onPurchase);

  Future<void> _onPurchase(ShopPurchase purchase) async {
    final state = purchase.state;
    if (state == PurchaseState.paid) {
      await _add([purchase]);
      return _sendAll();
    }
    _setBuying(switch (state) {
      PurchaseState.waiting => Buying.waiting,
      PurchaseState.failed => Buying.failed,
      _ => Buying.nothing,
    });
    _isBuying = false;
  }

  /// Keeps what's [paid] until the server knows of it, plans first: a refill
  /// needs one.
  Future<void> _add(List<ShopPurchase> paid) async {
    await _loaded;
    final known = {for (final purchase in _unsent) purchase.proof};
    final added = [
      for (final purchase in paid)
        if (purchase.state == PurchaseState.paid && known.add(purchase.proof))
          purchase,
    ];
    if (added.isEmpty) return;
    final all = [..._unsent, ...added];
    _unsent = [
      for (final purchase in all)
        if (!purchase.isRefill) purchase,
      for (final purchase in all)
        if (purchase.isRefill) purchase,
    ];
    await _keep();
  }

  /// Tells the server of all it doesn't know, one after the other.
  Future<void> _sendAll() {
    final done = _sending.then((_) => _send());
    _sending = done.catchError((_) {});
    return done;
  }

  Future<void> _send() async {
    _retry?.cancel();
    for (final purchase in [..._unsent]) {
      if (_isDisposed) return;
      if (_isBuying) _setBuying(Buying.settingUp);
      final GivenPlan? given;
      try {
        given = await _server.claim(
          shop: _shop.id,
          proof: purchase.proof,
          pass: _pass,
        );
      } on PlanException catch (error) {
        final becomes = switch (error.problem) {
          PlanProblem.notBought => Buying.refused,
          PlanProblem.noPlan => Buying.refillLost,
          _ => Buying.late,
        };
        if (becomes == Buying.late) {
          _setBuying(becomes);
          _sendLater();
          return;
        }
        await _drop(purchase, becomes);
        continue;
      }
      if (_isDisposed) return;
      if (given == null) {
        // The shop tells again once it has the money.
        await _drop(purchase, Buying.waiting);
        continue;
      }
      await _take(given);
      await _drop(purchase, Buying.done);
      try {
        await _shop.finish(purchase);
      } on Object {
        // It's told the next time it shows the purchase.
      }
    }
    _tries = 0;
  }

  void _sendLater() {
    if (_isDisposed || _tries >= mostTries) return;
    final wait = _firstRetry * math.pow(4, _tries).toInt();
    _tries++;
    _retry = Timer(wait, () => unawaited(_sendAll()));
  }

  /// Forgets [purchase], which the server knows all about now, and tells the
  /// user what it [becomes] if they're waiting for it.
  Future<void> _drop(ShopPurchase purchase, Buying becomes) async {
    _unsent = [
      for (final other in _unsent)
        if (other.proof != purchase.proof) other,
    ];
    if (_isBuying || _buying == Buying.late) _setBuying(becomes);
    _isBuying = false;
    await _keep();
  }

  Future<void> _take(GivenPlan given) async {
    if (_isDisposed) return;
    _pass = given.pass ?? _pass;
    _changes++;
    await _change(_plans.withYours(given.plan ?? _plans.yours));
  }

  Future<void> _change(PlansOverview plans) async {
    _plans = plans;
    if (!_isDisposed) notifyListeners();
    await _keep();
  }

  void _setBuying(Buying buying) {
    if (_buying == buying || _isDisposed) return;
    _buying = buying;
    notifyListeners();
  }

  /// What this device has its one free try with: always the same for it, and
  /// it says nothing else about it.
  Future<String> _fingerprint() async {
    final known = await _device.word();
    if (known != null && isSecretWord(known)) return known;
    if (_madeUp case final madeUp?) return madeUp;
    final madeUp = _madeUp = [
      for (var i = 0; i < 32; i++)
        _random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ].join();
    await _keep();
    return madeUp;
  }

  Future<void> _load() async {
    final kept = await _settings.studyPlan() ?? const {};
    String? secret(Object? value) =>
        value is String && isSecretWord(value) ? value : null;
    _pass = secret(kept['pass']);
    _madeUp = secret(kept['device']);
    _plans = PlansOverview.fromJson(kept['plans']);
    final unsent = kept['unsent'];
    _unsent = [
      for (final purchase in unsent is List<Object?> ? unsent : const [])
        if (purchase case {'proof': final String proof})
          ShopPurchase(
            PurchaseState.paid,
            proof: proof,
            isRefill: purchase['refill'] == true,
          ),
    ];
    _kept = jsonEncode(_toKeep());
    if (!_isDisposed && _plans.isOn) notifyListeners();
  }

  Map<String, Object?> _toKeep() => {
    'pass': _pass,
    'device': _madeUp,
    'plans': _plans.toJson(),
    'unsent': [
      for (final purchase in _unsent)
        {'proof': purchase.proof, 'refill': purchase.isRefill},
    ],
  };

  Future<void> _keep() async {
    final toKeep = _toKeep();
    final text = jsonEncode(toKeep);
    // Everything that watches the settings wakes up when they're written.
    if (_isDisposed || text == _kept) return;
    _kept = text;
    await _settings.setStudyPlan(toKeep);
  }

  @override
  void dispose() {
    _isDisposed = true;
    _retry?.cancel();
    unawaited(_purchases?.cancel());
    super.dispose();
  }
}
