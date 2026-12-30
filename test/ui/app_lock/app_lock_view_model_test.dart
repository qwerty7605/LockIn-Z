import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/settings_repository.dart';
import 'package:lockin_z/data/services/phone_lock.dart';
import 'package:lockin_z/domain/models/app_lock.dart';
import 'package:lockin_z/ui/app_lock/view_models/app_lock_view_model.dart';

import '../../helpers/phone_lock.dart';

void main() {
  late AppDatabase db;
  late SettingsRepository settings;
  late FakePhoneLock phone;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    settings = SettingsRepository(db);
    phone = FakePhoneLock();
  });

  tearDown(() => db.close());

  AppLockViewModel start([AppLock lock = const AppLock()]) {
    final viewModel = AppLockViewModel(
      settingsRepository: settings,
      phoneLock: phone,
      lock: lock,
    );
    addTearDown(viewModel.dispose);
    return viewModel;
  }

  const on = AppLock(isOn: true);

  test("an app that isn't locked asks for nothing", () async {
    final viewModel = start();
    expect(viewModel.isLocked, isFalse);
    await viewModel.cameInFront();
    await viewModel.shown();
    expect(phone.asked, isEmpty);
    expect(phone.settings, isEmpty);
    expect(phone.timesShown, 0);
  });

  test('a locked one starts locked, and asks once it is in front', () async {
    final viewModel = start(on);
    expect(viewModel.isLocked, isTrue);
    expect(phone.settings, [(on, true)]);
    expect(phone.asked, isEmpty);
    await viewModel.cameInFront();
    expect(phone.asked, ['Unlock LockIn Z']);
    expect(viewModel.isLocked, isFalse);
  });

  test("whoever cancels isn't asked again and again", () async {
    phone.answer = PhoneLockAnswer.cancelled;
    final viewModel = start(on);
    await viewModel.cameInFront();
    // The phone's question goes, which puts the app in front again.
    await viewModel.cameInFront();
    await viewModel.cameInFront();
    expect(phone.asked, hasLength(1));
    expect(viewModel.isLocked, isTrue);

    // The button asks, and so does coming back.
    await viewModel.unlock();
    expect(phone.asked, hasLength(2));
    phone.comeBack();
    await viewModel.cameInFront();
    expect(phone.asked, hasLength(3));
    phone.answer = PhoneLockAnswer.unlocked;
    await viewModel.unlock();
    expect(viewModel.isLocked, isFalse);
  });

  test('it asks one question at a time', () async {
    phone.waits = Completer();
    final viewModel = start(on);
    final first = viewModel.cameInFront();
    expect(viewModel.isAsking, isTrue);
    await viewModel.unlock();
    expect(phone.asked, hasLength(1));
    phone.waits!.complete(PhoneLockAnswer.unlocked);
    await first;
    expect(viewModel.isAsking, isFalse);
    expect(viewModel.isLocked, isFalse);
  });

  test('coming back too late locks it again', () async {
    final viewModel = start(on);
    await viewModel.cameInFront();
    phone.comeBack();
    expect(viewModel.isLocked, isTrue);
    await viewModel.cameInFront();
    expect(viewModel.isLocked, isFalse);
    expect(phone.asked, hasLength(2));
  });

  test("a phone that lost its lock doesn't keep the user out", () async {
    phone.answer = PhoneLockAnswer.noLock;
    final viewModel = start(on);
    await viewModel.cameInFront();
    expect(viewModel.isLocked, isFalse);
    expect(viewModel.takeOpenedWithoutLock(), isTrue);
    expect(viewModel.takeOpenedWithoutLock(), isFalse);
    // The lock is still on for when the phone has one again.
    expect(viewModel.lock, on);
    // And it can be turned off.
    expect(await viewModel.setOn(false), PhoneLockAnswer.unlocked);
    expect(await settings.appLock(), const AppLock());
  });

  test("a phone that can't ask keeps it locked, with a way to try "
      'again', () async {
    final reported = <Object>[];
    final before = FlutterError.onError;
    FlutterError.onError = (details) => reported.add(details.exception);
    addTearDown(() => FlutterError.onError = before);
    phone.fails = true;
    final viewModel = start(on);
    await viewModel.cameInFront();
    expect(reported, hasLength(1));
    expect(viewModel.isLocked, isTrue);
    expect(viewModel.isAsking, isFalse);
    phone.fails = false;
    await viewModel.unlock();
    expect(viewModel.isLocked, isFalse);
  });

  group('the user', () {
    test('turns it on once they showed they can open it', () async {
      final viewModel = start();
      phone.answer = PhoneLockAnswer.cancelled;
      expect(await viewModel.setOn(true), PhoneLockAnswer.cancelled);
      expect(viewModel.lock.isOn, isFalse);
      phone.answer = PhoneLockAnswer.noLock;
      expect(await viewModel.setOn(true), PhoneLockAnswer.noLock);
      expect(viewModel.lock.isOn, isFalse);
      expect(await settings.appLock(), const AppLock());
      expect(phone.settings, isEmpty);

      phone.answer = PhoneLockAnswer.unlocked;
      expect(await viewModel.setOn(true), PhoneLockAnswer.unlocked);
      expect(viewModel.lock, on);
      expect(await settings.appLock(), on);
      // It's them who's using it now, so it doesn't lock yet.
      expect(phone.settings, [(on, false)]);
      expect(viewModel.isLocked, isFalse);
    });

    test('is asked before it locks less', () async {
      final viewModel = start(on);
      await viewModel.unlock();
      phone
        ..asked.clear()
        ..answer = PhoneLockAnswer.cancelled;
      await viewModel.setOn(false);
      await viewModel.setAfter(const Duration(minutes: 30));
      expect(phone.asked, hasLength(2));
      expect(viewModel.lock, on);
      expect(await settings.appLock(), const AppLock());

      // Not before it locks more.
      phone.asked.clear();
      await viewModel.setAfter(Duration.zero);
      await viewModel.setHidesNotes(false);
      expect(phone.asked, isEmpty);
      const changed = AppLock(
        isOn: true,
        after: Duration.zero,
        hidesNotes: false,
      );
      expect(viewModel.lock, changed);
      expect(await settings.appLock(), changed);
      expect(phone.settings.last, (changed, false));

      phone.answer = PhoneLockAnswer.unlocked;
      await viewModel.setAfter(const Duration(minutes: 5));
      expect(viewModel.lock.after, const Duration(minutes: 5));
      await viewModel.setOn(false);
      expect((await settings.appLock()).isOn, isFalse);
    });
  });

  test("a phone that can't be locked with never is", () async {
    phone = FakePhoneLock(isSupported: false);
    final viewModel = start(on);
    expect(viewModel.isLocked, isFalse);
    expect(phone.settings, isEmpty);
  });
}
