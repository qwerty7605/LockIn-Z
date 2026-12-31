import 'dart:ui';

import 'package:drift/native.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/notebook_repository.dart';
import 'package:lockin_z/data/repositories/settings_repository.dart';
import 'package:lockin_z/data/services/phone_lock.dart';
import 'package:lockin_z/domain/models/app_lock.dart';
import 'package:lockin_z/ui/app_lock/widgets/app_lock_gate.dart';
import 'package:lockin_z/ui/menu/app_part.dart';
import 'package:lockin_z/ui/menu/widgets/side_menu.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/app.dart';
import '../helpers/database.dart';
import '../helpers/phone_keyboard.dart';
import '../helpers/phone_lock.dart';

/// Someone has the user's phone in their hands, unlocked, and tries to get
/// into the app, or something out of it.
void main() {
  const secret = 'Secret plans';
  late FakePhoneLock phone;

  setUp(() => phone = FakePhoneLock(answer: PhoneLockAnswer.cancelled));

  Future<void> keep(AppDatabase db) async {
    await NotebookRepository(db).createNotebook(secret);
    await SettingsRepository(db).setAppLock(const AppLock(isOn: true));
  }

  /// All that a screen reader would say.
  List<String> readAloud(WidgetTester tester) {
    final said = <String>[];
    void read(SemanticsNode node) {
      final data = node.getSemanticsData();
      said.addAll([
        for (final words in [data.label, data.value, data.hint, data.tooltip])
          if (words.isNotEmpty) words,
      ]);
      node.visitChildren((child) {
        read(child);
        return true;
      });
    }

    read(
      tester
          .binding
          .renderViews
          .first
          .owner!
          .semanticsOwner!
          .rootSemanticsNode!,
    );
    return said;
  }

  /// Lets half a second pass. A cursor that blinks never settles.
  Future<void> wait(WidgetTester tester) async {
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> lockAgain(WidgetTester tester) async {
    phone.comeBack();
    await wait(tester);
  }

  testWidgetsWithDatabase('nothing of theirs shows, not even at the start', (
    tester,
    db,
  ) async {
    await keep(db);
    final semantics = tester.ensureSemantics();
    final seen = <String>{};
    final handle = tester.binding.addPersistentFrameCallback;
    handle((_) {
      for (final element in find.byType(RichText).evaluate()) {
        seen.add((element.widget as RichText).text.toPlainText());
      }
    });
    await pumpApp(tester, db, phoneLock: phone);
    expect(find.text(secret), findsNothing);
    expect(seen, isNot(contains(secret)));
    expect(readAloud(tester), [
      'LockIn Z is locked',
      'It opens the way you unlock your tablet.',
      'Unlock',
    ]);
    semantics.dispose();
  });

  testWidgetsWithDatabase('touches, keys and Back stay on the lock', (
    tester,
    db,
  ) async {
    await keep(db);
    phone.answer = PhoneLockAnswer.unlocked;
    final keyboard = FakePhoneKeyboard();
    await pumpApp(tester, db, phoneLock: phone, phoneKeyboard: keyboard);
    // Where the search field has the keyboard.
    await tester.tap(find.byTooltip('Search'));
    await wait(tester);
    await tester.enterText(find.byType(EditableText), 'a');
    await wait(tester);
    expect(tester.testTextInput.hasAnyClients, isTrue);
    // After this, a finger there would bring up all its keys.
    await tester.tap(find.byType(TextField), kind: PointerDeviceKind.stylus);
    await wait(tester);

    phone.answer = PhoneLockAnswer.cancelled;
    await lockAgain(tester);
    expect(tester.testTextInput.hasAnyClients, isFalse);
    final size = tester.view.physicalSize / tester.view.devicePixelRatio;
    for (var x = 20.0; x < size.width; x += 60) {
      for (var y = 20.0; y < size.height; y += 60) {
        await tester.tapAt(Offset(x, y));
        await tester.longPressAt(Offset(x, y));
      }
    }
    for (final key in [
      LogicalKeyboardKey.escape,
      LogicalKeyboardKey.tab,
      LogicalKeyboardKey.keyA,
      LogicalKeyboardKey.backspace,
      LogicalKeyboardKey.arrowDown,
    ]) {
      await tester.sendKeyEvent(key);
    }
    expect(keyboard.timesStarted, 0);
    expect(await tester.binding.handlePopRoute(), isTrue);
    expect(phone.timesLeft, 1);
    await wait(tester);
    expect(find.text('LockIn Z is locked'), findsOneWidget);

    // All is as it was: still searching for the same.
    phone.answer = PhoneLockAnswer.unlocked;
    await tester.tap(find.text('Unlock'));
    await wait(tester);
    expect(find.widgetWithText(TextField, 'a'), findsOneWidget);
    expect(await tester.binding.handlePopRoute(), isTrue);
    await wait(tester);
    expect(phone.timesLeft, 1);
  });

  testWidgetsWithDatabase('the menu at the side of a tablet opens nothing '
      'under the lock', (tester, db) async {
    await keep(db);
    phone.answer = PhoneLockAnswer.unlocked;
    await pumpApp(tester, db, phoneLock: phone);
    final places = [
      for (final part in AppPart.values) tester.getCenter(inSideMenu(part)),
    ];

    phone.answer = PhoneLockAnswer.cancelled;
    await lockAgain(tester);
    expect(find.byType(SideMenu), findsNothing);
    for (final place in places) {
      await tester.tapAt(place);
      await wait(tester);
    }
    expect(find.text('LockIn Z is locked'), findsOneWidget);

    phone.answer = PhoneLockAnswer.unlocked;
    await tester.tap(find.text('Unlock'));
    await wait(tester);
    expect(
      tester.widget<SideMenu>(find.byType(SideMenu)).here,
      AppPart.notebooks,
    );
    expect(find.text('Study timer'), findsNothing);
    expect(find.byTooltip('Close the calculator'), findsNothing);
  });

  testWidgetsWithDatabase('messages of the app stay under the lock', (
    tester,
    db,
  ) async {
    await keep(db);
    phone.answer = PhoneLockAnswer.unlocked;
    await pumpApp(tester, db, phoneLock: phone);
    final messages = ScaffoldMessenger.of(
      tester.element(find.byType(AppLockGate)),
    );
    phone.answer = PhoneLockAnswer.cancelled;
    await lockAgain(tester);
    messages.showSnackBar(const SnackBar(content: Text('$secret is saved')));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.textContaining(secret), findsNothing);
    // It has gone by itself when the test ends.
    await tester.pumpAndSettle(const Duration(seconds: 5));
  });

  testWidgetsWithDatabase('a sheet or question that was open is covered too', (
    tester,
    db,
  ) async {
    await keep(db);
    phone.answer = PhoneLockAnswer.unlocked;
    await pumpApp(tester, db, phoneLock: phone);
    await tester.tap(find.byTooltip('More options').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Rename'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    phone.answer = PhoneLockAnswer.cancelled;
    await lockAgain(tester);
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.textContaining(secret), findsNothing);
  });

  testWidgetsWithDatabase('the calculator that floats over the app is locked '
      'with it', (tester, db) async {
    await keep(db);
    phone.answer = PhoneLockAnswer.unlocked;
    await pumpApp(tester, db, phoneLock: phone);
    await openPart(tester, 'Calculator');
    for (final key in ['8', '×', '9']) {
      await tester.tap(find.text(key));
      await wait(tester);
    }
    expect(find.text('= 72'), findsOneWidget);

    phone.answer = PhoneLockAnswer.cancelled;
    await lockAgain(tester);
    expect(find.text('= 72'), findsNothing);
    // Back leaves the app, and closes nothing under the lock.
    expect(await tester.binding.handlePopRoute(), isTrue);
    expect(phone.timesLeft, 1);
    phone.answer = PhoneLockAnswer.unlocked;
    await tester.tap(find.text('Unlock'));
    await wait(tester);
    expect(find.text('= 72'), findsOneWidget);
  });

  test("a backup doesn't say how the app is locked, and none can take the "
      'lock off', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final settings = SettingsRepository(db);
    const lock = AppLock(isOn: true, after: Duration(minutes: 5));
    await settings.setAppLock(lock);
    final backup = await settings.userSettings();
    expect(backup.keys, isNot(contains('app_lock')));
    await settings.restoreUserSettings({
      ...backup,
      'app_lock': const AppLock().toJson(),
    });
    expect(await settings.appLock(), lock);
  });
}
