import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/app.dart';
import 'package:lockin_z/config/dependencies.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/image_repository.dart';
import 'package:lockin_z/data/repositories/plans_preview.dart';
import 'package:lockin_z/data/repositories/problem_repository.dart';
import 'package:lockin_z/data/repositories/recording_repository.dart';
import 'package:lockin_z/data/repositories/settings_repository.dart';
import 'package:lockin_z/data/services/open_ai.dart';
import 'package:lockin_z/data/services/plan_server.dart';
import 'package:lockin_z/ui/menu/app_part.dart';
import 'package:lockin_z/ui/menu/widgets/app_menu.dart';
import 'package:lockin_z/ui/menu/widgets/side_menu.dart';
import 'package:lockin_z/ui/settings/widgets/settings_screen.dart';
import 'package:provider/provider.dart';

import 'drive.dart';
import 'fonts.dart';
import 'images.dart';
import 'opened_files.dart';
import 'pdf.dart';
import 'phone_keyboard.dart';
import 'phone_lock.dart';
import 'phone_region.dart';
import 'photos.dart';
import 'problems.dart';
import 'recording.dart';
import 'reminders.dart';
import 'study_sounds.dart';

/// Shows the app as it is once it has started, with nothing real behind it.
Future<void> pumpApp(
  WidgetTester tester,
  AppDatabase db, {
  FakeGoogleAccount? googleAccount,
  FakeStudySoundPlayer? studySoundPlayer,
  FakePhotoPicker? photoPicker,
  FakePhotoStraightener? photoStraightener,
  MemoryScanStore? scanStore,
  FakeOpenedFiles? openedFiles,
  RecordingRepository? recordings,
  ImageRepository? images,
  MemoryImageStore? covers,
  FakePhoneLock? phoneLock,
  FakePhoneKeyboard? phoneKeyboard,
  FakeReminders? reminders,
  ProblemRepository? problems,
  OpenAi? openAi,
  PlanServer? planServer,
  PlansPreview? plansPreview,
  bool showAiCosts = false,
  bool isFirstTime = false,
}) async {
  final settings = SettingsRepository(db);
  final lock = await settings.appLock();
  if (!isFirstTime) await settings.setAskedForPermissions();
  // As on a phone, where the app is in front once it shows.
  if (phoneLock != null) {
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
  }
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ...appProviders(
          db,
          problems: problems ?? someProblems(db),
          pdfStore: MemoryPdfStore(),
          recordingStore: MemoryRecordingStore(),
          imageStore: MemoryImageStore(),
          coverStore: covers ?? MemoryImageStore(),
          schedulePhotoStore: MemoryImageStore(),
          fontStore: MemoryFontStore(),
          soundStore: MemorySoundStore(),
          pictureDecoder: FakePictureDecoder(),
          googleAccount: googleAccount,
          reminders: reminders ?? FakeReminders(),
          studySoundPlayer: studySoundPlayer ?? FakeStudySoundPlayer(),
          photoPicker: photoPicker ?? FakePhotoPicker(),
          photoStraightener: photoStraightener ?? FakePhotoStraightener(),
          scanStore: scanStore ?? MemoryScanStore(),
          openedFiles: openedFiles ?? FakeOpenedFiles(),
          phoneRegion: const FakePhoneRegion(),
          openAi: openAi,
          planServer: planServer,
          plansPreview: plansPreview,
          showAiCosts: showAiCosts,
        ),
        if (recordings != null) Provider.value(value: recordings),
        if (images != null) Provider.value(value: images),
      ],
      child: LockInZApp(
        lock: lock,
        phoneLock: phoneLock ?? FakePhoneLock(),
        phoneKeyboard: phoneKeyboard ?? FakePhoneKeyboard(),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

/// Opens the part of the app called [name] from the ☰ menu of the home screen,
/// or from the menu that a tablet has at its side.
Future<void> openPart(WidgetTester tester, String name) async {
  final part = AppPart.values.singleWhere((part) => part.label == name);
  if (find.byType(SideMenu).evaluate().isNotEmpty) {
    await tester.tap(inSideMenu(part));
    await tester.pumpAndSettle();
    return;
  }
  await tester.tap(find.byTooltip('Menu'));
  await tester.pumpAndSettle();
  await _tapRow(tester, find.byType(AppMenu), name);
}

/// [part] in the menu that a tablet has at its side.
Finder inSideMenu(AppPart part) => find.descendant(
  of: find.byType(SideMenu),
  matching: find.text(part.shortLabel),
);

/// Opens [name] from Settings, starting from the home screen.
Future<void> openSetting(WidgetTester tester, String name) async {
  await openPart(tester, 'Settings');
  await _tapRow(tester, find.byType(SettingsScreen), name);
}

/// Taps the row called [name] in [list], scrolled to first.
Future<void> _tapRow(WidgetTester tester, Finder list, String name) async {
  final row = find.descendant(of: list, matching: find.text(name));
  await tester.scrollUntilVisible(
    row,
    100,
    scrollable: find.descendant(of: list, matching: find.byType(Scrollable)),
  );
  await tester.pumpAndSettle();
  await tester.tap(row);
  await tester.pumpAndSettle();
}
