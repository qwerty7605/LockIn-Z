import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/plan_repository.dart';
import 'package:lockin_z/data/repositories/plans_preview.dart';
import 'package:lockin_z/data/repositories/settings_repository.dart';
import 'package:lockin_z/data/services/open_ai.dart';
import 'package:lockin_z/data/services/phone_folder.dart';
import 'package:lockin_z/data/services/pretend_plans.dart';
import 'package:lockin_z/data/services/shop.dart';
import 'package:lockin_z/domain/models/study_plan.dart';

import '../../helpers/plans.dart';

void main() {
  late AppDatabase db;
  late SettingsRepository settings;
  late PlansPreview preview;
  late PlanRepository plans;

  /// As after the app starts.
  Future<void> open() async {
    preview = PlansPreview(settings);
    await preview.load();
    plans = PlanRepository(
      settings,
      server: preview.server,
      shop: preview.shop,
      device: FakeFreeTryDevice(),
      clock: preview.now,
    );
    await plans.start();
    await plans.refresh();
  }

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    settings = SettingsRepository(db);
    await open();
  });
  tearDown(() async {
    plans.dispose();
    preview.dispose();
    await db.close();
  });

  Future<void> buy(PaidPlan plan) async {
    final offers = await plans.offers();
    await plans.buy(offers.singleWhere((offer) => offer.plan == plan));
    preview.shop.answer(PurchaseState.paid);
    await TryPlans.settled();
  }

  test('a plan bought in it is still there the next time', () async {
    await buy(plusYearly);
    preview
      ..use(20)
      ..skipMonth()
      ..use(3);
    final day = preview.now();
    await TryPlans.settled();
    plans.dispose();
    preview.dispose();

    await open();
    expect(plans.plans.yours!.paid, plusYearly);
    expect(plans.plans.yours!.left, 47);
    expect(preview.now().difference(day).inMinutes.abs(), lessThan(2));
  });

  test('a month later there are new PDFs', () async {
    await buy(basicMonthly);
    preview.use(20);
    await plans.refresh();
    expect(plans.canMake, isFalse);

    preview.skipMonth();
    await plans.refresh();
    expect(plans.canMake, isTrue);
    expect(plans.plans.yours!.left, 15);
  });

  test('a plan ended in a later month lasts until that is over', () async {
    await buy(basicMonthly);
    final bought = preview.now();
    preview.skipMonth();
    await plans.refresh();
    preview.shop.setGoesOn(false);
    await TryPlans.settled();
    var yours = plans.plans.yours!;
    expect(yours.hasEnded, isFalse);
    expect(yours.renews, isFalse);
    expect(yours.until!.difference(bought).inDays, inInclusiveRange(58, 63));
    expect(plans.canMake, isTrue);

    preview
      ..skipMonth()
      ..skipMonth();
    await plans.refresh();
    yours = plans.plans.yours!;
    expect(yours.hasEnded, isTrue);
    expect(yours.until!.difference(bought).inDays, inInclusiveRange(58, 63));
  });

  test('ending a plan that changed ends what it changed to', () async {
    await buy(plusMonthly);
    await buy(basicMonthly);
    expect(plans.plans.yours!.next, basicMonthly);
    preview.skipMonth();
    await plans.refresh();
    expect(plans.plans.yours!.paid, basicMonthly);

    preview.shop.setGoesOn(false);
    await TryPlans.settled();
    expect(plans.plans.yours!.paid, basicMonthly);
    expect(plans.plans.yours!.hasEnded, isFalse);
  });

  test('nothing can be made before a plan is bought', () async {
    expect(plans.plans.trialPdfs, 0);
    expect(plans.canMake, isFalse);
    expect(await plans.getStarted(), isFalse);
    expect(plans.plans.yours, isNull);
    await buy(basicMonthly);
    expect(plans.canMake, isTrue);
  });

  test('a free try kept by an earlier preview is over', () async {
    final before = PretendPlanServer(trialPdfs: 5);
    final (:plan, :pass) = await before.startTrial('ab' * 32);
    expect(plan!.isTrial, isTrue);
    preview.server.restore(before.toJson());
    expect((await preview.server.overview(pass: pass)).yours, isNull);
    expect(preview.server.refusal(pass), AiProblem.needsPlan);
  });

  test('starting over forgets what was bought', () async {
    await buy(basicMonthly);
    preview.skipMonth();

    preview.startOver();
    await plans.refresh();
    expect(plans.plans.yours, isNull);
    expect(plans.canMake, isFalse);
    expect(preview.now().difference(DateTime.now()).inMinutes, 0);
  });

  test('a preview keeps apart from the real app on the same phone', () {
    // These are fixed when an app is built, so a test can't run them both
    // ways.
    String source(String path) => File(path).readAsStringSync();
    const own = "isPlansPreview ? 'LockIn Z Preview' : 'LockIn Z'";
    expect(PhoneFolder.name, 'LockIn Z');
    expect(source('lib/data/services/phone_folder.dart'), contains(own));
    expect(source('lib/data/services/picture_gallery.dart'), contains(own));
    expect(
      source('android/app/build.gradle.kts'),
      contains('applicationIdSuffix = ".preview"'),
    );
  });
}
