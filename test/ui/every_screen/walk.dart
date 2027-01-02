import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:file_selector/file_selector.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:lockin_z/ui/core/problem_text.dart';
import 'package:lockin_z/ui/editor/widgets/text_editor_dialog.dart';
import 'package:lockin_z/domain/models/text_look.dart';
import 'package:lockin_z/app.dart';
import 'package:lockin_z/config/dependencies.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/cover_repository.dart';
import 'package:lockin_z/data/repositories/handwriting_repository.dart';
import 'package:lockin_z/data/repositories/notebook_repository.dart';
import 'package:lockin_z/data/repositories/notebook_text_repository.dart';
import 'package:lockin_z/data/repositories/page_design_repository.dart';
import 'package:lockin_z/data/repositories/page_repository.dart';
import 'package:lockin_z/data/repositories/phone_backup_repository.dart';
import 'package:lockin_z/data/repositories/phone_calendar_repository.dart';
import 'package:lockin_z/data/repositories/photo_repository.dart';
import 'package:lockin_z/data/repositories/plan_repository.dart';
import 'package:lockin_z/data/repositories/scan_repository.dart';
import 'package:lockin_z/data/repositories/planner_repository.dart';
import 'package:lockin_z/data/repositories/problem_repository.dart';
import 'package:lockin_z/data/repositories/schedule_repository.dart';
import 'package:lockin_z/data/repositories/recording_repository.dart';
import 'package:lockin_z/data/repositories/schedule_photo_repository.dart';
import 'package:lockin_z/data/repositories/search_repository.dart';
import 'package:lockin_z/data/repositories/settings_repository.dart';
import 'package:lockin_z/data/repositories/storage_repository.dart';
import 'package:lockin_z/data/repositories/subject_repository.dart';
import 'package:lockin_z/data/repositories/version_repository.dart';
import 'package:lockin_z/data/repositories/writing_sound_repository.dart';
import 'package:lockin_z/data/services/alarms.dart';
import 'package:lockin_z/data/services/phone_calendar_service.dart';
import 'package:lockin_z/data/services/phone_lock.dart';
import 'package:lockin_z/data/services/pretend_plans.dart';
import 'package:lockin_z/data/services/shop.dart';
import 'package:lockin_z/domain/models/app_look.dart';
import 'package:lockin_z/domain/models/class_schedule.dart';
import 'package:lockin_z/domain/models/library.dart';
import 'package:lockin_z/domain/models/notebook_file.dart';
import 'package:lockin_z/domain/models/noted_error.dart';
import 'package:lockin_z/domain/models/opened_file.dart';
import 'package:lockin_z/domain/models/page_change.dart';
import 'package:lockin_z/domain/models/page_image.dart';
import 'package:lockin_z/domain/models/page_paper.dart';
import 'package:lockin_z/domain/models/page_text.dart';
import 'package:lockin_z/domain/models/phone_backup.dart';
import 'package:lockin_z/domain/models/phone_calendar.dart';
import 'package:lockin_z/domain/models/page_look.dart';
import 'package:lockin_z/domain/models/photo_corners.dart';
import 'package:lockin_z/domain/models/plan_item.dart';
import 'package:lockin_z/domain/models/problem_report.dart';
import 'package:lockin_z/domain/models/repeat.dart';
import 'package:lockin_z/domain/models/schedule_designs.dart';
import 'package:lockin_z/domain/models/stroke.dart';
import 'package:lockin_z/domain/models/study_plan.dart';
import 'package:lockin_z/domain/models/study_timer.dart';
import 'package:lockin_z/domain/models/subject.dart';
import 'package:lockin_z/domain/models/tool_preferences.dart';
import 'package:lockin_z/routing/routes.dart';
import 'package:lockin_z/ui/backup/widgets/backup_questions.dart';
import 'package:lockin_z/ui/core/even.dart';
import 'package:lockin_z/ui/core/floating_window.dart';
import 'package:lockin_z/ui/core/layout/window_size.dart';
import 'package:lockin_z/ui/core/list_field.dart';
import 'package:lockin_z/ui/core/sheet.dart';
import 'package:lockin_z/ui/crop/widgets/place_screen.dart';
import 'package:lockin_z/ui/editor/widgets/editor_menu.dart';
import 'package:lockin_z/ui/editor/widgets/named_button.dart';
import 'package:lockin_z/ui/editor/widgets/page_canvas.dart';
import 'package:lockin_z/ui/editor/widgets/page_scroller.dart';
import 'package:lockin_z/ui/editor/widgets/zoom_box.dart';
import 'package:lockin_z/ui/editor/widgets/zoom_frame.dart';
import 'package:lockin_z/ui/notebooks/widgets/notebook_card.dart';
import 'package:lockin_z/ui/schedule/view_models/schedule_view_model.dart';
import 'package:lockin_z/ui/schedule/widgets/picture_tab.dart';
import 'package:lockin_z/ui/straighten/widgets/straighten_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../helpers/ai.dart';
import '../../helpers/alarms.dart';
import '../../helpers/app_files.dart';
import '../../helpers/database.dart';
import '../../helpers/drive.dart';
import '../../helpers/editor.dart' show inToolBarSheet;
import '../../helpers/files.dart';
import '../../helpers/fonts.dart';
import '../../helpers/friends.dart';
import '../../helpers/handwriting.dart';
import '../../helpers/home_screen_widget.dart';
import '../../helpers/images.dart';
import '../../helpers/opened_files.dart';
import '../../helpers/pdf.dart';
import '../../helpers/phone_backups.dart';
import '../../helpers/phone_calendar.dart';
import '../../helpers/phone_region.dart';
import '../../helpers/phone_folder.dart';
import '../../helpers/phone_lock.dart';
import '../../helpers/photos.dart';
import '../../helpers/problems.dart';
import '../../helpers/recording.dart';
import '../../helpers/reminders.dart';
import '../../helpers/study_sounds.dart';
import '../../helpers/wallpapers.dart';
import '../../helpers/writing_sound.dart';

/// Where to save a picture of every screen, in every look, to go through by
/// eye: the folder named in build/every_screen.txt. None are saved without
/// it. (A setting in the environment would make the sound engine compile
/// again.)
final _shots = () {
  final file = File('build/every_screen.txt');
  return file.existsSync() ? file.readAsStringSync().trim() : null;
}();

const _screens = {
  'phone': Size(360, 780),
  'phone on its side': Size(780, 360),
  'tablet': Size(800, 1280),
  'tablet on its side': Size(1280, 800),
};

/// What's under the phone's own buttons and camera: the bottom, or both
/// sides on a phone held on its side.
FakeViewPadding _barsOf(Size size) => size.height < 500
    ? const FakeViewPadding(top: 24, left: 36, right: 48)
    : const FakeViewPadding(top: 32, bottom: 48);

/// Whatever fits with the biggest words fits with smaller ones, so the
/// usual look is only for pictures.
final _looks = {
  if (_shots != null) 'light': const AppLook(),
  'dark with big words': const AppLook(dark: DarkLook.always, wordSize: 1.3),
};

/// Goes through every screen of the app in one of the sizes of [_screens],
/// and fails if something doesn't fit there. That takes long, so each size
/// has a file of its own: files run side by side.
void testEveryScreen(String screen) {
  setUpAll(loadRealFonts);

  for (final MapEntry(key: look, value: appLook) in _looks.entries) {
    testWidgetsWithDatabase('every screen fits a $screen, $look', (
      tester,
      db,
    ) async {
      final walk = _Walk(tester, _screens[screen]!, '$screen $look');
      // Kept to the end, so one problem doesn't hide the rest.
      final handler = FlutterError.onError;
      FlutterError.onError = walk.note;
      debugDisableShadows = false;
      try {
        await walk.start(db, appLook);
        await walk.everything();
      } finally {
        debugDisableShadows = true;
        FlutterError.onError = handler;
      }
      final problems = walk.problems.toSet();
      expect(problems, isEmpty, reason: problems.join('\n'));
    });
  }
}

/// Plans that are off until the server knows of them.
class _LatePlans extends PretendPlanServer {
  @override
  bool isSetUp = false;
}

/// Searches the notebooks, and is always at the same scanned page.
class _EndlessScans extends SearchRepository {
  _EndlessScans(
    super._db, {
    required super.notebookRepository,
    required super.pageRepository,
    required super.notebookTextRepository,
  });

  @override
  Future<bool> readScannedPages({
    required bool Function(int done, int total) onProgress,
    String? notebookId,
  }) {
    onProgress(11, 300);
    return Completer<bool>().future;
  }
}

/// Draws a photo of a handout on a desk in place of every photo.
class _HandoutPhoto extends FakePictureDecoder {
  /// Where the handout is.
  static const page = PhotoCorners(
    topLeft: math.Point(0.24, 0.12),
    topRight: math.Point(0.78, 0.17),
    bottomRight: math.Point(0.86, 0.9),
    bottomLeft: math.Point(0.14, 0.82),
  );

  @override
  Future<ui.Image> decode(String path, {required int maxPixels}) async {
    const size = Size(900, 1200);
    Offset at(double u, double v) {
      final m = page.fromStraight;
      final by = m[6] * u + m[7] * v + m[8];
      return Offset(
        (m[0] * u + m[1] * v + m[2]) / by * size.width,
        (m[3] * u + m[4] * v + m[5]) / by * size.height,
      );
    }

    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder)..drawColor(Colors.brown, BlendMode.src);
    void box(
      double left,
      double top,
      double right,
      double bottom,
      Color color,
    ) => canvas.drawPath(
      Path()..addPolygon([
        at(left, top),
        at(right, top),
        at(right, bottom),
        at(left, bottom),
      ], true),
      Paint()..color = color,
    );
    box(0, 0, 1, 1, Colors.white);
    for (var line = 0; line < 14; line++) {
      final top = 0.1 + line * 0.06;
      box(0.1, top, line % 5 == 4 ? 0.5 : 0.9, top + 0.02, Colors.black87);
    }
    final picture = recorder.endRecording();
    try {
      return picture.toImageSync(size.width.toInt(), size.height.toInt());
    } finally {
      picture.dispose();
    }
  }
}

/// Saves a photo of a beach at [path], wider than it's high, so covers and
/// schedules cut its sides: a tent at the left and the sun at the right.
Future<void> _paintBeach(String path) async {
  const size = Size(900, 600);
  final recorder = ui.PictureRecorder();
  Canvas(recorder)
    ..drawColor(const Color(0xFF9CCBE8), BlendMode.src)
    ..drawRect(
      const Rect.fromLTRB(0, 300, 900, 420),
      Paint()..color = const Color(0xFF2F7FA8),
    )
    ..drawRect(
      const Rect.fromLTRB(0, 420, 900, 600),
      Paint()..color = const Color(0xFFEBD9A8),
    )
    ..drawCircle(
      const Offset(740, 130),
      60,
      Paint()..color = const Color(0xFFFFE27A),
    )
    ..drawPath(
      Path()..addPolygon(const [
        Offset(90, 500),
        Offset(200, 330),
        Offset(310, 500),
      ], true),
      Paint()..color = const Color(0xFFD9597F),
    );
  final picture = recorder.endRecording();
  final image = await picture.toImage(size.width.toInt(), size.height.toInt());
  final png = await image.toByteData(format: ui.ImageByteFormat.png);
  File(path).writeAsBytesSync(png!.buffer.asUint8List());
  image.dispose();
  picture.dispose();
}

const _beachId = '00000000-0000-4000-8000-00000000be6c';

/// Covers for which the user always picks the photo at [_path].
class _BeachCovers extends CoverRepository {
  _BeachCovers(this._path) : super(MemoryImageStore());

  final String _path;

  @override
  Future<String?> choosePicture() async => _path;

  @override
  Future<String> keepChosen(String path) async => _beachId;

  @override
  Future<String> pathOf(String id) async => _path;
}

/// The same photo behind schedules.
class _BeachSchedules extends SchedulePhotoRepository {
  _BeachSchedules(this._path) : super(MemoryImageStore());

  final String _path;

  @override
  Future<String> pathOf(String id) async => _path;
}

/// Goes through the app, noting what doesn't fit.
class _Walk {
  _Walk(this.tester, this.size, this.name);

  final WidgetTester tester;
  final Size size;
  final String name;
  final problems = <String>[];

  /// What went wrong since the last screen was seen, which is about the one
  /// being opened.
  final _new = <String>[];

  /// What was seen last.
  String _where = 'start';
  final _frame = GlobalKey();
  late GoRouter _router;
  late String _notes;
  late String _planner;

  /// Where the photo of a beach is.
  late String _beach;
  final _alarms = FakeAlarms();
  final _reminders = FakeReminders();
  final _opened = FakeOpenedFiles();
  final _backups = FakePhoneBackups();
  final _camera = FakePhotoPicker();
  final _phoneLock = FakePhoneLock(answer: PhoneLockAnswer.noLock);
  final _shop = PretendShop();
  final _planServer = _LatePlans();
  late ProblemRepository _problems;
  var _count = 0;

  /// Adds what [details] says went wrong to [problems].
  void note(FlutterErrorDetails details) {
    // There's no phone under the app here, to read handwriting with.
    if (details.exception is MissingPluginException) return;
    final text = '$details';
    final widget = RegExp(r'error-causing widget was:\s*(\S+)')
        .firstMatch(text)
        ?.group(1);
    final file = RegExp(r'lib/ui/\S+?\.dart:\d+').firstMatch(text)?.group(0);
    _new.add(
      '${details.exceptionAsString().split('\n').first} ($widget, $file)',
    );
  }

  Future<void> start(AppDatabase db, AppLook look) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1
      ..padding = _barsOf(size)
      ..viewPadding = _barsOf(size);
    addTearDown(tester.view.reset);
    await _fill(db, look);
    await tester.runAsync(() async {
      for (final name in [
        'Cafe.mp3',
        '10 hours of relaxing rain on a tent, for sleeping and studying.mp3',
      ]) {
        await ownSounds(db).add(soundFile().path, name: name);
      }
    });
    final folder = Directory.systemTemp.createTempSync('beach');
    addTearDown(() => folder.deleteSync(recursive: true));
    _beach = '${folder.path}/beach.png';
    await tester.runAsync(() => _paintBeach(_beach));
    final server = FakeFriendsServer()
      ..me = {'id': 'me', 'name': 'Mia', 'tag': '4821'}
      ..taken.add('mia#CATS')
      ..overview = _friends;
    await tester.pumpWidget(
      RepaintBoundary(
        key: _frame,
        child: MultiProvider(
          providers: [
            ...appProviders(
              db,
              problems: _problems = someProblems(
                db,
                device: FakeDeviceInfo(_worriedPhone),
              ),
              pdfStore: MemoryPdfStore(),
              recordingStore: MemoryRecordingStore(),
              imageStore: MemoryImageStore(),
              stickerStore: MemoryImageStore(),
              coverStore: MemoryImageStore(),
              schedulePhotoStore: MemoryImageStore(),
              fontStore: MemoryFontStore(),
              soundStore: MemorySoundStore(),
              pictureDecoder: FakePictureDecoder(),
              googleAccount: FakeGoogleAccount(),
              reminders: _reminders,
              alarms: _alarms,
              openedFiles: _opened,
              phoneRegion: const FakePhoneRegion(isPhilippines: true),
              studySoundPlayer: FakeStudySoundPlayer(),
              friendsApi: server.api(),
              openAi: FakeOpenAi(),
              showAiCosts: true,
              planServer: _planServer,
              shop: _shop,
              homeScreenWidget: FakeHomeScreenWidget(),
              wallpapers: FakeWallpapers((
                size.width.toInt(),
                size.height.toInt(),
              )),
            ),
            Provider<PhoneCalendarRepository>(
              create: (_) => PhoneCalendarRepository(db, service: _calendar),
            ),
            Provider<WritingSoundRepository>(
              create: (_) => WritingSoundRepository(FakeWritingSound()),
            ),
            Provider<RecordingRepository>(
              create: (_) => FakeRecordingParts().repository(db),
            ),
            Provider<StorageRepository>(
              create: (_) => StorageRepository(
                db,
                files: _files,
                phoneFolder: FakePhoneFolder()..bytes = 214000000,
              ),
            ),
            Provider<PhoneBackupRepository>(create: (_) => _backups),
            Provider<CoverRepository>(create: (_) => _BeachCovers(_beach)),
            Provider<SchedulePhotoRepository>(
              create: (_) => _BeachSchedules(_beach),
            ),
            // Its language isn't downloaded yet.
            Provider<HandwritingRepository>(
              create: (_) => HandwritingRepository(
                reader: FakeHandwritingReader()..ready.clear(),
              ),
            ),
            Provider<NotebookTextRepository>(
              create: (context) => NotebookTextRepository(
                pageRepository: context.read(),
                pdfRepository: context.read(),
                handwritingRepository: context.read(),
                settingsRepository: context.read(),
              ),
            ),
            Provider<SearchRepository>(
              create: (context) => _EndlessScans(
                db,
                notebookRepository: context.read(),
                pageRepository: context.read(),
                notebookTextRepository: context.read(),
              ),
            ),
            Provider<PhotoRepository>(
              create: (_) => PhotoRepository(
                SettingsRepository(db),
                picker: _camera,
                decoder: _HandoutPhoto(),
                straightener: FakePhotoStraightener(page: _HandoutPhoto.page),
              ),
            ),
            Provider<ScanRepository>(
              create: (context) => ScanRepository(
                context.read(),
                SettingsRepository(db),
                picker: _camera,
                store: MemoryScanStore(),
                decoder: _HandoutPhoto(),
              ),
            ),
          ],
          child: LockInZApp(look: look, phoneLock: _phoneLock),
        ),
      ),
    );
    await settle();
    _router = GoRouter.of(tester.element(find.byType(Scaffold).first));
  }

  Future<void> settle() async {
    await tester.pump();
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 120));
    }
  }

  /// Notes what shows now, and saves a picture of it if asked to.
  Future<void> see(String what) async {
    _where = what;
    await settle();
    _findSquashed();
    _findCovered();
    _findUnderBars();
    _findUneven();
    _findFurtherIn();
    _findCrowded();
    _keepProblems();
    _count++;
    final folder = _shots;
    if (folder == null) return;
    final boundary =
        _frame.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    await tester.runAsync(() async {
      final image = await boundary.toImage();
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      final pixels = await image.toByteData();
      final number = '$_count'.padLeft(2, '0');
      File('$folder/$name/$number $what.png')
        ..createSync(recursive: true)
        ..writeAsBytesSync(png!.buffer.asUint8List());
      _readWords(what, pixels!, image.width, image.height);
      image.dispose();
    });
  }

  /// Looks for things drawn without a width or a height, which nobody sees.
  void _findSquashed() {
    for (final element in tester.allElements) {
      if (element is! RenderObjectElement) continue;
      final box = element.renderObject;
      if (box is! RenderDecoratedBox && box is! RenderCustomPaint) continue;
      // On a screen under this one that never showed.
      if (!(box as RenderBox).hasSize) continue;
      final Size(:width, :height) = box.size;
      if ((width == 0) == (height == 0)) continue;
      _new.add('drawn $width by $height: ${element.debugGetCreatorChain(6)}');
    }
  }

  /// Looks for buttons over each other in a top bar, which doesn't complain
  /// when it has more of them than fit.
  void _findCovered() {
    for (final bar in find.byType(NavigationToolbar).evaluate()) {
      final buttons = find.descendant(
        of: find.byElementPredicate((element) => element == bar),
        matching: find.byWidgetPredicate(
          (widget) =>
              widget is IconButton ||
              widget is ActionChip ||
              widget is TextButton,
        ),
      );
      final places = [
        // Back is a button in a button, both of them the same box.
        for (final box in {
          for (final button in buttons.evaluate())
            button.renderObject! as RenderBox,
        })
          MatrixUtils.transformRect(
            box.getTransformTo(null),
            Offset.zero & box.size,
          ),
      ];
      for (final (i, place) in places.indexed) {
        for (final other in places.skip(i + 1)) {
          final both = place.intersect(other);
          if (both.width > 1 && both.height > 1) {
            _new.add('top bar buttons over each other, at $place and $other');
          }
        }
      }
    }
  }

  /// Looks for words and things to tap that are under the phone's own bars,
  /// with no way to scroll them out from there.
  void _findUnderBars() {
    final bars = _barsOf(size);
    final free = Rect.fromLTRB(
      bars.left,
      0,
      size.width - bars.right,
      size.height - bars.bottom,
    );
    for (final element in tester.allElements) {
      final widget = element.widget;
      final isTapped =
          widget is InkResponse && (widget.onTap ?? widget.onLongPress) != null;
      if (!isTapped && widget is! RichText) continue;
      final box = element.renderObject! as RenderBox;
      if (!box.hasSize || !box.attached) continue;
      final (:place, :up, :isAside) = _placeOf(element);
      if (place.isEmpty) continue;
      final below = place.bottom - free.bottom - up;
      final beside = isAside
          ? 0.0
          : math.max(free.left - place.left, place.right - free.right);
      // Things to tap may reach under a bar a bit, like a whole row does.
      final most = isTapped ? 0.35 : 0.1;
      if (below <= place.height * most && beside <= place.width * most) {
        continue;
      }
      // What's under a sheet or a menu doesn't count.
      final hits = HitTestResult();
      tester.binding.hitTestInView(hits, place.center, tester.view.viewId);
      if (!hits.path.any((entry) => entry.target == box)) continue;
      final words = [
        for (final text
            in find
                .descendant(
                  of: find.byElementPredicate((each) => each == element),
                  matching: find.byType(RichText),
                  matchRoot: true,
                )
                .evaluate())
          (text.widget as RichText).text.toPlainText(),
      ];
      _new.add('under the bars: ${widget.runtimeType} $words at $place');
    }
  }

  /// Looks for words and icons nearer to a side of a sheet, question or top
  /// bar than those of the others are, for buttons nearer to a side of a card
  /// than the rest, and for a sheet that starts further in.
  void _findUneven() {
    for (final sheet in find.byType(BottomSheet).evaluate()) {
      final card = tester.getRect(
        find
            .descendant(of: _this(sheet), matching: find.byType(Material))
            .first,
      );
      for (final (i, (:left, :right, :words)) in _roomBeside(
        _this(sheet),
        card,
      ).indexed) {
        if (i == 0 && _isAtTop(sheet) && (left - sheetMargin).abs() > 1) {
          _new.add('a sheet starts at $left: "$words"');
        } else if (math.min(left, right) < sheetMargin - 1) {
          _new.add('at $left and $right in a sheet: "$words"');
        }
      }
    }
    for (final bar in find.byType(NavigationToolbar).evaluate()) {
      final sides = tester.getRect(_this(bar));
      for (final (:left, :right, :words) in _roomBeside(_this(bar), sides)) {
        if (math.min(left, right) < 15) {
          _new.add('at $left and $right in a top bar: "$words"');
        }
      }
    }
    for (final question in find.byType(Dialog).evaluate()) {
      // Flutter's own to pick a date or time are laid out in their own way.
      if (question.findAncestorWidgetOfExactType<DatePickerDialog>() != null ||
          question.findAncestorWidgetOfExactType<TimePickerDialog>() != null) {
        continue;
      }
      final card = tester.getRect(
        find
            .descendant(of: _this(question), matching: find.byType(Material))
            .first,
      );
      // Its margin gets smaller as the words get bigger, as Flutter has it.
      final bigger = MediaQuery.textScalerOf(question).scale(14) / 14 - 1;
      final margin = 24 * (1 - bigger.clamp(0, 1) * 2 / 3);
      for (final (:left, :right, :words) in _roomBeside(
        _this(question),
        card,
      )) {
        if (math.min(left, right) < margin - 1) {
          _new.add('at $left and $right in a question: "$words"');
        }
      }
    }
    final framed = find.byWidgetPredicate(
      (widget) => widget is FilledButton || widget is OutlinedButton,
    );
    for (final element in framed.hitTestable().evaluate()) {
      if (element.findAncestorWidgetOfExactType<Card>() == null) continue;
      final side = _sidesOf(element);
      if (side == null || _placeOf(element).isAside) continue;
      final button = tester.getRect(
        find
            .descendant(of: _this(element), matching: find.byType(Material))
            .first,
      );
      final over = math.max(side.left - button.left, button.right - side.right);
      if (over > 1) {
        final words = _roomBeside(_this(element), button).firstOrNull?.words;
        _new.add('$over nearer to a side than the rest: "$words"');
      }
    }
  }

  /// Whether nothing in [element] is scrolled down.
  bool _isAtTop(Element element) => find
      .descendant(of: _this(element), matching: find.byType(Scrollable))
      .evaluate()
      .map((each) => ((each as StatefulElement).state as ScrollableState))
      .every(
        (each) =>
            each.position.axis == Axis.horizontal || each.position.pixels == 0,
      );

  /// Looks for buttons without a frame, boxes to tick and circles to pick
  /// right at the margin. They have room for a finger around them that isn't
  /// seen, so their icon or words would be further in than everything else.
  /// Not where a line has one at both ends, which is even too.
  void _findFurtherIn() {
    final starts = <double, String>{};
    final ends = <double, String>{};
    final buttons = find.byWidgetPredicate(
      (widget) =>
          widget is IconButton ||
          widget is TextButton ||
          widget is Checkbox ||
          widget is Radio,
    );
    for (final element in buttons.hitTestable().evaluate()) {
      if (_isFramed(element) || _placeOf(element).isAside) continue;
      final side = _sidesOf(element);
      if (side == null) continue;
      final box = tester.getRect(_this(element));
      final tip = switch (element.widget) {
        IconButton(:final tooltip) => tooltip,
        Checkbox(:final semanticLabel) => semanticLabel,
        Radio(:final value) => '$value',
        _ => _roomBeside(_this(element), box).firstOrNull?.words,
      };
      final what = '${element.widget.runtimeType} "$tip"';
      final line = box.center.dy;
      if ((box.left - side.left).abs() < 1) starts[line] = what;
      if ((box.right - side.right).abs() < 1) ends[line] = what;
    }
    for (final MapEntry(key: line, value: what) in {
      ...starts,
      ...ends,
    }.entries) {
      if (starts.containsKey(line) && ends.containsKey(line)) continue;
      _new.add('further in: $what');
    }
  }

  /// Looks for fields too near under each other: a field's name stands on its
  /// upper edge, and would run into the field above.
  void _findCrowded() {
    final fields = [
      for (final element
          in find.byType(InputDecorator).hitTestable().evaluate())
        (
          name: (element.widget as InputDecorator).decoration.labelText,
          place: tester.getRect(_this(element)),
        ),
    ];
    for (final (:name, :place) in fields) {
      if (name == null) continue;
      for (final above in fields) {
        final gap = place.top - above.place.bottom;
        final isUnder =
            place.left < above.place.right && above.place.left < place.right;
        if (isUnder && gap >= 0 && gap < 15) {
          _new.add('$gap under another field: "$name"');
        }
      }
    }
  }

  /// Whether the button [element] has a color or a line around it.
  bool _isFramed(Element element) {
    if (element.widget is Checkbox || element.widget is Radio) return false;
    final Material(:color, :shape) = tester.widget<Material>(
      find
          .descendant(of: _this(element), matching: find.byType(Material))
          .first,
    );
    return (color?.a ?? 0) > 0 ||
        shape is OutlinedBorder && shape.side != BorderSide.none;
  }

  /// Between which sides things stand on what [element] is on: a card, a
  /// box, a sheet or the page. Not in what has a frame itself, such as a
  /// field, in bars, windows, menus and grids, and not the buttons under a
  /// question.
  Rect? _sidesOf(Element element) {
    Rect? sides;
    element.visitAncestorElements((parent) {
      final double margin;
      switch (parent.widget) {
        case AppBar() ||
            FloatingWindow() ||
            OverflowBar() ||
            PopupMenuItem() ||
            InputDecorator() ||
            SegmentedButton() ||
            EvenWrap():
          return false;
        case Card():
          margin = 16;
        case Dialog() || BottomSheet():
          margin = sheetMargin;
        case Scaffold():
          sides = columnMargins(parent)
              .deflateRect(tester.getRect(_this(parent)));
          return false;
        default:
          return true;
      }
      final box = tester.getRect(
        find
            .descendant(of: _this(parent), matching: find.byType(Material))
            .first,
      );
      sides = Rect.fromLTRB(
        box.left + margin,
        box.top,
        box.right - margin,
        box.bottom,
      );
      return false;
    });
    return sides;
  }

  Finder _this(Element element) =>
      find.byElementPredicate((each) => each == element);

  /// How far each of the words and icons in sight in [finder] is from the
  /// sides of [box]. Not those in rows that scroll sideways.
  List<({double left, double right, String words})> _roomBeside(
    Finder finder,
    Rect box,
  ) {
    final found = <({double left, double right, String words})>[];
    for (final element
        in find
            .descendant(of: finder, matching: find.byType(RichText))
            .evaluate()) {
      final words = element.renderObject! as RenderBox;
      if (!words.hasSize || !words.attached) continue;
      final (:place, up: _, :isAside) = _placeOf(element);
      if (place.isEmpty || isAside) continue;
      found.add((
        left: place.left - box.left,
        right: box.right - place.right,
        words: (element.widget as RichText).text.toPlainText(),
      ));
    }
    return found;
  }

  /// Where the part of [element] in sight is, how far it can still be
  /// scrolled up, and whether it's in a row that scrolls sideways.
  ({Rect place, double up, bool isAside}) _placeOf(Element element) {
    Rect placeOf(RenderObject? box) => MatrixUtils.transformRect(
      box!.getTransformTo(null),
      Offset.zero & (box as RenderBox).size,
    );
    var place = placeOf(element.renderObject);
    var up = 0.0;
    var isAside = false;
    element.visitAncestorElements((parent) {
      if (parent case StatefulElement(:final ScrollableState state)) {
        place = place.intersect(placeOf(parent.renderObject));
        final ScrollPosition(:axis, :maxScrollExtent, :pixels) = state.position;
        if (axis == Axis.vertical) {
          up += maxScrollExtent - pixels;
        } else {
          isAside = true;
        }
      }
      return true;
    });
    return (place: place, up: up, isAside: isAside);
  }

  void _keepProblems() {
    problems.addAll([for (final problem in _new) '$_where: $problem']);
    _new.clear();
  }

  /// Lists words that are cut off or hard to read, to look at by eye.
  void _readWords(String what, ByteData pixels, int width, int height) {
    final notes = StringBuffer();
    for (final element in find.byType(RichText).evaluate()) {
      final words = element.renderObject;
      if (words is! RenderParagraph || !words.attached) continue;
      final box = MatrixUtils.transformRect(
        words.getTransformTo(null),
        Offset.zero & words.size,
      );
      final text = words.text.toPlainText();
      final style = words.text.style;
      if (text.trim().isEmpty ||
          (style?.fontFamily?.contains('Lucide') ?? false) ||
          !(Offset.zero & size).contains(box.center)) {
        continue;
      }
      // Words under a sheet or menu don't count.
      final hits = HitTestResult();
      tester.binding.hitTestInView(hits, box.center, tester.view.viewId);
      if (!hits.path.any((entry) => entry.target == words)) continue;
      if (words.didExceedMaxLines) notes.writeln('cut: "$text"');
      if (box.left < -1 || box.right > size.width + 1) {
        notes.writeln('off the screen: "$text"');
      }
      final color = style?.color;
      if (color == null) continue;
      final counts = <int, int>{};
      for (var y = math.max(0, box.top.floor()); y < box.bottom; y++) {
        for (var x = math.max(0, box.left.floor()); x < box.right; x++) {
          if (x >= width || y >= height) continue;
          final rgba = pixels.getUint32((y * width + x) * 4);
          counts[rgba] = (counts[rgba] ?? 0) + 1;
        }
      }
      if (counts.isEmpty) continue;
      final most = counts.entries.reduce((a, b) => a.value >= b.value ? a : b);
      final behind = Color(0xFF000000 | (most.key >> 8));
      final front = Color.alphaBlend(color, behind);
      final (a, b) = (front.computeLuminance(), behind.computeLuminance());
      final contrast = (math.max(a, b) + 0.05) / (math.min(a, b) + 0.05);
      final big = (style?.fontSize ?? 14) >= 24;
      if (contrast < (big ? 3 : 4.5)) {
        notes.writeln('hard to read, ${contrast.toStringAsFixed(1)}: "$text"');
      }
    }
    if (notes.isNotEmpty) {
      File('$_shots/words.txt')
          .writeAsStringSync('== $name / $what\n$notes', mode: FileMode.append);
    }
  }

  Future<bool> tap(Finder finder) async {
    if (_buttons(finder).hitTestable().evaluate().isEmpty) {
      if (_buttons(finder).evaluate().firstOrNull case final button?) {
        await Scrollable.ensureVisible(
          button,
          alignment: 0.5,
        ).timeout(Duration.zero, onTimeout: () {});
        await settle();
      }
    }
    final shown = _buttons(finder).hitTestable();
    if (shown.evaluate().isEmpty) {
      problems.add('$_where: nothing to tap for $finder');
      return false;
    }
    await tester.tap(shown.first);
    await settle();
    return true;
  }

  /// What [finder] finds now, but for the names under a notebook's icons, such
  /// as the "More" of its menu while a calculator with a "More" of its own is
  /// open. Icons are found by what they say when they're held.
  Finder _buttons(Finder finder) {
    final found = finder.evaluate().toSet();
    return find.byElementPredicate(
      (element) =>
          found.contains(element) &&
          (element.widget is! Text ||
              element.findAncestorWidgetOfExactType<NamedIcon>() == null),
    );
  }

  Future<void> go(String path) async {
    while (find.byType(ModalBarrier).hitTestable().evaluate().isNotEmpty) {
      await back();
    }
    _router.go(path);
    // A notebook that closes saves itself first.
    await wait();
  }

  /// Lets what takes real time finish.
  Future<void> wait() async {
    await settle();
    for (var i = 0; i < 10; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 50));
    }
    await settle();
  }

  Future<void> back() async {
    await tester.binding.handlePopRoute();
    await settle();
  }

  /// Scrolls the sheet or screen on top to its end, so its last parts are
  /// laid out too.
  Future<void> toEnd() async {
    final lists = find.byType(Scrollable).hitTestable();
    for (final element in lists.evaluate().toList().reversed) {
      final state = (element as StatefulElement).state as ScrollableState;
      if (state.position.axis != Axis.vertical) continue;
      if (state.position.maxScrollExtent <= 0) continue;
      state.position.jumpTo(state.position.maxScrollExtent);
      await settle();
      return;
    }
  }

  /// Scrolls the screen's first list down to [finder], or its [last] one,
  /// which isn't built while it's far off.
  Future<void> downTo(Finder finder, {bool last = false}) {
    // Tabs scroll too, sideways.
    final lists = find.byWidgetPredicate(
      (widget) =>
          widget is Scrollable &&
          axisDirectionToAxis(widget.axisDirection) == Axis.vertical,
    );
    return tester.scrollUntilVisible(
      finder,
      120,
      scrollable: last ? lists.last : lists.first,
    );
  }

  /// Opens [label] from the ⋮ menu of the notebook showing, or from the one
  /// of its page number.
  Future<bool> more(String label) async {
    final part = [
      for (final item in EditorMenuItem.values)
        if (item.label == label) item.part,
    ].single;
    if (part == EditorMenuPart.pages) {
      return await tap(find.byTooltip(part!.label)) && await choose(label);
    }
    if (!await tap(find.byTooltip('More options'))) return false;
    if (part != null) await choose(part.label);
    return choose(label);
  }

  /// Taps the button of [tool] on the toolbar, put there with + if it's not.
  Future<bool> useTool(String tool) async {
    if (find.byTooltip(tool).evaluate().isEmpty) {
      await tap(find.byTooltip('Add tools'));
      await downTo(inToolBarSheet(find.text(tool)), last: true);
      await tap(inToolBarSheet(find.text(tool)));
      await back();
    }
    return tap(find.byTooltip(tool));
  }

  /// Taps [label] in the menu on top, scrolled to first if it's not in view.
  Future<bool> choose(String label) async {
    final item = find.text(label);
    if (item.hitTestable().evaluate().isEmpty) {
      await tester.scrollUntilVisible(
        item,
        120,
        scrollable: find.byType(Scrollable).last,
      );
      await settle();
    }
    return tap(item);
  }

  Future<void> everything() async {
    await _home();
    await _plannerScreen();
    await _otherScreens();
    await _timer();
    await _notebook();
    await _twoNotebooks();
    await _scan();
    await _plannerNotebook();
    await _study();
    await _flashcards();
    await _plans();
    // The last notebook saves itself before the database closes.
    await go(Routes.notebooks);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
    _keepProblems();
  }

  Future<void> _home() async {
    // Phones have only its icon.
    final create = size.width < 600
        ? find.byTooltip('Create')
        : find.text('Create');
    await see('home');
    await tap(find.widgetWithText(ActionChip, 'Edit'));
    await see('edit labels');
    await back();
    // Tablets always have it at their side.
    if (size.shortestSide < 600) {
      await tap(find.byTooltip('Menu'));
      await see('menu');
      await toEnd();
      await see('menu, end');
    }
    await choose('Settings');
    await see('settings');
    await toEnd();
    await see('settings, end');
    await back();
    await tap(find.byTooltip('Sort'));
    await see('sort');
    await back();
    await tap(create);
    await see('create');
    await tap(find.text('New notebook'));
    await see('new notebook');
    await toEnd();
    await see('new notebook, end');
    await back();
    await tap(create);
    await tap(find.text('New planner'));
    await see('new planner');
    await toEnd();
    await see('new planner, end');
    await tap(find.byType(ListField<DateTime>));
    await see('new planner, list of months');
    await back();
    await back();
    await go(Routes.settingsPath);
    await choose('Writing and gestures');
    await see('writing and gestures');
    await tap(find.text('Writing sound'));
    await see('writing and gestures, with sound');
    await tap(find.text('Sounds'));
    await see('writing sounds');
    await tap(find.text('Calligraphy'));
    await see('calligraphy sound');
    await toEnd();
    await see('calligraphy sound, end');
    await back();
    await back();
    await toEnd();
    await see('writing and gestures, end');
    await back();
    await choose('Home screen widgets');
    await see('home screen widgets');
    await back();
    await choose('App lock');
    await see('app lock, no screen lock');
    _phoneLock.answer = PhoneLockAnswer.unlocked;
    await tap(find.text('Set a screen lock'));
    await _leaveAndComeBack();
    await tap(find.text('Lock LockIn Z'));
    await see('app lock');
    await toEnd();
    await see('app lock, end');
    _phoneLock
      ..answer = PhoneLockAnswer.cancelled
      ..comeBack();
    await see('locked');
    _phoneLock.answer = PhoneLockAnswer.unlocked;
    await tap(find.text('Unlock'));
    await back();
    await go(Routes.notebooks);
    for (final label in [
      'Move to',
      'Labels',
      'Change cover',
      'Share',
      'Rename',
    ]) {
      await tap(find.byTooltip('More options').first);
      if (label == 'Move to') await see('notebook options');
      await tap(find.text(label));
      await see('notebook, $label');
      await back();
    }
    await _coverPhoto();
    await tap(find.byTooltip('More options').first);
    await tap(find.text('Select'));
    await see('select');
    await back();
    await tap(find.byTooltip('Search'));
    await see('search');
    for (final words in ['mito', 'Not in any note']) {
      await tester.enterText(find.byType(TextField), words);
      await settle();
      await readFiles(tester);
      await see('search for $words');
    }
    await tap(find.text('Search it'));
    await see('download to read handwriting');
    await back();
    await tap(find.byTooltip('Back'));
    _opened.open(sentFile('/board.jpg', FileKind.picture));
    await see('a picture from another app');
    await tap(find.text('Add it to a notebook'));
    await see('a picture from another app, which notebook');
    await back();
  }

  /// The user goes to another app for a moment.
  Future<void> _leaveAndComeBack() async {
    const away = [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ];
    away.forEach(tester.binding.handleAppLifecycleStateChanged);
    await settle();
  }

  Future<void> _plannerScreen() async {
    await go(Routes.plannerPath);
    await see('planner');
    await toEnd();
    await see('planner, end');
    await downTo(find.textContaining('Next alarm'));
    await tap(find.textContaining('Next alarm'));
    await see('alarms');
    await toEnd();
    await see('alarms, end');
    await back();
    // All that can be wrong with them at once.
    _alarms.phone = AlarmState(
      canRing: false,
      onTime: false,
      fullScreen: false,
      volume: 0.1,
      sound: 'Default (Morning in the mountains, with birds and a brook)',
      maker: 'xiaomi',
      silenced: (
        title: 'Class: ${List.filled(7, 'Mathematics').join(' ')}',
        at: DateTime(2026, 12),
      ),
    );
    await go(Routes.notebooks);
    await go(Routes.plannerPath);
    await see('planner, alarms blocked');
    await tap(find.text("Alarms can't ring yet"));
    await see('alarms, blocked');
    await toEnd();
    await see('alarms, blocked, end');
    await back();

    /// Opens [name], which phones have in a menu.
    Future<void> open(String name) async {
      final menu = find.byTooltip('More');
      if (menu.evaluate().isEmpty) {
        await tap(find.byTooltip(name));
        return;
      }
      await tap(menu);
      await see('planner, more');
      await tap(find.text(name));
    }

    await go(Routes.notebooks);
    await go(Routes.plannerPath);
    await tap(find.text('Show them'));
    await see('planner, holidays');
    await open('Philippine holidays');
    await see('holidays');
    await choose("Eid'l Adha");
    await see('holiday');
    await back();
    await toEnd();
    await see('holidays, end');
    await back();
    await downTo(find.textContaining('Next holiday'));
    await tap(find.textContaining('Next holiday'));
    await see('planner, a holiday');
    // Off again: today may be one, and there'd be no class.
    await open('Philippine holidays');
    await tap(find.text('Show them in the calendar'));
    await see('holidays, off');
    await back();
    await go(Routes.notebooks);
    await go(Routes.plannerPath);

    await open('Categories');
    await see('kinds');
    await tap(find.text('New category'));
    await see('new kind');
    await back();
    await back();
    final device = size.shortestSide < 600 ? 'phone' : 'tablet';
    await open("Your $device's calendar");
    await see("phone's calendar");
    await tap(find.text('Show it in LockIn Z'));
    await toEnd();
    await see("phone's calendar, on");
    await tap(find.text('someone@example.com'));
    await toEnd();
    await see("phone's calendar, an account");
    await back();
    await tap(find.text('Add'));
    await see('new entry');
    await toEnd();
    await see('new entry, end');
    await tap(find.text('Ring like an alarm'));
    await see('let alarms ring on time');
    await tap(find.text('Not now'));
    _alarms.phone = const AlarmState(sound: 'Default (Argon)');
    await see('new entry, alarm');
    await tap(find.byType(ListField<Duration?>));
    await see('new entry, list of reminders');
    await back();
    await tap(find.text('All day').last);
    await toEnd();
    await see('new entry, all day alarm');
    await tap(find.byType(ListField<Duration?>));
    await see('new entry, list of days');
    await back();
    await tap(find.widgetWithText(ChoiceChip, 'No class'));
    await see('new day off');
    await toEnd();
    await see('new day off, end');
    await back();
    await see('new day off, leaving it');
    await tap(find.text("Don't save"));
    await tap(find.widgetWithText(TextButton, 'No class'));
    await see('planner, no class today');
    await tap(find.text('Undo'));
  }

  /// The class schedule's picture, with every kind of option for it.
  /// A photo on a cover, from picking it to how it looks on the home screen.
  Future<void> _coverPhoto() async {
    await tap(find.byTooltip('More options').first);
    await tap(find.text('Change cover'));
    await tap(find.text('Choose a photo'));
    await wait();
    await _open(find.byType(PlaceScreen));
    await see('move and zoom a cover photo');
    await tester.drag(find.byType(PlaceScreen), const Offset(-80, 0));
    await see('move and zoom a cover photo, moved');
    await tap(find.text('Whole photo'));
    await see('a whole photo on a cover');
    await tap(find.text('Fill the cover'));
    await tap(find.text('Done'));
    await wait();
    await see('home, a photo on a cover');
    await tap(find.byTooltip('More options').first);
    await tap(find.text('Change cover'));
    await see('change a cover with a photo');
    await back();
  }

  /// Has the photo of a beach ready for what's at [finder] to show.
  Future<void> _open(Finder finder) async {
    final context = tester.element(finder);
    await tester.runAsync(
      () => precacheImage(FileImage(File(_beach)), context),
    );
    await settle();
  }

  Future<void> _schedulePicture() async {
    // Tablets show it beside the classes.
    final tab = find.widgetWithText(Tab, 'Picture');
    if (tab.evaluate().isNotEmpty) await tap(tab);
    await see('schedule picture');
    for (final part in const [
      'Colors',
      'Background',
      'Letters',
      'Words',
      'Layout',
      'Drawings',
      'Size',
    ]) {
      await tap(find.text(part));
      await see('schedule picture, ${part.toLowerCase()}');
      await toEnd();
      await see('schedule picture, ${part.toLowerCase()}, end');
    }
    await tap(find.text('Designs'));
    await tap(find.text('Mine'));
    final menu = find.byTooltip('More for designs');
    await tap(menu);
    await see('schedule designs, more');
    await tap(find.text('Rename or delete'));
    await see('own schedule design');
    await tap(find.text('Rename'));
    await see('rename a schedule design');
    await back();
    // Where there's no room for a row of buttons, the menu has all of them.
    if (find.text('See all').evaluate().isEmpty) await tap(menu);
    await tap(find.text('See all'));
    await see('all schedule designs');
    await toEnd();
    await see('all schedule designs, end');
    await back();
    await tap(find.byTooltip('Use as wallpaper'));
    await see('use as wallpaper');
    await back();
    await tap(find.byTooltip('See the whole picture'));
    await see('whole schedule picture');
    await back();
    final viewModel = tester
        .element(find.byType(PictureTab))
        .read<ScheduleViewModel>();
    final look = viewModel.schedule!.look;
    viewModel.setLook(
      look.copyWith(
        photo: const SchedulePhoto(_beachId),
        design: look.design.copyWith(backdrop: ScheduleBackdrop.photo),
      ),
    );
    await wait();
    await tap(find.text('Background'));
    await see('schedule picture, a photo');
    await downTo(find.text('Move and zoom'), last: true);
    await tap(find.text('Move and zoom'));
    await wait();
    await see('move and zoom a schedule photo');
    await back();
    viewModel.setLook(look);
    await wait();
  }

  Future<void> _otherScreens() async {
    await go(Routes.schedulePath);
    await see('class schedule');
    await toEnd();
    await see('class schedule, end');
    // Back to its start.
    await go(Routes.notebooks);
    await go(Routes.schedulePath);
    await tap(find.text('Add classes to your calendar'));
    await see('classes in the planner');
    await toEnd();
    await see('classes in the planner, end');
    await tap(find.text('Add'));
    await see('class schedule, in the planner');
    await tap(find.text('Alarm before each class'));
    await see('class schedule, without alarms');
    await go(Routes.notebooks);
    await go(Routes.schedulePath);
    await downTo(find.byTooltip('Add a class'));
    await tap(find.byTooltip('Add a class'));
    await see('new class');
    await toEnd();
    await see('new class, end');
    await back();
    await _classesAtOnce();
    await _schedulePicture();
    for (final (name, path) in const [
      ('study time', Routes.statsPath),
      ('friends', Routes.friendsPath),
      ('look', Routes.lookPath),
      ('backup, nothing yet', Routes.backupPath),
      ('restore notebooks, no folder', Routes.phoneRestorePath),
      ('drive backup', Routes.driveBackupPath),
      ('ai usage', Routes.aiPath),
      ('recently deleted', Routes.binPath),
      ('storage', Routes.storagePath),
      ('permissions', Routes.permissionsPath),
    ]) {
      await go(path);
      await see(name);
      await toEnd();
      await see('$name, end');
    }
    await _phoneBackups();
    await _friendCodes();
    await _help();
  }

  /// Another class at the same time as the first.
  Future<void> _classesAtOnce() async {
    final viewModel = tester
        .element(find.byTooltip('Add a class'))
        .read<ScheduleViewModel>();
    await viewModel.saveClass(
      const ScheduleClass(
        id: '',
        name: 'Chess',
        meetings: [
          ClassMeeting(weekdays: {1}, start: 480, end: 570),
        ],
      ),
    );
    await wait();
    await downTo(find.text('Chess'));
    await see('class schedule, two at the same time');
    await tap(find.text('Chess'));
    await tap(find.text('Thu'));
    await tap(find.text('Save'));
    await see('two classes at the same time');
    await tap(find.text('Save anyway'));
    await viewModel.deleteClass(viewModel.schedule!.classes.last.id);
    await wait();
  }

  /// Everything the guide shows, to the one that starts with [until].
  Future<void> _guide(String what, {required String until}) async {
    for (var i = 1; ; i++) {
      await see('$what $i');
      if (find.text('Done').evaluate().isNotEmpty) break;
      await tap(find.text('Next'));
    }
    expect(find.textContaining(until), findsOneWidget);
    await tap(find.text('Done'));
  }

  /// Help, and a report with all there can be in it.
  Future<void> _help() async {
    await go(Routes.helpPath);
    await see('help');
    await toEnd();
    await see('help, end');
    await go(Routes.notebooks);
    await go(Routes.helpPath);
    await downTo(find.text('Pages and pictures'));
    await tap(find.text('Pages and pictures'));
    await see('help, a group');
    // From the top again, where the search is.
    await go(Routes.notebooks);
    await go(Routes.helpPath);
    await tester.enterText(find.byType(TextField), 'my alarm did not ring');
    await see('help, found');
    await tap(find.text('An alarm or reminder came late, or not at all'));
    await see('help, a topic');
    await toEnd();
    await see('help, a topic, end');
    await back();
    await tester.enterText(find.byType(TextField), 'qwxz');
    await see('help, nothing found');
    await tester.enterText(find.byType(TextField), 'practice');
    await settle();
    await tap(find.text('Try things out first'));
    await see('help, practice');
    await tap(find.text('Open Getting started'));
    await see('practice notebook');
    final practice = _router.state.pathParameters['id']!;
    for (final (i, page) in const ['tools', 'places'].indexed) {
      await go(Routes.notebooks);
      await go(Routes.notebookAt(practice, i + 1));
      await see('practice notebook, $page');
    }
    await go(Routes.notebooks);
    final notebooks = tester
        .element(find.byType(Scaffold).first)
        .read<NotebookRepository>();
    await whileAppRuns(tester, () => notebooks.deleteNotebook(practice));

    await go(Routes.helpPath);
    await tap(find.text('Show me around'));
    await _guide('guide', until: 'Your notebooks are here');
    await tap(find.byType(NotebookCard).first);
    await _guide('guide, notebook', until: 'The three dots');
    await go(Routes.reportPath);
    await see('report');
    await go(Routes.notebooks);
    final photo = photoWithDetails(orientation: 1);
    final picture = (
      bytes: photo,
      format: ImageFormat.jpeg,
      width: 40,
      height: 30,
    );
    _problems
      ..note(StateError('Not shown'), StackTrace.current, part: 'editor')
      ..draft = (
        kind: FeedbackKind.problem,
        words:
            'I wrote on a PDF of 300 pages from Messenger, and after a while '
            'the page went white.\n\nIt came back when I closed it.',
        pictures: [picture, picture],
      );
    await go(Routes.reportPath);
    await readFiles(tester);
    await see('report, written');
    await downTo(find.text("See what's sent"));
    await tap(find.text("See what's sent"));
    await see("report, what's sent");
    await toEnd();
    await see("report, what's sent, end");
  }

  /// The backups on this device, with all there can be on their screens.
  Future<void> _phoneBackups() async {
    final now = DateTime.now();
    BackupFile backup(int daysAgo) => BackupFile(
      name: 'LockIn Z backup 2026-12-${25 - daysAgo} (2).lockinz',
      savedAt: now.subtract(Duration(days: daysAgo)),
      size: 43210000,
    );
    NotebookFileEntry entry(String title, {bool isDeleted = false}) =>
        NotebookFileEntry(
          id: title,
          title: title,
          updatedAt: now,
          isDeleted: isDeleted,
        );
    const long = 'Understanding the Self and Mathematics in the Modern World';
    _backups
      ..current = PhoneBackupStatus(
        isOn: true,
        last: backup(1),
        size: 302470000,
        notCopied: 12,
        problem: PhoneBackupProblem.notAllowed,
      )
      ..here = FakeBackupPlace({
        for (var day = 0; day < 7; day++)
          backup(day): NotebookFileSummary(
            [
              for (var i = 1; i < 8; i++) entry('Notebook $i'),
              entry('$long, second semester, with all the handouts'),
              entry('Old drafts', isDeleted: true),
            ],
            hasSettings: true,
            filesElsewhere: 3,
          ),
      }, false);
    await go(Routes.backupPath);
    await see('backup');
    await toEnd();
    await see('backup, end');
    await go(Routes.phoneRestorePath);
    await see('restore notebooks');
    await tap(find.text('Change'));
    await see('other backups');
    await toEnd();
    await see('other backups, end');
    await back();
    await toEnd();
    await see('restore notebooks, end');
    final context = tester.element(find.byType(Scaffold).first);
    if (!context.mounted) return;
    askAboutEarlierBackup(
      context,
      EarlierBackup(savedAt: DateTime(2025, 9, 24), canRead: false),
    ).ignore();
    await see('restore your notebooks?');
    await back();
    if (!context.mounted) return;
    askAboutFilesElsewhere(context, 12).ignore();
    await see("a backup's files elsewhere");
    await back();
    _backups.here = FakeBackupPlace({
      backup(0): const NotebookFileException(NotebookFileProblem.unreadable),
    });
    await go(Routes.notebooks);
    await go(Routes.phoneRestorePath);
    await see('restore notebooks, damaged');
  }

  Future<void> _friendCodes() async {
    await go(Routes.friendsPath);
    await tap(find.text('Pick my own code'));
    await see('pick a code');
    await tester.enterText(find.byType(TextField).last, 'CATS');
    await tap(find.text('Change'));
    await see('pick a code, taken');
    await back();
    await tap(find.text('Add a friend'));
    await see('add a friend');
    await back();
    await tap(find.byTooltip('More options'));
    await see('friends menu');
    await tap(find.text('Stop sharing'));
    await see('stop sharing');
    await tap(find.widgetWithText(TextButton, 'Stop sharing'));
    await see('join friends');
    await toEnd();
    await see('join friends, end');
  }

  Future<void> _timer() async {
    await go(Routes.notebooks);
    await tap(find.byTooltip('Study timer'));
    await see('study timer');
    await tap(find.text('Timer settings'));
    await see('study timer, times');
    await tap(find.text('Timer settings'));
    await tap(find.text('Sounds'));
    await toEnd();
    await see('study timer, sounds');
    await tap(find.text('Sounds'));
    await tap(find.byTooltip('Edit subjects'));
    await see('subjects');
    await back();
    await back();
    await go(Routes.focusPath);
    await see('full screen timer');
    await tap(find.text('Background sound'));
    await see('calm sounds');
    // The user's own with the longest name there is, which has to fit at the
    // top of the full screen too.
    await tap(find.textContaining('10 hours of relaxing rain'));
    await tap(find.byTooltip(RegExp('Delete 10 hours')));
    await see('delete a sound');
    await back();
    pickFiles([XFile(soundFile(bytes: 'no sound'.codeUnits).path)]);
    await tap(find.text('Add your own'));
    await readFilesUntil(
      tester,
      () async => find.byType(ProblemText).evaluate().isNotEmpty,
    );
    await see('calm sounds, not a sound');
    await back();
    await see('full screen timer, own sound');
  }

  Future<void> _notebook() async {
    await go(Routes.notebook(_notes));
    await see('notebook');
    await tap(find.byTooltip('More options'));
    await see('notebook menu');
    await toEnd();
    await see('notebook menu, end');
    await choose('Share');
    await see('share an open notebook');
    await back();
    await tap(find.byTooltip('More options'));
    for (final part in EditorMenuPart.values) {
      if (part == EditorMenuPart.pages) continue;
      await choose(part.label);
      await see('notebook menu, ${part.label}');
      await toEnd();
      await see('notebook menu, ${part.label}, end');
      await tester.ensureVisible(find.text(part.label));
      await tap(find.text(part.label));
    }
    await back();
    // The pen is picked already, so a tap opens its options.
    for (final tool in ['Pen', 'Highlighter', 'Eraser', 'Tape', 'Shapes']) {
      final button = find.byTooltip(tool);
      await tap(button);
      if (tool != 'Pen') await tap(button);
      await see('$tool options');
      // A touch on the page only closes them.
      await tester.tapAt(size.bottomLeft(const Offset(30, -30)));
      await settle();
    }
    await tap(find.byTooltip('Pen'));
    await tap(find.byTooltip('Pages'));
    await see('menu of the pages');
    await toEnd();
    await see('menu of the pages, end');
    await back();
    for (final label in [
      'Paper',
      'Templates',
      'Add a table',
      'Stickers',
      'All pages',
      'Find in notebook',
      'Version history',
    ]) {
      if (!await more(label)) continue;
      await see(label);
      if (label == 'Find in notebook') {
        await tester.enterText(find.byType(TextField), 'Mitochondria');
        await settle();
        await readFiles(tester);
        await see('$label, found');
        await tap(find.text('Replace'));
        await see('find and replace');
        await back();
      }
      await toEnd();
      await see('$label, end');
      await back();
      await go(Routes.notebook(_notes));
    }
    await tap(find.byTooltip('Add tools'));
    await see('add tools');
    await toEnd();
    await see('add tools, end');
    await tap(find.text('Arrange'));
    await see('arrange the toolbar');
    await toEnd();
    await see('arrange the toolbar, end');
    await tap(find.text('Settings').last);
    await see('drawing settings');
    await toEnd();
    await see('drawing settings, end');
    await back();
    // With a second one, first empty and then with tools.
    final second = find.widgetWithText(SwitchListTile, 'Second toolbar');
    await tap(find.byTooltip('Add tools'));
    await tap(find.text('Arrange'));
    await downTo(second, last: true);
    await tap(second);
    await back();
    await see('second toolbar, empty');
    await tap(find.widgetWithText(TextButton, 'Add tools'));
    for (final tool in const ['Pencil', 'Laser pointer', 'Ruler']) {
      await downTo(inToolBarSheet(find.text(tool)), last: true);
      await tap(inToolBarSheet(find.text(tool)));
    }
    await see('second toolbar, adding');
    await tap(find.text('Arrange'));
    await see('second toolbar, arranging');
    await toEnd();
    await see('second toolbar, arranging, end');
    await back();
    await see('second toolbar');
    await tap(find.byTooltip('Add tools to the second toolbar'));
    await tap(find.text('Arrange'));
    await downTo(second, last: true);
    await tap(second);
    await tap(find.byTooltip('Bookmarks'));
    await see('bookmarks');
    await back();
    if (await useTool('Ruler')) {
      await see('ruler');
      await tap(find.byTooltip('Set the angle'));
      await tap(find.bySemanticsLabel('One degree more'));
      await see('ruler, its angle');
      await tap(find.byTooltip('Put the ruler away'));
    }
    if (await useTool('Protractor')) {
      await see('protractor');
      await tap(find.byTooltip('Set the angle'));
      await tap(find.text('30°'));
      await see('protractor, its arm');
      await tap(find.byTooltip('Set the angle'));
      await tap(find.byTooltip('Turn the protractor'));
      await tap(find.bySemanticsLabel('One degree more'));
      await see('protractor, turned');
      await tap(find.byTooltip('Turn the protractor'));
      await tap(find.byTooltip('Put the protractor away'));
    }
    if (await useTool('Compass')) {
      await see('compass');
      await tap(find.byTooltip('Set the radius'));
      await tap(find.bySemanticsLabel('One millimeter more'));
      await see('compass, its radius');
      await tap(find.byTooltip('Put the compass away'));
    }
    await tap(find.byTooltip('Add tools'));
    await tap(find.text('Drawing'));
    await see('replacing the toolbar');
    await tap(find.text('Replace'));
    await see('a ready-made toolbar');
    await back();
    await see('the toolbar for drawing');
    await tap(find.byTooltip('Add tools'));
    await tap(find.text('Standard'));
    await back();
    if (await useTool('Zoom window')) {
      await see('Zoom window');
      final box = tester.getRect(find.byType(ZoomBox));
      await tester.dragFrom(box.center, const Offset(60, 10));
      await settle();
      await see('Zoom window, written in');
      // At the page's end, while its top is in view.
      final frame = find.descendant(
        of: find.byType(ZoomFrameOnPage),
        matching: find.byType(Listener),
      );
      for (var i = 0; i < 6; i++) {
        await tester.dragFrom(tester.getCenter(frame), const Offset(0, 300));
        await settle();
      }
      tester.state<PageScrollerState>(find.byType(PageScroller)).showPage(0);
      await settle();
      await see('Zoom window, elsewhere');
      await tap(find.text('Bring the zoom window here'));
      await tap(find.byTooltip('Zoom window settings'));
      await see('Zoom window settings');
      await back();
      await tap(find.byTooltip('Close the zoom window'));
    }
    if (await more('Take a photo')) {
      await see('straighten a photo');
      final paint = find.byWidgetPredicate(
        (widget) =>
            widget is CustomPaint && widget.painter is StraightenPainter,
      );
      final painter =
          tester.widget<CustomPaint>(paint).painter! as StraightenPainter;
      final shown = painter.shown.shift(tester.getTopLeft(paint));
      final corner = _HandoutPhoto.page.topLeft;
      final finger = await tester.startGesture(
        shown.topLeft + Offset(corner.x * shown.width, corner.y * shown.height),
      );
      await finger.moveBy(const Offset(-12, 6));
      await see('straighten a photo, dragging a corner');
      await finger.up();
      await tap(find.text('Turn right'));
      await see('straighten a photo, turned');
      if (size.height < 500) {
        await tap(find.byTooltip('How the page looks'));
        await see('how the page looks');
      }
      // In the menu, the choice takes the tap and not its words.
      final inMenu = find.widgetWithText(
        CheckedPopupMenuItem<PageLook>,
        'White paper',
      );
      await tap(inMenu.evaluate().isEmpty ? find.text('White paper') : inMenu);
      await see('straighten a photo, white');
      await tap(find.text('Done'));
      await see('a photo on a page');
    }
    await go(Routes.notebooks);
    await go(Routes.notebook(_notes));
    await tap(find.byTooltip('Lasso'));
    final page = tester.getRect(find.byType(PageCanvas).first);
    final lasso = await tester.startGesture(page.topLeft + const Offset(8, 8));
    for (final corner in [
      page.topRight + const Offset(-8, 8),
      page.topRight + Offset(-8, page.width * 0.6),
      page.topLeft + Offset(8, page.width * 0.6),
      page.topLeft + const Offset(8, 9),
    ]) {
      await lasso.moveTo(corner);
    }
    await lasso.up();
    await see('selected ink and text');
    await tap(find.byTooltip('Copy'));
    await see('paste');
    await tap(find.byTooltip("Don't paste"));
    await tap(find.byTooltip('Pen'));
    // The box to type in, with all of its rows and a list.
    unawaited(
      showTextEditor(
        tester.element(find.byTooltip('More options')),
        text: 'Read\nWrite',
        look: const TextLook(
          lines: [
            LineLook(size: LineSize.title),
            LineLook(marker: LineMarker.checkbox, level: 3, isDone: true),
          ],
        ),
      ),
    );
    await settle();
    await tap(find.byTooltip('Symbols'));
    await see('typing with styles');
    await tap(find.byTooltip('Highlight the words'));
    await see('colors to highlight with');
    await back();
    await back();
    await more('Add a sticky note');
    await see('sticky note');
    await back();
    await more('Calculator');
    await see('calculator');
    await tap(find.text('More'));
    await see('calculator, with more buttons');
    await tap(find.text('Less'));
    await back();
    final webSearch = find.byTooltip('Web search');
    if (webSearch.evaluate().isEmpty) {
      await more('Web search');
    } else {
      await tap(webSearch);
    }
    await see('web search');
    await tap(find.byTooltip('Float over the page'));
    await see('web search, floating');
    await tap(find.byTooltip('Close web search').last);
    // The most there is in the top bar and over the pages.
    await more('Study timer');
    await tap(find.text('Start focus'));
    await tap(find.text('Pause'));
    await back();
    await see('notebook, study timer');
    await tap(find.byTooltip('Record'));
    await see('notebook, recording');
    await tap(find.byTooltip('More options'));
    await see('notebook menu, recording');
    await back();
    await tap(find.byTooltip('Stop recording'));
    await tap(find.byTooltip('Study timer'));
    await tap(find.text('Stop'));
    await back();
  }

  /// Two notebooks that share the screen, each with all of its tools.
  Future<void> _twoNotebooks() async {
    await go(Routes.notebook(_notes));
    if (await more('Split screen')) {
      await wait();
      await see('open another notebook');
      await back();
    }
    await go(Routes.notebook(_notes, beside: _planner));
    await see('two notebooks');
    Finder of(String which, Finder finder) =>
        which == 'first' ? finder.first : finder.last;
    for (final which in ['first', 'second']) {
      await tap(of(which, find.byTooltip('More options')));
      await see('two notebooks, menu of the $which');
      await toEnd();
      await see('two notebooks, menu of the $which, end');
      await back();
      await tap(of(which, find.byTooltip('Pen')));
      await see('two notebooks, pen options of the $which');
      // A touch only closes them.
      await tester.tapAt(size.bottomLeft(const Offset(30, -30)));
      await settle();
      await tap(of(which, find.byTooltip('Record')));
      await wait();
      await see('two notebooks, recording in the $which');
      await tap(
        of(which == 'first' ? 'second' : 'first', find.byTooltip('Record')),
      );
      await see('two notebooks, recording in the $which already');
      await tap(find.byTooltip('Stop recording'));
      await wait();
      await tap(find.text('Play'));
      await wait();
      await see('two notebooks, listening in the $which');
      await tap(find.byTooltip('Close player'));
    }
    // Its button stayed on the toolbar.
    if (await tap(find.byTooltip('Zoom window'))) {
      await wait();
      await see('two notebooks, zoom window');
      await tap(find.byTooltip('Close the zoom window'));
    }
    if (await more('Find in notebook')) {
      await see('two notebooks, finding');
      await go(Routes.notebook(_notes, beside: _planner));
    }
    final line = tester.getCenter(
      find.bySemanticsLabel('Room for the first notebook'),
    );
    final finger = await tester.startGesture(line);
    for (final to in [line * 0.9, line * 0.05]) {
      await finger.moveTo(to);
      await tester.pump();
    }
    await see('two notebooks, let go to close');
    await finger.moveTo(line * 1.3);
    await finger.up();
    await see('two notebooks, less room for the second');
    for (final turned in ['Put side by side', 'Put one above the other']) {
      await tap(find.byTooltip('More options'));
      final turn = find.text(turned);
      if (turn.evaluate().isEmpty) {
        await back();
        continue;
      }
      await choose(turned);
      await see('two notebooks, turned');
    }
    // As on a phone while something is typed.
    tester.view.viewInsets = FakeViewPadding(bottom: size.height * 0.4);
    await see('two notebooks, above the keyboard');
    tester.view.resetViewInsets();
    await settle();
    await go(Routes.notebooks);
  }

  Future<void> _scan() async {
    await go(Routes.notebook(_notes));
    if (!await more('Scan pages')) return;
    await see('scan pages');
    _camera.chosen = [for (var i = 1; i < 8; i++) 'IMG_$i.jpg'];
    await tap(find.text('Choose pictures'));
    await see('scanned pages');
    await toEnd();
    await see('scanned pages, end');
    await tap(find.byTooltip('Remove page 7'));
    await see('scanned pages, one removed');
    await tap(find.bySemanticsLabel('Page 6'));
    await see('a scanned page');
    await tap(find.byTooltip('Cancel'));
    await tap(find.byTooltip('Close'));
    await see('throw the pages away?');
    await tap(find.text('Discard'));

    await go(Routes.scanPath);
    _camera.chosen = ['IMG_1.jpg'];
    await tap(find.text('Choose pictures'));
    await see('a scan for a new notebook');
    await tap(find.text('Make a notebook'));
    await see('name the scanned notebook');
    await tap(find.text('Create'));
    await see('scanned notebook');
  }

  Future<void> _plannerNotebook() async {
    for (final (page, name) in const [
      (0, 'year page'),
      (1, 'month page'),
      (2, 'week page'),
      (4, 'day page'),
    ]) {
      await go(Routes.notebooks);
      await go(Routes.notebookAt(_planner, page));
      await see('planner notebook, $name');
    }
    for (final label in ['Day pages', 'Your tabs']) {
      if (!await more(label)) continue;
      await see(label);
      await toEnd();
      await see('$label, end');
      await back();
    }
    await tap(find.byTooltip('Pages'));
    await see('planner notebook, menu of the pages');
    await choose('Go to page');
    await see('go to page');
    await tester.enterText(find.byType(TextField), '12');
    await settle();
    await see('go to page, typed');
    await tap(find.text('Go'));
  }

  Future<void> _study() async {
    await go(Routes.studyPath(_notes));
    await see('study, summary');
    for (final tab in ['Flashcards', 'Quiz']) {
      await tap(find.text(tab));
      await see('study, $tab');
    }
    await go(Routes.notebooks);
    await go(Routes.flashcardsOf(_planner));
    await see('study, no flashcards yet');
  }

  /// The flashcards of all notebooks, and the reminder of those that are due.
  Future<void> _flashcards() async {
    await go(Routes.flashcardsPath);
    await see('flashcards');
    await toEnd();
    await see('flashcards, end');
    await go(Routes.notebooks);
    await go(Routes.flashcardsPath);
    _reminders
      ..allowed = false
      ..allowsWhenAsked = false
      ..exact = false;
    await tap(find.text('Remind me when cards are due'));
    await see('flashcards, no notifications');
    _reminders.allowsWhenAsked = true;
    await tap(find.text('Allow'));
    await see('flashcards, reminder on');
    await tap(find.text('Time'));
    await see('flashcards, reminder time');
    await tap(find.text('Cancel'));

    await go(Routes.notebooks);
    await go(Routes.flashcardsPath);
    await tap(find.text('Review'));
    await see('review all');
    for (var card = 0; card < 2; card++) {
      await tap(find.text('Show answer'));
      if (card == 0) await see('review all, answer');
      await tap(find.text('Easy'));
    }
    await see('review all, done');
    await tap(find.text('Remind me when cards are due'));
    await see('flashcard reminder');
    await toEnd();
    await see('flashcard reminder, end');
    await back();
    await tap(find.text('Back to cards'));
    await see('flashcards, all caught up');
  }

  /// The plans for the study tools: none, then paid ones.
  Future<void> _plans() async {
    await go(Routes.plansPath);
    await see('plans, none yet');
    _planServer.isSetUp = true;
    final plans = tester
        .element(find.byType(Scaffold).first)
        .read<PlanRepository>();
    await go(Routes.notebooks);
    await go(Routes.studyPath(_notes));
    await see('study, needs a plan');
    await go(Routes.notebooks);
    await go(Routes.settingsPath);
    await choose('Plans');
    await see('plans, to pick from');
    await toEnd();
    await see('plans, to pick from, end');

    Future<void> buy(String button, [PurchaseState? state]) async {
      await downTo(find.text(button));
      await tap(find.text(button));
      _shop.answer(state ?? PurchaseState.paid);
      await wait();
    }

    /// The screen from its top again.
    Future<void> again() async {
      await go(Routes.notebooks);
      await go(Routes.plansPath);
    }

    await again();
    _planServer.isOffline = true;
    await buy('Get Pro');
    await again();
    await see('plans, paid but not set up');
    _planServer.isOffline = false;
    await tap(find.text('Try now'));
    await wait();
    await see('plans, set up');
    await toEnd();
    await see('plans, set up, end');
    await again();
    await downTo(find.text('Yearly'));
    await tap(find.text('Yearly'));
    await see('plans, by the year');
    await go(Routes.notebooks);
    await go(Routes.studyPath(_notes));
    await tap(find.text('Quiz'));
    await tap(find.text('Make quiz'));
    await see('study, what a quiz uses');
    await back();
    // With more pages than one, it asks which.
    await go(Routes.notebooks);
    await go(Routes.studyPath(_planner));
    await tap(find.text('Quiz'));
    await tap(find.text('Make quiz'));
    await see('study, which pages');
    await tester.enterText(find.widgetWithText(TextField, 'From page'), '0');
    await see('study, no such page');
    await back();

    _planServer.use(20);
    await again();
    await see('plans, used up');
    await go(Routes.notebooks);
    await go(Routes.studyPath(_notes));
    await see('study, plan used up');
    for (final tab in ['Flashcards', 'Quiz']) {
      await tap(find.text(tab));
      await see('study, plan used up, $tab');
    }
    await go(Routes.notebooks);
    await go(Routes.plansPath);
    await buy('Get more for ₱35.00');
    await again();
    await see('plans, refilled');

    // Its last payment failed.
    await plans.told(
      MyPlan(
        plan: StudyPlan.max,
        period: PlanPeriod.year,
        pdfs: 45,
        left: 21.4,
        until: DateTime.now().add(const Duration(days: 3)),
        renews: true,
        isUnpaid: true,
      ),
    );
    await see('plans, payment late');
    await plans.told(
      MyPlan(
        plan: StudyPlan.max,
        period: PlanPeriod.month,
        pdfs: 45,
        left: 45,
        until: DateTime.now().subtract(const Duration(days: 3)),
        hasEnded: true,
      ),
    );
    await see('plans, ended');
    _shop.isSilent = true;
    await again();
    await toEnd();
    await see('plans, no shop');
  }

  /// Gives a notebook flashcards that are [due], and some due [later].
  static Future<void> _addCards(
    AppDatabase db,
    String notebookId, {
    int due = 0,
    int later = 0,
  }) async {
    final now = DateTime.now();
    for (var i = 0; i < due + later; i++) {
      final (front, back) = const [
        ('What makes most of the energy a cell uses?', 'The mitochondria.'),
        (
          'What does the endoplasmic reticulum do?',
          'It folds and moves proteins, and makes the fats that membranes are '
              'made of.',
        ),
        ('What is a gene?', 'A piece of DNA that says how to make a protein.'),
      ][i % 3];
      await db
          .into(db.flashcards)
          .insert(
            FlashcardsCompanion.insert(
              id: '$notebookId card $i',
              notebookId: notebookId,
              front: front,
              back: back,
              due: i < due
                  ? now.subtract(Duration(hours: i + 1))
                  : now.add(Duration(days: i + 1, hours: 1)),
              createdAt: now.add(Duration(milliseconds: i)),
              updatedAt: now,
            ),
          );
    }
  }

  /// Fills the app the way someone in the middle of a semester has it, with
  /// long names too.
  Future<void> _fill(AppDatabase db, AppLook look) async {
    final now = DateTime.now();
    final settings = SettingsRepository(db);
    final notebooks = NotebookRepository(db);
    await settings.setAskedForPermissions();
    await settings.setAskedAboutDrive();
    await settings.setAppLook(look);
    await settings.setFriendsAccount({
      'id': 'me',
      'name': 'Mia',
      'tag': '4821',
      'token': 'secret',
    });

    final subjects = [
      for (final (name, color, code) in const [
        ('Biology', 0xFF2E7D32, 'BIO 101'),
        ('Understanding the Self', 0xFF7B1FA2, 'GE 1'),
        ('Mathematics in the Modern World', 0xFF1E5BD8, 'GE 4'),
      ])
        await SubjectRepository(db)
            .save(Subject(id: '', name: name, color: color, code: code)),
    ];

    for (final title in ['Physics lab', 'World history', 'Thesis drafts']) {
      final notebook = await notebooks.createNotebook(title);
      if (title == 'Physics lab') await _addCards(db, notebook.id, later: 14);
    }
    final book = PlannerTemplate.book(
      start: DateTime(now.year, now.month),
      hasDays: true,
      binder: true,
      day: const DayPageLayout(parts: {...DayPart.values}),
    );
    final tabs = [
      const PlannerTab(id: 'thesis', name: 'Thesis', color: 0xFF1E5BD8),
      const PlannerTab(id: 'org', name: 'Student org', color: 0xFFD32F2F),
    ];
    _planner = (await notebooks.createNotebook(
      'My planner',
      planner: [for (final page in book.take(12)) page.withTabs(tabs)],
    )).id;
    final notes = await notebooks.createNotebook(
      'Cell biology and genetics, second semester',
    );
    _notes = notes.id;
    await _addCards(db, notes.id, due: 2, later: 3);
    final pages = PageRepository(db);
    final page = (await pages.getPages(notes.id)).single;
    await pages.setPaper({page.id}, const PagePaper(style: PaperStyle.lined));
    final strokes = [
      for (var line = 0; line < 6; line++)
        Stroke(
          id: 'line $line',
          pageId: page.id,
          tool: StrokeTool.pen,
          color: 0xFF1B1B1F,
          width: 2,
          points: [
            for (var x = 0; x < 60; x++)
              StrokePoint(
                x: 60.0 + x * 5,
                y: 90 + line * 40 + 8 * math.sin(x / 2),
                pressure: 0.5,
                time: x * 8,
              ),
          ],
          startedAt: now.toUtc(),
        ),
    ];
    final words = PageText(
      id: 'words',
      pageId: page.id,
      content: 'Mitochondria make most of the energy a cell uses.',
      fontSize: 14,
      color: 0xFF1B1B1F,
      x: 60,
      y: 400,
      width: 300,
      height: 40,
      addedAt: now.toUtc(),
    );
    await pages.applyChange(
      PageChange(addedStrokes: strokes, addedTexts: [words]),
    );
    await PageDesignRepository(db).save(
      name: 'Two columns with a summary',
      paper: const PagePaper(style: PaperStyle.lined),
      width: page.width,
      height: page.height,
      strokes: strokes,
    );

    const exam = 'exam';
    await settings.setLibrary(
      const Library()
          .withFolder(
            Folder(id: 'first', name: 'First semester', createdAt: now),
          )
          .withLabel(
            const NotebookLabel(id: exam, name: 'Exam soon', color: 0xFFD9597F),
          )
          .withNotebookLabel(notes.id, exam, true)
          .withPinned(notes.id, true)
          .withCover(notes.id, const CoverLook(color: 0xFF3F9A6B)),
    );

    var tools = await settings.toolPreferences();
    for (final (i, color) in const [0xFF1E5BD8, 0xFFD32F2F].indexed) {
      tools = tools.withFavorite(
        FavoritePen(
          id: 'pen $i',
          tool: EditorTool.pen,
          kind: StrokeTool.fountain,
          color: color,
          size: 2.5,
        ),
      );
    }
    await settings.setToolPreferences(tools);

    final planner = PlannerRepository(db);
    final today = DateTime(now.year, now.month, now.day);
    PlanItem item(
      String title,
      PlanKind kind,
      Duration at, {
      bool allDay = false,
      Repeat? repeat,
      bool done = false,
      bool alarm = false,
      String note = '',
    }) => PlanItem(
      id: '',
      title: title,
      kind: kind,
      startsAt: today.add(at),
      endsAt: allDay ? null : today.add(at + const Duration(hours: 1)),
      allDay: allDay,
      repeat: repeat,
      done: done,
      note: note,
      remindBefore: alarm ? const Duration(minutes: 30) : null,
      alarm: alarm,
      subjectId: kind.isDayOff ? null : subjects.first.id,
      createdAt: now,
      updatedAt: now,
    );
    for (final entry in [
      item(
        'Mathematics in the Modern World',
        PlanKind.lesson,
        const Duration(hours: 9),
        repeat: Repeat.weekly,
        alarm: true,
        note: 'Bring graphing paper and the problem set from last week',
      ),
      item('Lab report', PlanKind.due, const Duration(hours: 13)),
      item(
        'Return the library books',
        PlanKind.todo,
        Duration.zero,
        allDay: true,
        done: true,
      ),
      item(
        'Biology midterm exam',
        PlanKind.exam,
        const Duration(days: 5, hours: 8),
      ),
      item(
        'Semestral break',
        PlanKind.dayOff,
        const Duration(days: 2),
        allDay: true,
        repeat: Repeat(
          every: RepeatEvery.day,
          until: today.add(const Duration(days: 6)),
        ),
      ),
    ]) {
      await planner.add(entry);
    }

    final schedules = ScheduleRepository(db);
    final design = scheduleDesignOf('candy')!;
    await schedules.addDesign('Sweets for a long week of classes', design);
    await schedules.save(
      ClassSchedule(
        id: '',
        title: 'First semester',
        classes: [
          for (final (i, subject) in subjects.indexed)
            ScheduleClass(
              id: '$i',
              name: subject.name,
              code: subject.code,
              teacher: 'A. Santos',
              color: subject.color,
              meetings: [
                ClassMeeting(
                  weekdays: {1 + i, 4 + i % 2},
                  start: 480 + i * 90,
                  end: 570 + i * 90,
                  room: 'Room 20$i',
                ),
              ],
            ),
        ],
        look: ScheduleLook(design: design, heading: 'My week'),
      ),
    );

    String day(int ago) =>
        today.subtract(Duration(days: ago)).toIso8601String().substring(0, 10);
    await settings.changeStudyTimer(
      (_) => StudyTimer(
        subjectId: subjects.first.id,
        focusLog: {for (var i = 0; i < 6; i++) day(i): 2400 + i * 900},
        subjectLog: {
          for (var i = 0; i < 6; i++)
            day(i): {
              subjects[0].id: 1200,
              subjects[1].id: 900,
              subjects[2].id: 300 + i * 900,
            },
        },
      ),
    );
    final gone = await notebooks.createNotebook('Old drafts');
    await notebooks.moveToBin(gone.id);
    await VersionRepository(
      db,
      MemoryPdfStore(),
      MemoryImageStore(),
      MemoryRecordingStore(),
      inBackground: false,
    ).saveIfChanged(_notes);
    // One of every kind of thing that takes room.
    await db
        .into(db.pdfFiles)
        .insert(
          PdfFilesCompanion.insert(
            id: 'pdf',
            notebookId: gone.id,
            name: 'Lecture.pdf',
            pageCount: 1,
            createdAt: now,
            updatedAt: now,
          ),
        );
    await db
        .into(db.imageFiles)
        .insert(
          ImageFilesCompanion.insert(
            id: 'picture',
            notebookId: gone.id,
            name: 'Cell.png',
            format: ImageFormat.png,
            createdAt: now,
            updatedAt: now,
          ),
        );
    await db
        .into(db.recordings)
        .insert(
          RecordingsCompanion.insert(
            id: 'recording',
            notebookId: gone.id,
            startedAt: now,
            createdAt: now,
            updatedAt: now,
          ),
        );
    _files
      ..shared = 38000000
      ..files.addAll({
        'files/pdfs/pdf.pdf': 61000000,
        'files/images/picture.png': 24000000,
        'files/recordings/recording.m4a': 96000000,
        'files/covers/cover.png': 3200000,
      });
  }

  final _files = FakeAppFiles();

  /// A phone with something to report.
  static final _worriedPhone = DeviceFacts(
    system: 'Android 16',
    model: 'samsung SM-S938B',
    appVersion: '1.0.0 (2001)',
    updatedAt: DateTime(2026, 12, 20),
    memory: 12000000000,
    freeRoom: 900000000,
    closings: [
      (at: DateTime(2026, 12, 27, 8, 5), reason: ClosingReason.nativeCrash),
      (at: DateTime(2026, 12, 26, 20), reason: ClosingReason.noMemory),
    ],
    crashes: [
      NotedError(
        kind: 'java.lang.OutOfMemoryError',
        part: 'Android',
        places: const [
          'io.github.qwerty7605.lockin_z.OpenedFiles.copyToOwnFolder:240',
        ],
        at: DateTime(2026, 12, 27, 8, 5),
      ),
    ],
  );

  static final _friends = <String, Object?>{
    'friends': [
      // The codes tell these two apart.
      {'id': 'leo 2', 'name': 'Leo with a long name here', 'tag': 'LEO2'},
      {
        'id': 'leo',
        'name': 'Leo with a long name here',
        'tag': '1234',
        'studyingUntil': DateTime.now()
            .add(const Duration(minutes: 10))
            .millisecondsSinceEpoch,
        'subject': 'Mathematics in the Modern World',
        'today': 3600,
        'week': 7200,
        'month': 72000,
        'total': 7200,
        'day': DateTime.now().toIso8601String().substring(0, 10),
      },
    ],
    'incoming': [
      {'id': 'ana', 'name': 'Ana', 'tag': '5555'},
    ],
    'outgoing': [
      {'id': 'bo', 'name': 'Bo', 'tag': 'PH2'},
    ],
  };

  static final PhoneCalendarService _calendar = FakePhoneCalendar(
    calendars: const [
      PhoneCalendar(
        id: 'a',
        name: 'Family',
        color: 0xFF1E5BD8,
        account: 'someone@example.com',
      ),
      PhoneCalendar(
        id: 'b',
        name: 'someone@example.com',
        color: 0xFFF6BF26,
        account: 'someone@example.com',
      ),
      PhoneCalendar(
        id: 'c',
        name: 'Holidays in the Philippines',
        color: 0xFF2E7D32,
        account: 'someone@example.com',
        hiddenOnPhone: true,
      ),
      PhoneCalendar(
        id: 'd',
        name: 'A calendar with quite a long name for a phone',
        color: 0xFFD81B60,
        account: 'someone.with.a.long.address@school.example.edu.ph',
      ),
      PhoneCalendar(
        id: 'e',
        name: 'calendar_displayname_local',
        color: 0xFF546E7A,
        account: 'account_name_local',
        isLocal: true,
      ),
    ],
  );
}
