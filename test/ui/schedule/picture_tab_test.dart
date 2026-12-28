import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/planner_repository.dart';
import 'package:lockin_z/data/repositories/reminder_repository.dart';
import 'package:lockin_z/data/repositories/schedule_photo_repository.dart';
import 'package:lockin_z/data/repositories/schedule_repository.dart';
import 'package:lockin_z/data/services/picture_bytes.dart';
import 'package:lockin_z/data/services/picture_gallery.dart';
import 'package:lockin_z/data/services/wallpapers.dart';
import 'package:lockin_z/domain/models/class_schedule.dart';
import 'package:lockin_z/domain/models/picture_place.dart';
import 'package:lockin_z/domain/models/schedule_designs.dart';
import 'package:lockin_z/domain/models/schedule_font.dart';
import 'package:lockin_z/ui/core/color_choice.dart';
import 'package:lockin_z/ui/crop/widgets/place_screen.dart';
import 'package:lockin_z/ui/schedule/view_models/schedule_view_model.dart';
import 'package:lockin_z/ui/schedule/widgets/options/design_options.dart';
import 'package:lockin_z/ui/schedule/widgets/options/option_widgets.dart';
import 'package:lockin_z/ui/schedule/widgets/options/word_options.dart';
import 'package:lockin_z/ui/schedule/widgets/picture_tab.dart';
import 'package:lockin_z/ui/schedule/widgets/schedule_picture.dart';
import 'package:lockin_z/ui/schedule/widgets/schedule_screen.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:share_plus_platform_interface/share_plus_platform_interface.dart';

import '../../helpers/alarms.dart';
import '../../helpers/database.dart';
import '../../helpers/fonts.dart';
import '../../helpers/images.dart';
import '../../helpers/photos.dart';
import '../../helpers/reminders.dart';
import '../../helpers/schedules.dart';
import '../../helpers/wallpapers.dart';

/// Stands in for the phone's gallery.
class _FakeGallery implements PictureGallery {
  final saved = <Uint8List>[];
  GalleryProblem? problem;

  @override
  Future<void> savePng(Uint8List bytes, {required String name}) async {
    if (problem case final problem?) throw GalleryException(problem);
    saved.add(bytes);
  }
}

/// Stands in for the system's share sheet.
class _FakeShare extends SharePlatform {
  final shared = <ShareParams>[];

  @override
  Future<ShareResult> share(ShareParams params) async {
    shared.add(params);
    return const ShareResult('', ShareResultStatus.success);
  }
}

// The share plugin takes its platform once, so every test shares one.
final _share = _FakeShare();

const _phone = Size(420, 900);
const _tablet = Size(1280, 800);

/// The schedule maker at its picture, with a week of classes in it.
class _PictureScreen {
  _PictureScreen(this.tester, this.db);

  final WidgetTester tester;
  final AppDatabase db;
  final gallery = _FakeGallery();
  final wallpapers = FakeWallpapers((720, 1560), 1.1);
  final picker = FakePhotoPicker();
  late final schedules = ScheduleRepository(db);

  ScheduleViewModel get viewModel =>
      tester.element(find.byType(PictureTab)).read<ScheduleViewModel>();

  ScheduleLook get look => viewModel.schedule!.look;

  Future<void> open({
    Size size = _phone,
    double letters = 1,
    FakeViewPadding bars = FakeViewPadding.zero,
    ScheduleLook look = const ScheduleLook(),
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1
      ..padding = bars
      ..viewPadding = bars;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.textScaleFactorTestValue = letters;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.runAsync(
      () => schedules.save(sampleSchedule.copyWith(look: look)),
    );
    await tester.pumpWidget(
      Provider(
        create: (_) =>
            ReminderRepository(FakeReminders(), alarms: FakeAlarms()),
        child: MaterialApp(
          home: ChangeNotifierProvider(
            create: (context) => ScheduleViewModel(
              scheduleRepository: schedules,
              plannerRepository: PlannerRepository(db),
              reminderRepository: context.read(),
              photoRepository: SchedulePhotoRepository(MemoryImageStore()),
              photoPicker: picker,
              pictureDecoder: FakePictureDecoder(),
              gallery: gallery,
              wallpapers: wallpapers,
              random: Random(1),
            ),
            child: const ScheduleScreen(),
          ),
        ),
      ),
    );
    await waitFor(
      find.byWidgetPredicate((each) => each is TabBar || each is PictureTab),
    );
    if (find.byType(TabBar).evaluate().isNotEmpty) await tap('Picture');
  }

  /// Closes it, so another can be opened.
  Future<void> close() async {
    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
  }

  /// Waits until [isDone], for what takes real time: the database, files
  /// and pictures.
  Future<void> until(bool Function() isDone) async {
    for (var i = 0; i < 500 && !isDone(); i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump(const Duration(milliseconds: 10));
    }
    expect(isDone(), isTrue);
    await tester.pumpAndSettle();
  }

  /// Waits until [finder] shows, like [until].
  Future<void> waitFor(Finder finder) =>
      until(() => finder.evaluate().isNotEmpty);

  /// Taps [words], or what a finder given finds, once it's in sight.
  Future<void> tap(Object words) async {
    final finder = words is Finder ? words : find.text('$words');
    await show(finder);
    await tester.tap(finder.first);
    await tester.pumpAndSettle();
  }

  /// Scrolls to [finder], also down the options, which aren't there until
  /// they're near.
  Future<void> show(Finder finder) async {
    // A message goes away on its own.
    if (find.byType(SnackBar).evaluate().isNotEmpty) {
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
    }
    if (finder.evaluate().isEmpty) {
      await tester.scrollUntilVisible(
        finder,
        150,
        scrollable: find
            .descendant(
              of: find.byType(ListView).last,
              matching: find.byType(Scrollable),
            )
            .first,
      );
    }
    await tester.ensureVisible(finder.first);
    await tester.pumpAndSettle();
  }

  /// The slider called [label], once it's in sight.
  Future<Finder> slider(String label) async {
    final row = find.widgetWithText(OptionSlider, label);
    await show(row);
    return find.descendant(of: row, matching: find.byType(Slider));
  }

  /// Opens one of the kinds of options, such as "Colors".
  Future<void> section(String name) => tap(name);

  /// The menu with what else can be done with designs, or with all of it
  /// where a row of buttons doesn't fit.
  final designsMenu = find.byTooltip('More for designs');

  /// Picks [name] in that menu.
  Future<void> pickInMenu(String name) async {
    await tap(designsMenu);
    await tap(name);
  }

  /// Whether that menu has [name].
  Future<bool> menuHas(String name) async {
    await tap(designsMenu);
    final has = find.text(name).evaluate().isNotEmpty;
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    return has;
  }

  /// The look as it's saved, once it is.
  Future<ScheduleLook> saved() async {
    await tester.pump(const Duration(seconds: 1));
    final all = await tester.runAsync(schedules.schedules);
    return all!.single.look;
  }
}

/// A screen of its own for each part of a test.
void _testScreen(
  String description,
  Future<void> Function(WidgetTester tester, _PictureScreen screen) body,
) => testWidgetsWithDatabase(description, (tester, db) async {
  final screen = _PictureScreen(tester, db);
  await body(tester, screen);
  // It saves the last change as it closes, while the database is open.
  await screen.close();
});

/// [words] in the dialog open.
Finder inDialog(String words) =>
    find.descendant(of: find.byType(AlertDialog), matching: find.text(words));

void main() {
  setUpAll(() async {
    SharePlatform.instance = _share;
    // As wide as on a phone.
    await loadRealFonts();
  });
  setUp(_share.shared.clear);

  _testScreen('a design is picked, changed, taken back and started over', (
    tester,
    screen,
  ) async {
    await screen.open();
    final undo = find.widgetWithIcon(IconButton, LucideIcons.undo2);
    expect(tester.widget<IconButton>(undo).onPressed, isNull);
    expect(await screen.menuHas('Start it over'), isFalse);

    await screen.tap('Dark');
    await screen.tap('Night');
    expect(screen.look.design, scheduleDesignOf('night'));
    await screen.tap(find.byTooltip('Undo'));
    expect(screen.look, const ScheduleLook());
    await screen.tap(find.byTooltip('Redo'));
    expect(screen.look.design.id, 'night');

    await screen.section('Layout');
    await screen.tap('By day');
    await screen.section('Letters');
    await screen.tap('Handwriting');
    expect(screen.look.design.layout, ScheduleLayout.list);
    expect(screen.look.design.titleFont, ScheduleFont.handwriting);
    expect((await screen.saved()).design, screen.look.design);

    await screen.section('Designs');
    await screen.pickInMenu('Start it over');
    expect(screen.look.design, scheduleDesignOf('night'));
  });

  _testScreen('all designs show on a page of their own, to pick one', (
    tester,
    screen,
  ) async {
    await screen.open();
    await screen.tap('See all');
    expect(find.text('${scheduleTemplates.length} designs'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Ocean'),
      600,
      scrollable: find.byType(Scrollable).last,
    );
    await screen.tap('Ocean');
    expect(find.byType(PictureTab), findsOneWidget);
    expect(screen.look.design.id, 'ocean');

    await screen.tap('Surprise me');
    expect(screen.look.design.id, isNot('ocean'));
  });

  _testScreen('a design is saved as their own, renamed and deleted', (
    tester,
    screen,
  ) async {
    await screen.open(look: ScheduleLook(design: scheduleDesignOf('candy')!));
    await screen.pickInMenu('Save as mine');
    await tester.enterText(find.byType(TextField), 'Sweets');
    await screen.tap(inDialog('Save'));
    await screen.waitFor(find.text('Saved. Find "Sweets" under Mine.'));
    // Only theirs show now, with this one picked.
    expect(find.text('Sweets'), findsOneWidget);
    expect(find.text('Candy'), findsNothing);

    await screen.pickInMenu('Rename or delete');
    await screen.tap('Rename');
    await tester.enterText(find.byType(TextField), 'Sugar');
    await screen.tap(inDialog('Save'));
    await screen.waitFor(find.text('Sugar'));

    // Another design, and back to theirs.
    await screen.tap('Simple');
    await screen.tap('Soft');
    await screen.tap('Mine');
    await screen.tap('Sugar');
    expect(screen.look.design.id, 'candy');

    // It's still theirs with a title for this schedule only, and not once
    // it's changed.
    screen.viewModel.setLook(screen.look.copyWith(heading: 'My week'));
    await tester.pumpAndSettle();
    expect(await screen.menuHas('Rename or delete'), isTrue);
    screen.viewModel.setDesign(screen.look.design.copyWith(corners: 0));
    await tester.pumpAndSettle();
    expect(await screen.menuHas('Rename or delete'), isFalse);
    expect(await screen.menuHas('Save as mine'), isTrue);
    await screen.tap(find.byTooltip('Undo'));
    expect(await screen.menuHas('Rename or delete'), isTrue);

    await tester.longPress(find.text('Sugar'));
    await tester.pumpAndSettle();
    await screen.tap('Delete');
    expect(find.text('Delete Sugar?'), findsOneWidget);
    await screen.tap(inDialog('Delete'));
    await screen.until(() => screen.viewModel.ownDesigns.isEmpty);
    expect(find.text('Mine'), findsNothing);
    // The picture stays as it was.
    expect(screen.look.design.id, 'candy');
  });

  _testScreen('words are typed, and one step takes them back', (
    tester,
    screen,
  ) async {
    await screen.open(look: ScheduleLook(design: scheduleDesignOf('sunny')!));
    await screen.section('Words');
    final title = find.widgetWithText(TextField, 'Good Day, Classes');
    for (final typed in ['BSIT', 'BSIT 2', 'BSIT 2A']) {
      await tester.enterText(
        typed == 'BSIT' ? title : find.byType(TextField).first,
        typed,
      );
      await tester.pump();
    }
    expect(screen.look.heading, 'BSIT 2A');
    await screen.tap(find.byTooltip('Undo'));
    expect(screen.look.heading, isNull);
    expect(title, findsOneWidget);

    await screen.tap('Teachers');
    await screen.tap('24-hour clock');
    await screen.tap('Code');
    expect(screen.look.showTeacher, isTrue);
    expect(screen.look.twentyFourHour, isTrue);
    expect(screen.look.names, ScheduleNames.code);
  });

  _testScreen('colors change by the set, or one by one', (
    tester,
    screen,
  ) async {
    await screen.open(look: ScheduleLook(design: scheduleDesignOf('soft')!));
    await screen.section('Colors');
    await screen.tap('Bold');
    expect(screen.look.design.colors, scheduleDesignOf('bold')!.colors);
    expect(screen.look.design.id, 'soft');

    Future<void> pick(int index) => screen.tap(
      find
          .descendant(
            of: find.byType(AlertDialog),
            matching: find.byType(ColorDot),
          )
          .at(index),
    );
    await screen.tap('Accent');
    await pick(5);
    expect(screen.look.design.colors.accent, choiceColors[5]);

    // Classes in colors of the design, and one more of them.
    await screen.tap("The design's");
    final before = screen.look.design.colors.classes;
    await screen.tap('Add');
    await pick(7);
    expect(screen.look.design.colors.classes, [...before, choiceColors[7]]);
    await screen.tap('Remove last');
    expect(screen.look.design.colors.classes, before);
  });

  _testScreen('sliders move the picture along, as one change', (
    tester,
    screen,
  ) async {
    await screen.open();
    await screen.section('Layout');
    final slider = await screen.slider('Round corners');
    final had = screen.look.design.corners;
    final finger = await tester.startGesture(tester.getCenter(slider));
    for (var i = 0; i < 5; i++) {
      await finger.moveBy(const Offset(20, 0));
      await tester.pump();
      expect(screen.look.design.corners, isNot(had));
    }
    await finger.up();
    await tester.pumpAndSettle();
    await screen.tap(find.byTooltip('Undo'));
    expect(screen.look.design.corners, had);
  });

  group("the user's photo", () {
    late Directory folder;
    late File photo;

    setUp(() {
      folder = Directory.systemTemp.createTempSync('photo');
      photo = File('${folder.path}/beach.png')
        ..writeAsBytesSync(img.encodePng(img.Image(width: 30, height: 30)));
    });

    tearDown(() => folder.deleteSync(recursive: true));

    _testScreen('goes behind a design made for one', (tester, screen) async {
      screen.picker.photo = photo.path;
      await screen.open(
        look: ScheduleLook(design: scheduleDesignOf('photoGlass')!),
      );
      await tester.tap(find.text('Add your photo'));
      await screen.until(() => screen.look.photo != null);
      expect(find.text('Add your photo'), findsNothing);
      expect(screen.picker.forgotten, [photo.path]);

      // Other backgrounds leave it for later.
      await screen.section('Background');
      await screen.tap('Clouds');
      expect(screen.look.design.backdrop, ScheduleBackdrop.clouds);
      await screen.tap('Your photo');
      expect(screen.look.design.backdrop, ScheduleBackdrop.photo);
      expect(screen.look.photo, isNotNull);

      // How much it's faded, and which part of it shows.
      final before = screen.look;
      await tester.drag(await screen.slider('Fade'), const Offset(60, 0));
      await tester.pumpAndSettle();
      expect(screen.look, isNot(before));
      expect(find.text('Choose another'), findsOneWidget);
      for (final done in [false, true]) {
        await screen.tap('Move and zoom');
        // It's square, and a phone isn't, so there's more at both sides.
        await tester.drag(find.byType(PlaceScreen), const Offset(300, 0));
        await tester.pumpAndSettle();
        await tester.tap(done ? find.text('Done') : find.byTooltip('Cancel'));
        await tester.pumpAndSettle();
        expect(screen.look.photo!.place, PicturePlace(x: done ? -1 : 0));
      }
      screen.viewModel.undo();
      expect(screen.look.photo!.place, PicturePlace.middle);
    });

    _testScreen("says so if it can't be opened", (tester, screen) async {
      photo.writeAsStringSync('not a picture');
      screen.picker.photo = photo.path;
      await screen.open();
      await screen.section('Background');
      await tester.tap(find.text('Your photo'));
      await screen.waitFor(find.text("Couldn't open that picture."));
      expect(screen.look, const ScheduleLook());
    });
  });

  _testScreen('the picture is saved, shared and seen whole', (
    tester,
    screen,
  ) async {
    await screen.open(look: ScheduleLook(design: scheduleDesignOf('picnic')!));
    await tester.tap(find.byTooltip('Save to gallery'));
    await screen.waitFor(
      find.text('Saved to your gallery, in the LockIn Z album.'),
    );
    final header = headerOf(screen.gallery.saved.single)!;
    expect((header.width, header.height), (1080, 2400));

    await tester.tap(find.byTooltip('Share'));
    await screen.until(() => _share.shared.isNotEmpty);
    final file = _share.shared.single.files!.single;
    expect(file.mimeType, 'image/png');
    expect(_share.shared.single.fileNameOverrides, ['Class schedule.png']);

    await screen.tap(find.byTooltip('See the whole picture'));
    expect(find.byType(InteractiveViewer), findsOneWidget);
    expect(find.byType(SchedulePreview), findsOneWidget);
    await screen.tap(find.byType(CloseButton));
    expect(find.byType(InteractiveViewer), findsNothing);
  });

  _testScreen("the picture becomes the phone's wallpaper", (
    tester,
    screen,
  ) async {
    await screen.open(look: ScheduleLook(design: scheduleDesignOf('picnic')!));
    Future<void> use(String place, WallpaperAnswer answer, String says) async {
      screen.wallpapers.answer = answer;
      await screen.tap(find.byTooltip('Use as wallpaper'));
      expect(find.textContaining("and fits your phone's screen."), findsOne);
      await tester.tap(find.text(place));
      await screen.waitFor(find.textContaining(says));
    }

    await use(
      'Lock screen',
      WallpaperAnswer.set,
      'Your lock screen shows your classes now.',
    );
    final (picture, place) = screen.wallpapers.taken.single;
    expect(place, WallpaperPlace.lock);
    final header = headerOf(picture)!;
    expect((header.width, header.height), (720, 1560));

    await use(
      'Both',
      WallpaperAnswer.maybeSet,
      'If the lock screen kept its old picture',
    );
    expect(screen.wallpapers.taken.last.$2, WallpaperPlace.both);
    await use(
      'Home screen',
      WallpaperAnswer.refused,
      "Your phone didn't take it",
    );

    // Nothing changes without a pick, and it's there with the whole picture.
    await screen.tap(find.byTooltip('See the whole picture'));
    await screen.tap(find.byTooltip('Use as wallpaper'));
    await tester.tapAt(const Offset(20, 20));
    await tester.pumpAndSettle();
    expect(screen.wallpapers.taken, hasLength(3));
  });

  _testScreen("a tablet's wallpaper is for the way it's held, and says so", (
    tester,
    screen,
  ) async {
    screen.wallpapers.size = (1280, 800);
    await screen.open(size: _tablet);
    await screen.tap(find.byTooltip('Use as wallpaper'));
    expect(
      find.text(
        "It takes the place of the one you have now, and fits your tablet's "
        'screen the way you hold it now. When you turn it, only part of the '
        'picture shows.',
      ),
      findsOneWidget,
    );
    await tester.tap(find.text('Both'));
    await screen.waitFor(find.textContaining('show your classes now.'));
    final header = headerOf(screen.wallpapers.taken.single.$1)!;
    expect((header.width, header.height), (1280, 800));
  });

  _testScreen("a phone whose wallpaper can't be changed has no button for it", (
    tester,
    screen,
  ) async {
    screen.wallpapers.size = null;
    await screen.open();
    expect(find.byTooltip('Save to gallery'), findsOneWidget);
    expect(find.byTooltip('Use as wallpaper'), findsNothing);
  });

  for (final (problem, message) in [
    (GalleryProblem.notAllowed, "LockIn Z isn't allowed to save pictures"),
    (GalleryProblem.full, 'Your phone is full'),
    (GalleryProblem.other, "Couldn't save the picture"),
  ]) {
    _testScreen('says why the picture is not saved: ${problem.name}', (
      tester,
      screen,
    ) async {
      screen.gallery.problem = problem;
      await screen.open();
      await tester.tap(find.byTooltip('Save to gallery'));
      await screen.waitFor(find.textContaining(message));
    });
  }

  _testScreen("each strip starts at what's picked", (tester, screen) async {
    final design = scheduleTemplates.last.design.copyWith(
      backdrop: ScheduleBackdrop.values.last,
      layout: ScheduleLayout.values.last,
      doodles: ScheduleDoodles.values.last,
    );
    for (final size in [_phone, _tablet]) {
      await screen.open(
        size: size,
        look: ScheduleLook(design: design),
      );
      for (final section in [
        'Designs',
        'Colors',
        'Background',
        'Layout',
        'Drawings',
      ]) {
        await screen.section(section);
        final picked = find.byWidgetPredicate(
          (each) => each is OptionTile && each.selected,
        );
        final place = tester.getRect(picked);
        expect(place.left, greaterThanOrEqualTo(0), reason: section);
        expect(place.right, lessThanOrEqualTo(size.width), reason: section);
        expect(place.top, lessThan(size.height - 40), reason: section);
      }
      await screen.close();
    }
  });

  _testScreen('the strip of designs goes along with a surprise', (
    tester,
    screen,
  ) async {
    await screen.open(
      look: ScheduleLook(design: scheduleTemplates.first.design),
    );
    void expectInSight() {
      final place = tester.getRect(
        find.byWidgetPredicate((each) => each is OptionTile && each.selected),
      );
      expect(place.left, greaterThanOrEqualTo(0));
      expect(place.right, lessThanOrEqualTo(_phone.width));
    }

    for (var i = 0; i < 6; i++) {
      await screen.tap('Surprise me');
      expectInSight();
    }
    for (var i = 0; i < 6; i++) {
      await screen.tap('Undo');
      expectInSight();
    }
    expect(screen.look.design, scheduleTemplates.first.design);
  });

  _testScreen('the buttons for designs are in sight, in a menu if need be', (
    tester,
    screen,
  ) async {
    for (final (size, bars, letters, isLow) in const [
      // As big as many phones are, with their three buttons.
      (Size(360, 800), FakeViewPadding(top: 28, bottom: 48), 1.0, false),
      (Size(360, 800), FakeViewPadding(top: 28, bottom: 24), 1.0, false),
      (Size(360, 800), FakeViewPadding(top: 48, bottom: 48), 1.0, false),
      (Size(360, 780), FakeViewPadding(top: 28, bottom: 48), 1.0, false),
      (Size(360, 640), FakeViewPadding(top: 28, bottom: 48), 1.0, true),
      (Size(360, 640), FakeViewPadding(top: 28, bottom: 48), 1.3, true),
      (
        Size(852, 393),
        FakeViewPadding(top: 24, left: 36, right: 48),
        1.0,
        true,
      ),
    ]) {
      await screen.open(size: size, bars: bars, letters: letters);
      final room = Rect.fromLTRB(
        bars.left,
        bars.top,
        size.width - bars.right,
        size.height - bars.bottom,
      );
      void expectInside(Finder finder) {
        final place = tester.getRect(finder);
        expect(room.expandToInclude(place), room, reason: '$finder on $size');
      }

      final picked = find.byWidgetPredicate(
        (each) => each is OptionTile && each.selected,
      );
      expectInside(picked);
      expect(tester.getSize(picked).width, greaterThanOrEqualTo(48));
      expectInside(screen.designsMenu);
      final inSight = isLow ? findsNothing : findsOneWidget;
      expect(find.text('See all'), inSight);
      expect(find.text('Surprise me'), inSight);
      await screen.tap(screen.designsMenu);
      expectInside(find.text('Save as mine'));
      if (!isLow) {
        await tester.tapAt(const Offset(10, 10));
        await tester.pumpAndSettle();
      }
      expectInside(find.text('See all'));
      expectInside(find.text('Surprise me'));
      await tester.tap(find.text('Surprise me'));
      await tester.pumpAndSettle();
      expect(screen.look.design, isNot(const ScheduleLook().design));
      await screen.close();
    }
  });

  _testScreen('the kinds of options show that more follow', (
    tester,
    screen,
  ) async {
    Finder nameOf(String name) => find.text(name).hitTestable();
    const names = [
      'Designs', 'Colors', 'Background', 'Letters', 'Words', 'Layout', //
      'Drawings', 'Size',
    ];
    for (final letters in [1.0, 1.3]) {
      for (final width in [320.0, 360.0, 384.0, 393.0, 412.0, 480.0]) {
        await screen.open(size: Size(width, 800), letters: letters);
        // One is cut in half at the end of the row.
        final cut = names.where(
          (name) =>
              (tester.getCenter(find.text(name).first).dx - width).abs() < 1,
        );
        final reason = '$width wide, letters $letters';
        expect(cut, hasLength(1), reason: reason);
        // It doesn't get wider when it's picked, with its name bold.
        double apart() =>
            tester.getCenter(find.text('Letters').first).dx -
            tester.getCenter(find.text('Colors').first).dx;
        final before = apart();
        await screen.section('Background');
        expect(apart(), closeTo(before, 0.01), reason: reason);
        await screen.section('Size');
        expect(nameOf('Size'), findsWidgets, reason: reason);
        await screen.close();
      }
    }
    // All of them fit on a very wide screen.
    await screen.open(size: const Size(1600, 900));
    expect(nameOf('Designs'), findsOneWidget);
    expect(nameOf('Size'), findsOneWidget);
  });

  _testScreen("the backgrounds leave room for what's under them", (
    tester,
    screen,
  ) async {
    await screen.open(
      look: ScheduleLook(design: scheduleDesignOf('photoGlass')!),
    );
    await screen.section('Background');
    expect(
      tester.getRect(find.text('Choose a photo')).bottom,
      lessThan(_phone.height),
    );
  });

  _testScreen('every kind of option fits, with the picture in sight', (
    tester,
    screen,
  ) async {
    for (final (size, letters) in [
      (const Size(360, 640), 1.3),
      (const Size(852, 393), 1.0),
      (_tablet, 1.0),
      (const Size(800, 1280), 1.0),
    ]) {
      for (final look in [
        const ScheduleLook(),
        ScheduleLook(
          design: scheduleDesignOf('catNap')!,
          size: ScheduleSize.tablet,
        ),
      ]) {
        await screen.open(size: size, letters: letters, look: look);
        for (final section in [
          'Colors', 'Background', 'Letters', 'Words', 'Layout', 'Drawings', //
          'Size', 'Designs',
        ]) {
          await screen.section(section);
          final picture = tester.getRect(find.byType(SchedulePreview));
          final reason = '$section on $size: $picture';
          expect((Offset.zero & size).contains(picture.topLeft), isTrue);
          expect(picture.right, lessThanOrEqualTo(size.width), reason: reason);
          expect(
            picture.bottom,
            lessThanOrEqualTo(size.height),
            reason: reason,
          );
          expect(picture.longestSide, greaterThan(150), reason: reason);
        }
        await screen.close();
      }
    }
  });

  _testScreen("nothing is under the phone's own bars", (tester, screen) async {
    for (final (size, bars) in const [
      (_phone, FakeViewPadding(top: 32, bottom: 48)),
      (_tablet, FakeViewPadding(top: 24, bottom: 48)),
      // On its side, a phone has its camera and buttons left and right.
      (Size(852, 393), FakeViewPadding(top: 24, left: 36, right: 48)),
    ]) {
      await screen.open(size: size, bars: bars);
      // Under the top bar of the app, and the tabs if they're there.
      final hasTabs = find.byType(TabBar).evaluate().isNotEmpty;
      final top = bars.top + kToolbarHeight + (hasTabs ? 52 : 0);
      final room = Rect.fromLTRB(
        bars.left,
        top,
        size.width - bars.right,
        size.height - bars.bottom,
      );
      void expectInside(Finder finder, {Rect? inside}) {
        final place = tester.getRect(finder);
        expect(
          (inside ?? room).expandToInclude(place),
          inside ?? room,
          reason: '$finder at $place on $size',
        );
      }

      expectInside(find.byType(SchedulePreview));
      expectInside(find.byTooltip('Undo'));
      expectInside(find.byTooltip('Save to gallery'));
      expectInside(find.byType(DesignOptions));
      await screen.section('Words');
      expectInside(find.byType(WordOptions));

      final page = Rect.fromLTRB(
        room.left,
        bars.top + kToolbarHeight,
        room.right,
        room.bottom,
      );
      await screen.tap(find.byTooltip('See the whole picture'));
      final whole = find.byType(SchedulePreview).last;
      expectInside(whole, inside: page);
      expect(tester.getCenter(whole).dx, closeTo(page.center.dx, 1));
      expect(tester.getCenter(whole).dy, closeTo(page.center.dy, 10));
      await screen.tap(find.byTooltip('Close'));

      await screen.section('Designs');
      if (find.text('See all').evaluate().isEmpty) {
        await screen.tap(screen.designsMenu);
      }
      await screen.tap('See all');
      expect(
        tester.getTopLeft(find.text('Simple').last).dy,
        closeTo(page.top + 16, 4),
      );
      final all = tester.state<ScrollableState>(find.byType(Scrollable).last);
      // How long it is gets clearer on the way.
      for (var i = 0; i < 5; i++) {
        all.position.jumpTo(all.position.maxScrollExtent);
        await tester.pumpAndSettle();
      }
      // The last row has two or more of them.
      for (final each in scheduleTemplates.reversed.take(2)) {
        expectInside(find.text(each.name).last, inside: page);
      }
      await screen.tap(find.byTooltip('Back').last);

      if (hasTabs) await screen.tap('Classes');
      final name = find.widgetWithText(TextField, 'Name');
      expect(tester.getTopLeft(name).dy, closeTo(top + 16, 4));
      await tester.drag(
        find.ancestor(of: name, matching: find.byType(ListView)),
        const Offset(0, -3000),
      );
      await tester.pumpAndSettle();
      expectInside(find.textContaining(sampleSchedule.classes.last.name));
      await screen.close();
    }
  });

  _testScreen('the words typed stay in sight over the keyboard', (
    tester,
    screen,
  ) async {
    for (final (size, keyboard) in [
      (const Size(360, 640), 280.0),
      (const Size(852, 393), 210.0),
    ]) {
      await screen.open(size: size);
      await screen.section('Words');
      for (final label in ['Title', 'Note at the bottom']) {
        final field = find.widgetWithText(TextField, label);
        await screen.show(field);
        await tester.tap(field);
        await tester.pump();
        tester.view.viewInsets = FakeViewPadding(bottom: keyboard);
        await tester.pumpAndSettle();
        final typed = tester.getRect(
          find.byWidgetPredicate(
            (widget) =>
                widget is EditableText && widget.focusNode.hasPrimaryFocus,
          ),
        );
        expect(typed.top, greaterThan(0), reason: '$label on $size');
        expect(
          typed.bottom,
          lessThanOrEqualTo(size.height - keyboard),
          reason: '$label on $size',
        );
        tester.view.resetViewInsets();
        await tester.pumpAndSettle();
      }
      await screen.close();
    }
  });
}
