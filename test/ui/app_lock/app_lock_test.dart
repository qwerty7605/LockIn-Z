import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/notebook_repository.dart';
import 'package:lockin_z/data/repositories/settings_repository.dart';
import 'package:lockin_z/data/services/phone_lock.dart';
import 'package:lockin_z/domain/models/app_lock.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/app.dart';
import '../../helpers/database.dart';
import '../../helpers/phone_lock.dart';

/// The user goes to another app, and back.
Future<void> leaveAndComeBack(WidgetTester tester) async {
  const away = [
    AppLifecycleState.inactive,
    AppLifecycleState.hidden,
    AppLifecycleState.paused,
    AppLifecycleState.hidden,
    AppLifecycleState.inactive,
    AppLifecycleState.resumed,
  ];
  away.forEach(tester.binding.handleAppLifecycleStateChanged);
  await tester.pumpAndSettle();
}

void main() {
  final locked = find.text('LockIn Z is locked');
  final notes = find.text('My notes');

  Future<void> keep(AppDatabase db, AppLock lock) async {
    await NotebookRepository(db).createNotebook('My notes');
    await SettingsRepository(db).setAppLock(lock);
  }

  testWidgetsWithDatabase('the app opens once the user showed it is them', (
    tester,
    db,
  ) async {
    await keep(db, const AppLock(isOn: true));
    final phone = FakePhoneLock()..waits = Completer();
    await pumpApp(tester, db, phoneLock: phone);
    expect(phone.asked, ['Unlock LockIn Z']);
    expect(locked, findsOneWidget);
    expect(notes, findsNothing);

    phone.waits!.complete(PhoneLockAnswer.unlocked);
    await tester.pumpAndSettle();
    expect(locked, findsNothing);
    expect(notes, findsOneWidget);
  });

  testWidgetsWithDatabase('the button asks again after a cancel', (
    tester,
    db,
  ) async {
    await keep(db, const AppLock(isOn: true));
    final phone = FakePhoneLock(answer: PhoneLockAnswer.cancelled);
    await pumpApp(tester, db, phoneLock: phone);
    expect(phone.asked, hasLength(1));
    expect(locked, findsOneWidget);
    phone.answer = PhoneLockAnswer.unlocked;
    await tester.tap(find.text('Unlock'));
    await tester.pumpAndSettle();
    expect(notes, findsOneWidget);
  });

  testWidgetsWithDatabase('the user finds the app as they left it', (
    tester,
    db,
  ) async {
    await keep(db, const AppLock(isOn: true));
    final phone = FakePhoneLock();
    await pumpApp(tester, db, phoneLock: phone);
    await tester.tap(find.byTooltip('Menu'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Recently deleted'));
    await tester.pumpAndSettle();
    final title = find.widgetWithText(AppBar, 'Recently deleted');
    expect(title, findsOneWidget);

    // Back within the time.
    await leaveAndComeBack(tester);
    expect(title, findsOneWidget);
    expect(phone.asked, hasLength(1));

    // Back after it.
    phone
      ..answer = PhoneLockAnswer.cancelled
      ..comeBack();
    await leaveAndComeBack(tester);
    expect(locked, findsOneWidget);
    expect(title, findsNothing);
    expect(phone.asked, hasLength(2));
    // The phone uncovers the screen only now.
    expect(phone.timesShown, greaterThan(0));

    phone.answer = PhoneLockAnswer.unlocked;
    await tester.tap(find.text('Unlock'));
    await tester.pumpAndSettle();
    expect(title, findsOneWidget);
  });

  testWidgetsWithDatabase("it says so when the phone can't lock it anymore", (
    tester,
    db,
  ) async {
    await keep(db, const AppLock(isOn: true));
    final phone = FakePhoneLock(answer: PhoneLockAnswer.noLock);
    await pumpApp(tester, db, phoneLock: phone);
    expect(notes, findsOneWidget);
    expect(find.textContaining('has no screen lock anymore'), findsOneWidget);
  });

  testWidgetsWithDatabase('the menu turns it on, and says when it locks', (
    tester,
    db,
  ) async {
    final phone = FakePhoneLock();
    await pumpApp(tester, db, phoneLock: phone);
    final settings = SettingsRepository(db);
    final menu = find.byTooltip('Menu');
    final onOff = find.widgetWithText(SwitchListTile, 'Lock LockIn Z');
    await tester.tap(menu);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('App lock'), 100);
    await tester.pumpAndSettle();
    await tester.tap(find.text('App lock'));
    await tester.pumpAndSettle();
    expect(find.text('After 1 minute'), findsNothing);

    await tester.tap(onOff);
    await tester.pumpAndSettle();
    expect(find.textContaining('has no screen lock'), findsNothing);
    expect(
      tester
          .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'After 1 minute'))
          .selected,
      isTrue,
    );
    await tester.tap(find.text('Right away'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Hide my notes in recent apps'));
    await tester.tap(find.text('Hide my notes in recent apps'));
    await tester.pumpAndSettle();
    expect(
      await settings.appLock(),
      const AppLock(isOn: true, after: Duration.zero, hidesNotes: false),
    );
  });

  testWidgetsWithDatabase('a phone without a lock of its own gets one '
      'first', (tester, db) async {
    final phone = FakePhoneLock(answer: PhoneLockAnswer.noLock);
    await pumpApp(tester, db, phoneLock: phone);
    await tester.tap(find.byTooltip('Menu'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('App lock'), 100);
    await tester.pumpAndSettle();
    await tester.tap(find.text('App lock'));
    await tester.pumpAndSettle();
    final onOff = find.widgetWithText(SwitchListTile, 'Lock LockIn Z');
    SwitchListTile asShown() => tester.widget(onOff);
    expect(find.textContaining('has no screen lock yet'), findsOneWidget);
    expect(asShown().onChanged, isNull);
    await tester.tap(find.text('Set a screen lock'));
    expect(phone.timesSettings, 1);

    // They set one, and come back.
    phone.answer = PhoneLockAnswer.unlocked;
    await leaveAndComeBack(tester);
    expect(find.textContaining('has no screen lock'), findsNothing);
    await tester.tap(onOff);
    await tester.pumpAndSettle();
    expect(asShown().value, isTrue);

    // And took it away later: the lock can only be turned off then.
    phone.answer = PhoneLockAnswer.noLock;
    await leaveAndComeBack(tester);
    expect(find.textContaining('opens without asking'), findsOneWidget);
    await tester.tap(onOff);
    await tester.pumpAndSettle();
    expect(asShown().value, isFalse);
    expect(asShown().onChanged, isNull);
    expect((await SettingsRepository(db).appLock()).isOn, isFalse);
  });

  testWidgetsWithDatabase("isn't offered where the app can't be locked", (
    tester,
    db,
  ) async {
    await pumpApp(tester, db, phoneLock: FakePhoneLock(isSupported: false));
    await tester.tap(find.byTooltip('Menu'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('AI usage'), 100);
    expect(find.text('App lock'), findsNothing);
  });
}
