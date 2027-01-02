import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' show Rect, Size;

import 'package:drift/native.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/domain/models/text_look.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/handwriting_repository.dart';
import 'package:lockin_z/data/repositories/image_repository.dart';
import 'package:lockin_z/data/repositories/notebook_repository.dart';
import 'package:lockin_z/ui/editor/widgets/planner_print.dart';
import 'package:lockin_z/data/repositories/page_clip_repository.dart';
import 'package:lockin_z/data/repositories/page_design_repository.dart';
import 'package:lockin_z/data/repositories/page_repository.dart';
import 'package:lockin_z/data/repositories/pdf_repository.dart';
import 'package:lockin_z/data/repositories/phone_calendar_repository.dart';
import 'package:lockin_z/data/repositories/planner_repository.dart';
import 'package:lockin_z/data/repositories/recording_repository.dart';
import 'package:lockin_z/data/repositories/reminder_repository.dart';
import 'package:lockin_z/data/repositories/settings_repository.dart';
import 'package:lockin_z/data/repositories/sticker_repository.dart';
import 'package:lockin_z/data/repositories/undo_repository.dart';
import 'package:lockin_z/data/repositories/version_repository.dart';
import 'package:lockin_z/data/repositories/writing_sound_repository.dart';
import 'package:lockin_z/data/services/pdf_readings.dart';
import 'package:lockin_z/data/services/phone_calendar_service.dart';
import 'package:lockin_z/domain/models/image_drop.dart';
import 'package:lockin_z/domain/models/notebook_page.dart';
import 'package:lockin_z/domain/models/page_change.dart';
import 'package:lockin_z/domain/models/page_clip.dart';
import 'package:lockin_z/domain/models/page_image.dart';
import 'package:lockin_z/domain/models/page_text.dart';
import 'package:lockin_z/domain/models/phone_calendar.dart';
import 'package:lockin_z/domain/models/plan_item.dart';
import 'package:lockin_z/domain/models/recording.dart';
import 'package:lockin_z/domain/models/sticker.dart';
import 'package:lockin_z/domain/models/stroke.dart';
import 'package:lockin_z/domain/models/text_preferences.dart';
import 'package:lockin_z/domain/models/tool_bar_preferences.dart';
import 'package:lockin_z/domain/models/tool_bars.dart';
import 'package:lockin_z/domain/models/tool_preferences.dart';
import 'package:lockin_z/ui/editor/ink/ink_pointer.dart';
import 'package:lockin_z/ui/editor/ink/page_image_frame.dart';
import 'package:lockin_z/ui/editor/ink/text_layout.dart';
import 'package:lockin_z/ui/editor/view_models/editor_view_model.dart';
import 'package:lockin_z/ui/editor/view_models/page_ink.dart';

import '../../helpers/fonts.dart';
import '../../helpers/geometry.dart';
import '../../helpers/handwriting.dart';
import '../../helpers/images.dart';
import '../../helpers/pdf.dart';
import '../../helpers/phone_calendar.dart';
import '../../helpers/recording.dart';
import '../../helpers/reminders.dart';
import '../../helpers/writing_sound.dart';

InkPointer _finger(double x, double y, {int pointer = 1, int ms = 0}) =>
    InkPointer(
      pointer: pointer,
      kind: PointerDeviceKind.touch,
      x: x,
      y: y,
      timeStamp: Duration(milliseconds: ms),
    );

InkPointer _pen(
  double x,
  double y, {
  int pointer = 9,
  int ms = 0,
  double pressure = 0.8,
  bool wantsEraser = false,
  bool sideButton = false,
}) => InkPointer(
  pointer: pointer,
  kind: PointerDeviceKind.stylus,
  x: x,
  y: y,
  pressure: pressure,
  timeStamp: Duration(milliseconds: ms),
  wantsEraser: wantsEraser,
  sideButton: sideButton,
);

void main() {
  // For the app's font.
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase db;
  late PageRepository pages;
  late ImageRepository images;
  late MemoryImageStore imageStore;
  late StickerRepository stickers;
  late MemoryImageStore stickerStore;
  late FakePictureDecoder pictureDecoder;
  late FakeDroppedImages droppedImages;
  late FakePhoneClipboard phoneClipboard;
  late PageClipRepository clips;
  late SettingsRepository settings;
  late String notebookId;
  late List<String> registeredFonts;
  late FakeHandwritingReader handwriting;
  late FakeRecordingParts recordingParts;

  setUp(() async {
    recordingParts = FakeRecordingParts();
    registeredFonts = [];
    handwriting = FakeHandwritingReader();
    db = AppDatabase(NativeDatabase.memory());
    pages = PageRepository(db);
    imageStore = MemoryImageStore();
    pictureDecoder = FakePictureDecoder();
    droppedImages = FakeDroppedImages();
    phoneClipboard = FakePhoneClipboard();
    clips = PageClipRepository(phoneClipboard: phoneClipboard);
    images = ImageRepository(
      db,
      imageStore,
      decoder: pictureDecoder,
      droppedImages: droppedImages,
      phoneClipboard: phoneClipboard,
    );
    stickerStore = MemoryImageStore();
    stickers = StickerRepository(db, stickerStore, decoder: pictureDecoder);
    settings = SettingsRepository(db);
    notebookId = (await NotebookRepository(db).createNotebook('Biology')).id;
  });

  tearDown(() => db.close());

  EditorViewModel newEditor({
    String? notebook,
    FakePdfReader? pdfReader,
    FakePdfWriter? pdfWriter,
    MemoryPdfStore? pdfStore,
    DateTime Function()? clock,
    WritingSoundRepository? writingSound,
    PlannerRepository? plannerRepository,
    PhoneCalendarRepository? phoneCalendarRepository,
    ReminderRepository? reminderRepository,
    RecordingRepository? recordings,
  }) => EditorViewModel(
    notebookRepository: NotebookRepository(db),
    pageRepository: pages,
    pdfRepository: PdfRepository(
      db,
      pdfStore ?? MemoryPdfStore(),
      reader: pdfReader ?? FakePdfReader(),
      writer: pdfWriter ?? FakePdfWriter(),
    ),
    recordingRepository: recordings ?? recordingParts.repository(db),
    imageRepository: images,
    stickerRepository: stickers,
    fontRepository: fakeFonts(registered: registeredFonts),
    handwritingRepository: HandwritingRepository(reader: handwriting),
    settingsRepository: settings,
    writingSound: writingSound,
    plannerRepository: plannerRepository,
    phoneCalendarRepository: phoneCalendarRepository,
    reminderRepository: reminderRepository,
    designRepository: PageDesignRepository(db),
    clipRepository: clips,
    notebookId: notebook ?? notebookId,
    clock: clock,
  );

  Future<EditorViewModel> openEditor({
    String? notebook,
    FakePdfReader? pdfReader,
    FakePdfWriter? pdfWriter,
    MemoryPdfStore? pdfStore,
    DateTime Function()? clock,
    PlannerRepository? plannerRepository,
    PhoneCalendarRepository? phoneCalendarRepository,
    ReminderRepository? reminderRepository,
    RecordingRepository? recordings,
  }) async {
    final viewModel = newEditor(
      notebook: notebook,
      pdfReader: pdfReader,
      pdfWriter: pdfWriter,
      pdfStore: pdfStore,
      clock: clock,
      plannerRepository: plannerRepository,
      phoneCalendarRepository: phoneCalendarRepository,
      reminderRepository: reminderRepository,
      recordings: recordings,
    );
    addTearDown(viewModel.dispose);
    await viewModel.ready;
    return viewModel;
  }

  /// Draws a short line from (10, 10) to (30, 30) with [pointer].
  void drawLine(
    EditorViewModel viewModel,
    InkPointer Function(double x, double y, int ms) pointer,
  ) {
    viewModel
      ..pointerDown(viewModel.pages.single, pointer(10, 10, 0))
      ..pointerMove(pointer(20, 20, 8))
      ..pointerUp(pointer(30, 30, 16));
  }

  Future<int> savedStrokeCount(EditorViewModel viewModel) async {
    await viewModel.saved;
    return (await pages.getStrokes(viewModel.pages.single.pageId)).length;
  }

  /// Circles the box from [topLeft] to [bottomRight] with the lasso.
  void lassoAround(
    EditorViewModel viewModel,
    Offset topLeft,
    Offset bottomRight,
  ) {
    viewModel
      ..pointerDown(
        viewModel.pages.single,
        _finger(topLeft.dx, topLeft.dy, pointer: 7),
      )
      ..pointerMove(_finger(bottomRight.dx, topLeft.dy, pointer: 7, ms: 8))
      ..pointerMove(_finger(bottomRight.dx, bottomRight.dy, pointer: 7, ms: 16))
      ..pointerMove(_finger(topLeft.dx, bottomRight.dy, pointer: 7, ms: 24))
      ..pointerUp(_finger(topLeft.dx, topLeft.dy + 1, pointer: 7, ms: 32));
  }

  /// Drags from [from] by [by].
  void drag(EditorViewModel viewModel, Offset from, Offset by) {
    final to = from + by;
    final middle = from + by / 2;
    viewModel
      ..pointerDown(
        viewModel.pages.single,
        _finger(from.dx, from.dy, pointer: 8),
      )
      ..pointerMove(_finger(middle.dx, middle.dy, pointer: 8, ms: 8))
      ..pointerUp(_finger(to.dx, to.dy, pointer: 8, ms: 16));
  }

  test('keeps a version of the notebook as it opens, and when the app '
      'goes to the background', () async {
    var now = DateTime.now().toUtc();
    final versions = VersionRepository(
      db,
      MemoryPdfStore(),
      imageStore,
      recordingParts.store,
      clock: () => now,
    );
    final viewModel = EditorViewModel(
      notebookRepository: NotebookRepository(db),
      pageRepository: pages,
      pdfRepository: PdfRepository(db, MemoryPdfStore()),
      recordingRepository: recordingParts.repository(db),
      imageRepository: images,
      stickerRepository: stickers,
      fontRepository: fakeFonts(registered: registeredFonts),
      handwritingRepository: HandwritingRepository(reader: handwriting),
      settingsRepository: settings,
      versionRepository: versions,
      notebookId: notebookId,
    );
    addTearDown(viewModel.dispose);
    await viewModel.ready;
    Future<int> count() async =>
        (await versions.watchVersions(notebookId).first).length;
    // Saving runs in the background: wait for it, up to a few seconds.
    Future<int> countOnce(int wanted) async {
      for (var tries = 0; tries < 100 && await count() < wanted; tries++) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
      return count();
    }

    expect(await countOnce(1), 1);

    drawLine(viewModel, (x, y, ms) => _finger(x, y, ms: ms));
    await viewModel.saved;
    now = now.add(VersionRepository.gap);
    viewModel.appPaused();

    expect(await countOnce(2), 2);
  });

  test('undo still works after the notebook closes and opens again', () async {
    EditorViewModel open() => EditorViewModel(
      notebookRepository: NotebookRepository(db),
      pageRepository: pages,
      pdfRepository: PdfRepository(db, MemoryPdfStore()),
      recordingRepository: recordingParts.repository(db),
      imageRepository: images,
      stickerRepository: stickers,
      fontRepository: fakeFonts(registered: registeredFonts),
      handwritingRepository: HandwritingRepository(reader: handwriting),
      settingsRepository: settings,
      undoRepository: UndoRepository(db),
      notebookId: notebookId,
    );
    final first = open();
    await first.ready;
    drawLine(first, (x, y, ms) => _finger(x, y, ms: ms));
    drawLine(first, (x, y, ms) => _finger(x, y, ms: ms + 100));
    first.undo();
    first.dispose();
    await first.saved;

    final second = open();
    addTearDown(second.dispose);
    await second.ready;
    expect(second.canUndo, isTrue);
    expect(second.canRedo, isTrue);
    expect(await savedStrokeCount(second), 1);

    second.undo();
    expect(await savedStrokeCount(second), 0);
    expect(second.canUndo, isFalse);
    second
      ..redo()
      ..redo();
    expect(await savedStrokeCount(second), 2);
  });

  test('exports pages as they look', () async {
    final writer = FakePdfWriter();
    final viewModel = await openEditor(pdfWriter: writer);
    viewModel.setPaper(const PagePaper(style: PaperStyle.lined));
    drawLine(viewModel, (x, y, ms) => _finger(x, y, ms: ms));

    final exporting = viewModel.exportPdf();
    expect(viewModel.isExporting, isTrue);
    final path = await exporting;

    expect(path, '/exports/Biology.pdf');
    expect(viewModel.isExporting, isFalse);
    final page = writer.writes.single.pages.single;
    expect(
      (page.width, page.height),
      (NotebookPage.a4Width, NotebookPage.a4Height),
    );
    expect(page.pdf, isNull);
    // The ruled lines and the margin line.
    expect(page.paper, hasLength(2));
    expect(page.ink.single.lineWidth, isNull);
  });

  test('exports selected ink too', () async {
    final writer = FakePdfWriter();
    final viewModel = await openEditor(pdfWriter: writer);
    drawLine(viewModel, (x, y, ms) => _finger(x, y, ms: ms));
    viewModel
      ..pointerDown(viewModel.pages.single, _finger(200, 200))
      ..pointerMove(_finger(220, 200, ms: 8))
      ..pointerUp(_finger(240, 200, ms: 16))
      ..setTool(EditorTool.lasso);
    lassoAround(viewModel, const Offset(0, 0), const Offset(50, 50));
    expect(viewModel.hasSelection, isTrue);

    await viewModel.exportPdf();

    expect(writer.writes.single.pages.single.ink, hasLength(2));
  });

  test('exports the page being viewed as an image', () async {
    final writer = FakePdfWriter();
    final reader = FakePdfReader();
    final viewModel = await openEditor(pdfWriter: writer, pdfReader: reader);
    viewModel.addPage();

    final exporting = viewModel.exportPageImage();
    expect(viewModel.isExporting, isTrue);
    final path = await exporting;

    expect(path, '/exports/Biology page 2.png');
    expect(viewModel.isExporting, isFalse);
    final page = writer.writes.single.pages.single;
    expect(
      (page.width, page.height),
      (NotebookPage.a4Width, NotebookPage.a4Height),
    );
    expect(reader.opened.single.pages.single.pngScales, hasLength(1));
  });

  test('a finger stroke is shown and saved', () async {
    final viewModel = await openEditor();

    drawLine(viewModel, (x, y, ms) => _finger(x, y, ms: ms));
    await viewModel.saved;

    final stroke = (await pages.getStrokes(viewModel.pages.single.pageId))
        .single;
    expect(stroke.points.map((p) => p.x), [10, 20, 30]);
    expect(stroke.points.map((p) => p.time), [0, 8, 16]);
    expect(stroke.points.first.pressure, 0.5);
    expect(viewModel.pages.single.strokes.value, hasLength(1));
    expect(viewModel.pages.single.active.value, isEmpty);
  });

  test('pen strokes keep their pressure, even at lift-off', () async {
    final viewModel = await openEditor();
    final page = viewModel.pages.single;

    viewModel
      ..pointerDown(page, _pen(10, 10, pressure: 0.3))
      ..pointerMove(_pen(20, 20, ms: 8, pressure: 0.9))
      ..pointerUp(_pen(30, 30, ms: 16, pressure: 0));
    await viewModel.saved;

    final stroke = (await pages.getStrokes(page.pageId)).single;
    expect(stroke.points.map((p) => p.pressure), [
      closeTo(0.3, 1e-6),
      closeTo(0.9, 1e-6),
      closeTo(0.9, 1e-6),
    ]);
  });

  test('a steadied pen saves a smoother line that still starts and ends at '
      'the pen', () async {
    final viewModel = await openEditor();
    final page = viewModel.pages.single;
    viewModel.setSteadinessOf(EditorTool.pen, 1);

    // Across the page, shaking up and down with every point.
    viewModel.pointerDown(page, _pen(10, 50));
    for (var i = 1; i < 60; i++) {
      viewModel.pointerMove(
        _pen(10 + 2.0 * i, 50 + (i.isEven ? 1 : -1), ms: 4 * i),
      );
    }
    viewModel.pointerUp(_pen(130, 50, ms: 240));
    await viewModel.saved;

    final points = (await pages.getStrokes(page.pageId)).single.points;
    expect((points.first.x, points.first.y), (10, 50));
    expect((points.last.x, points.last.y), (130, 50));
    final middle = points.sublist(points.length ~/ 4, points.length * 3 ~/ 4);
    expect(
      middle.map((point) => (point.y - 50).abs()).reduce(math.max),
      lessThan(0.3),
    );
    // Other tools, and the pen once it's off, draw as before.
    expect(viewModel.steadinessOf(EditorTool.pencil), 0);
  });

  group('the writing sound', () {
    late FakeWritingSound sound;
    late EditorViewModel viewModel;

    setUp(() async {
      sound = FakeWritingSound();
      viewModel = newEditor(writingSound: WritingSoundRepository(sound));
      await viewModel.ready;
    });

    /// Writes 10 points to the right in 10 ms: at 2 points a pixel, 2000
    /// pixels a second.
    void write() {
      viewModel
        ..pointerDown(viewModel.pages.single, _pen(10, 10))
        ..pointerMove(_pen(20, 10, ms: 10))
        ..pointerUp(_pen(20, 10, ms: 20));
    }

    test('is quiet until turned on', () async {
      write();
      viewModel.dispose();

      expect(sound.events, isEmpty);
    });

    test('sounds like the tool on paper, as fast as the pen goes', () async {
      viewModel.setWritingSound(true);
      write();
      viewModel
        ..setTool(EditorTool.pencil)
        ..setWritingSoundVolume(0.3);
      write();
      // Straight lines too, as highlighting often is.
      viewModel
        ..setTool(EditorTool.highlighter)
        ..setDrawsStraight(EditorTool.highlighter, false);
      write();
      viewModel.setDrawsStraight(EditorTool.highlighter, true);
      write();
      viewModel.setTool(EditorTool.eraser);
      write();
      // Tape and shapes aren't written.
      for (final tool in [EditorTool.tape, EditorTool.shapes]) {
        viewModel.setTool(tool);
        write();
      }
      viewModel.dispose();

      expect(sound.events, [
        'open',
        ...['start ballpoint 0.7', 'move 2000', 'stop'],
        ...['start pencil 0.3', 'move 2000', 'stop'],
        ...['start highlighter 0.3', 'move 2000', 'stop'],
        ...['start highlighter 0.3', 'move 2000', 'stop'],
        ...['start eraser 0.3', 'move 2000', 'stop'],
        'close',
      ]);
    });

    test('each kind of pen and brush has its own', () async {
      viewModel.setWritingSound(true);
      for (final (tool, kinds) in [
        (EditorTool.pen, StrokeTool.penKinds),
        (EditorTool.brush, StrokeTool.brushKinds),
      ]) {
        viewModel.setTool(tool);
        for (final kind in kinds) {
          viewModel.setKind(tool, kind);
          write();
        }
      }
      viewModel.dispose();

      expect(
        [
          for (final event in sound.events)
            if (event.startsWith('start')) event.split(' ')[1],
        ],
        [
          ...['ballpoint', 'fineliner', 'fountainPen', 'quill'],
          ...['brush', 'marker'],
        ],
      );
    });

    test('sounds like what the user picked, ready before it is used', () async {
      viewModel.setWritingSound(true);
      expect(sound.prepared, {
        for (final tool in SoundingTool.values) tool.ownSound,
      });
      viewModel
        ..setWritingSoundOf(SoundingTool.ballpoint, WritingSoundKind.chalk)
        ..setWritingSoundOf(SoundingTool.pencil, null);
      write();
      viewModel.setTool(EditorTool.pencil);
      write();
      viewModel.dispose();

      // Picking one lets it be heard; picking none ends that.
      expect(sound.events, [
        ...['open', 'preview chalk 0.7', 'stop'],
        ...['start chalk 0.7', 'move 2000', 'stop'],
        'close',
      ]);
    });

    test('takes over what is picked in a notebook beside it', () async {
      viewModel.setWritingSound(true);
      final other = newEditor();
      await other.ready;
      other.setWritingSoundOf(SoundingTool.ballpoint, WritingSoundKind.crayon);
      await pumpEventQueue();
      write();

      expect(sound.prepared, contains(WritingSoundKind.crayon));
      expect(sound.events, contains('start crayon 0.7'));
      other.dispose();
      viewModel.dispose();
    });

    test('tells the speed from some hundredths of a second, not from two '
        'touches right after each other', () async {
      viewModel
        ..setWritingSound(true)
        ..pointerDown(viewModel.pages.single, _pen(10, 10));
      // A point every 2 ms, each a little off: 500 pixels a second.
      for (var i = 1; i <= 8; i++) {
        viewModel.pointerMove(_pen(10 + i / 2, 10, ms: i * 2));
      }
      viewModel
        ..pointerUp(_pen(14, 10, ms: 20))
        ..dispose();

      expect(sound.events, [
        'open',
        'start ballpoint 0.7',
        ...['move 500', 'move 500'],
        ...['stop', 'close'],
      ]);
    });

    test('ends when the line is broken off', () async {
      viewModel
        ..setWritingSound(true)
        ..setTool(EditorTool.eraser)
        ..pointerDown(viewModel.pages.single, _pen(10, 10))
        ..pointerMove(_pen(20, 10, ms: 10))
        ..pointerCancel(9)
        ..dispose();

      expect(sound.events, [
        ...['open', 'start eraser 0.7', 'move 2000', 'stop', 'close'],
      ]);
    });

    test('is quiet while recording, which would hear it', () async {
      viewModel.setWritingSound(true);
      await viewModel.startRecording();
      write();
      viewModel.setWritingSoundOf(SoundingTool.eraser, WritingSoundKind.chalk);
      expect(sound.events, ['open', 'stop']);
      await viewModel.stopRecording();
      write();

      expect(sound.events.skip(2), [
        ...['start ballpoint 0.7', 'move 2000', 'stop'],
      ]);
      viewModel.dispose();
    });

    test(
      'lets go of the sound while the app is away, and when turned off',
      () async {
        viewModel
          ..setWritingSound(true)
          ..appPaused()
          ..appResumed()
          ..setWritingSound(false)
          ..appPaused()
          ..appResumed()
          ..dispose();

        expect(sound.events, ['open', 'close', 'open', 'close']);
      },
    );

    test('stays on, at its volume', () async {
      viewModel
        ..setWritingSound(true)
        ..setWritingSoundVolume(0.4);
      await viewModel.saved;
      viewModel.dispose();

      final again = await openEditor();
      expect(again.writingSound, isTrue);
      expect(again.writingSoundVolume, 0.4);
    });
  });

  test('fingers do nothing while finger drawing is off', () async {
    final viewModel = await openEditor();
    await viewModel.setDrawWithFinger(false);

    drawLine(viewModel, (x, y, ms) => _finger(x, y, ms: ms));

    expect(await savedStrokeCount(viewModel), 0);
  });

  test('a pen landing during a finger stroke cancels it', () async {
    final viewModel = await openEditor();
    final page = viewModel.pages.single;

    viewModel
      ..pointerDown(page, _finger(50, 50)) // the side of the hand
      ..pointerDown(page, _pen(10, 10))
      ..pointerMove(_finger(60, 60, ms: 8))
      ..pointerMove(_pen(20, 20, ms: 8))
      ..pointerUp(_pen(30, 30, ms: 16))
      ..pointerUp(_finger(60, 60, ms: 20));
    await viewModel.saved;

    final stroke = (await pages.getStrokes(page.pageId)).single;
    expect(stroke.points.first.x, 10);
  });

  test('a second finger cancels a finger stroke', () async {
    final viewModel = await openEditor();
    final page = viewModel.pages.single;

    viewModel
      ..pointerDown(page, _finger(10, 10))
      ..pointerMove(_finger(20, 20, ms: 8))
      ..pointerDown(page, _finger(80, 80, pointer: 2))
      ..pointerUp(_finger(30, 30, ms: 16))
      ..pointerUp(_finger(80, 80, pointer: 2, ms: 16));

    expect(await savedStrokeCount(viewModel), 0);
    expect(page.active.value, isEmpty);
  });

  test('no finger draws until fingers together all lift', () async {
    final viewModel = await openEditor();
    final page = viewModel.pages.single;

    viewModel
      ..pointerDown(page, _finger(10, 10))
      ..pointerDown(page, _finger(80, 80, pointer: 2))
      ..pointerDown(page, _finger(150, 80, pointer: 3))
      ..pointerMove(_finger(160, 90, pointer: 3, ms: 8))
      ..pointerUp(_finger(10, 10, ms: 16))
      ..pointerUp(_finger(80, 80, pointer: 2, ms: 16))
      ..pointerMove(_finger(170, 100, pointer: 3, ms: 24))
      ..pointerUp(_finger(170, 100, pointer: 3, ms: 32));
    expect(await savedStrokeCount(viewModel), 0);

    // Then one finger draws again.
    viewModel
      ..pointerDown(page, _finger(10, 10, pointer: 4))
      ..pointerMove(_finger(40, 40, pointer: 4, ms: 8))
      ..pointerUp(_finger(40, 40, pointer: 4, ms: 16));
    expect(await savedStrokeCount(viewModel), 1);
  });

  test('the first pen turns finger drawing off, and says so once', () async {
    final viewModel = await openEditor();
    var announcements = 0;
    viewModel.onPenFirstUsed.listen((_) => announcements++);

    drawLine(viewModel, (x, y, ms) => _pen(x, y, ms: ms));
    drawLine(viewModel, (x, y, ms) => _pen(x, y, ms: ms));
    await viewModel.saved;
    await pumpEventQueue();

    expect(viewModel.drawWithFinger, isFalse);
    expect(await settings.drawWithFinger(), isFalse);
    expect(await settings.penDetected(), isTrue);
    expect(announcements, 1);
  });

  test('without a pen, picking a tool takes over from the hand', () async {
    final viewModel = await openEditor();
    await viewModel.setDrawWithFinger(false);
    expect(viewModel.handPicked, isTrue);

    viewModel.setTool(viewModel.tool);

    expect(viewModel.handPicked, isFalse);
    expect(viewModel.drawWithFinger, isTrue);
    await viewModel.saved;
    expect(await settings.drawWithFinger(), isTrue);
  });

  test('with a pen, fingers keep scrolling whatever tool is picked', () async {
    final viewModel = await openEditor();
    drawLine(viewModel, (x, y, ms) => _pen(x, y, ms: ms));

    viewModel.setTool(EditorTool.highlighter);

    expect(viewModel.drawWithFinger, isFalse);
    expect(viewModel.handPicked, isFalse);
  });

  test('a first pen shows its tool again when the hand was picked', () async {
    final viewModel = await openEditor();
    await viewModel.setDrawWithFinger(false);
    var changes = 0;
    viewModel.addListener(() => changes++);

    viewModel.pointerDown(viewModel.pages.single, _pen(10, 10));

    expect(viewModel.handPicked, isFalse);
    expect(changes, 1);
  });

  test('a cancelled pointer leaves no stroke', () async {
    final viewModel = await openEditor();
    final page = viewModel.pages.single;

    viewModel
      ..pointerDown(page, _finger(10, 10))
      ..pointerMove(_finger(20, 20, ms: 8))
      ..pointerCancel(1);

    expect(await savedStrokeCount(viewModel), 0);
    expect(page.active.value, isEmpty);
  });

  test('reopening the notebook shows its ink', () async {
    final first = await openEditor();
    drawLine(first, (x, y, ms) => _finger(x, y, ms: ms));
    await first.saved;

    final reopened = await openEditor();

    expect(reopened.pages.single.strokes.value, hasLength(1));
  });

  test('undo removes the last stroke and redo brings it back', () async {
    final viewModel = await openEditor();
    drawLine(viewModel, (x, y, ms) => _finger(x, y, ms: ms));
    expect(viewModel.canUndo, isTrue);

    viewModel.undo();
    expect(await savedStrokeCount(viewModel), 0);
    expect(viewModel.pages.single.strokes.value, isEmpty);
    expect(viewModel.canRedo, isTrue);

    viewModel.redo();
    expect(await savedStrokeCount(viewModel), 1);
    expect(viewModel.pages.single.strokes.value, hasLength(1));
  });

  test('drawing after an undo clears redo', () async {
    final viewModel = await openEditor();
    drawLine(viewModel, (x, y, ms) => _finger(x, y, ms: ms));
    viewModel.undo();

    drawLine(viewModel, (x, y, ms) => _finger(x, y, ms: ms));

    expect(viewModel.canRedo, isFalse);
    expect(await savedStrokeCount(viewModel), 1);
  });

  test('draws with the picked tool, size and color', () async {
    final viewModel = await openEditor();
    viewModel
      ..setTool(EditorTool.highlighter)
      ..setToolSize(20);

    drawLine(viewModel, (x, y, ms) => _finger(x, y, ms: ms));
    await viewModel.saved;

    final stroke = (await pages.getStrokes(viewModel.pages.single.pageId))
        .single;
    expect(stroke.tool, StrokeTool.highlighter);
    expect(stroke.width, 20);
    expect(stroke.color, EditorTool.highlighter.defaultColor);
  });

  test('a stroke keeps its tool when the tool changes mid-stroke', () async {
    final viewModel = await openEditor();
    final page = viewModel.pages.single;

    viewModel
      ..pointerDown(page, _finger(10, 10))
      ..setTool(EditorTool.brush)
      ..setToolSize(12)
      ..pointerMove(_finger(20, 20, ms: 8))
      ..pointerUp(_finger(30, 30, ms: 16));
    await viewModel.saved;

    final stroke = (await pages.getStrokes(page.pageId)).single;
    expect(stroke.tool, StrokeTool.pen);
    expect(stroke.width, EditorTool.pen.defaultSize);
  });

  test('remembers the picked tool and its size', () async {
    final first = await openEditor();
    first
      ..setTool(EditorTool.brush)
      ..setToolSize(9)
      ..setToolSize(10);
    await first.saved;

    final reopened = await openEditor();

    expect(reopened.tool, EditorTool.brush);
    expect(reopened.toolSize, 10);
  });

  test(
    'favorite pens are saved, used and deleted, and go on the bar',
    () async {
      final viewModel = await openEditor();
      viewModel
        ..setTool(EditorTool.brush)
        ..setColorOf(EditorTool.brush, 0xFF1E5BD8)
        ..setSizeOf(EditorTool.brush, 8);

      final pen = viewModel.saveFavoritePen()!;
      expect(viewModel.saveFavoritePen(), isNull, reason: 'saved already');
      expect(viewModel.favoritePens, [pen]);
      expect(viewModel.isUsingFavorite(pen), isTrue);
      expect(
        viewModel.toolBars.first.buttons.last,
        ToolBarButton.favorite(pen.id),
      );

      viewModel
        ..setTool(EditorTool.pen)
        ..setColorOf(EditorTool.brush, 0xFFD32F2F);
      expect(viewModel.isUsingFavorite(pen), isFalse);
      viewModel.useFavoritePen(pen);
      expect(viewModel.tool, EditorTool.brush);
      expect(viewModel.colorOf(EditorTool.brush), 0xFF1E5BD8);
      expect(viewModel.isUsingFavorite(pen), isTrue);

      // The eraser can't be one.
      viewModel.setTool(EditorTool.eraser);
      expect(viewModel.saveFavoritePen(), isNull);

      await viewModel.saved;
      final reopened = await openEditor();
      expect(reopened.favoritePens, [pen]);
      reopened.deleteFavoritePen(pen.id);
      expect(reopened.favoritePens, isEmpty);
      expect(
        reopened.toolBars.first.buttons,
        isNot(contains(ToolBarButton.favorite(pen.id))),
      );
    },
  );

  test('quick touches switch to a tool and back, and are kept', () async {
    final viewModel = await openEditor();
    viewModel.setTool(EditorTool.highlighter);

    viewModel.switchTool(EditorTool.eraser);
    expect(viewModel.tool, EditorTool.eraser);
    viewModel.switchTool(EditorTool.eraser);
    expect(viewModel.tool, EditorTool.highlighter);
    viewModel.switchTool(EditorTool.lasso);
    viewModel.switchToToolBefore();
    expect(viewModel.tool, EditorTool.highlighter);
    viewModel.switchToToolBefore();
    expect(viewModel.tool, EditorTool.lasso);

    expect(
      viewModel.quickTouches[QuickTouch.twoFingerTap],
      QuickTouchAction.undo,
    );
    viewModel
      ..setQuickTouch(QuickTouch.twoFingerTap, QuickTouchAction.nothing)
      ..setQuickTouch(QuickTouch.fingerHold, QuickTouchAction.eraser);
    await viewModel.saved;
    final reopened = await openEditor();
    expect(reopened.quickTouches.used, {
      QuickTouch.threeFingerTap,
      QuickTouch.fingerHold,
    });
    expect(
      reopened.quickTouches[QuickTouch.fingerHold],
      QuickTouchAction.eraser,
    );
  });

  test(
    "the tool bar's buttons keep a tool, and the picked one is on it",
    () async {
      final viewModel = await openEditor();
      viewModel.setTool(EditorTool.brush);
      const eraser = ToolBarButton.tool(EditorTool.eraser);
      const pen = ToolBarButton.tool(EditorTool.pen);
      const undo = ToolBarButton.shortcut(ToolBarShortcut.undo);

      // The brush is taken off while picked, so the first tool left is.
      viewModel.setToolBarButtons(WhichToolBar.first, [
        undo,
        eraser,
        pen,
        undo,
      ]);
      expect(viewModel.toolBars.first.buttons, [undo, eraser, pen]);
      expect(viewModel.tool, EditorTool.eraser);

      // Without a tool, nothing changes.
      viewModel.setToolBarButtons(WhichToolBar.first, [undo]);
      expect(viewModel.toolBars.first.buttons, [undo, eraser, pen]);

      await viewModel.saved;
      final reopened = await openEditor();
      expect(reopened.toolBars.first.buttons, [undo, eraser, pen]);
      expect(reopened.tool, EditorTool.eraser);
    },
  );

  test(
    'the picked tool stays picked when it moves to the second tool bar',
    () async {
      final viewModel = await openEditor();
      const eraser = ToolBarButton.tool(EditorTool.eraser);
      const pen = ToolBarButton.tool(EditorTool.pen);
      viewModel
        ..setToolBarButtons(WhichToolBar.first, [pen, eraser])
        ..setSecondToolBar(true)
        ..setTool(EditorTool.eraser)
        ..setToolBarButtons(WhichToolBar.second, [eraser]);
      expect(viewModel.toolBars.first.buttons, [pen]);
      expect(viewModel.toolBars.second.buttons, [eraser]);
      expect(viewModel.tool, EditorTool.eraser);

      // The first one keeps the pen.
      viewModel.setToolBarButtons(WhichToolBar.second, [eraser, pen]);
      expect(viewModel.toolBars.first.buttons, [pen]);

      await viewModel.saved;
      final reopened = await openEditor();
      expect(reopened.toolBars.hasSecond, isTrue);
      expect(reopened.toolBars.second.buttons, [eraser]);
      reopened.setSecondToolBar(false);
      expect(reopened.toolBars.first.buttons, [pen, eraser]);
      expect(reopened.tool, EditorTool.eraser);
    },
  );

  group('eraser', () {
    /// Draws a line along y = [y] from x = 10 to x = 210 in small moves.
    void drawLongLine(EditorViewModel viewModel, {double y = 100}) {
      viewModel.pointerDown(viewModel.pages.single, _finger(10, y));
      for (var x = 20.0; x < 210; x += 10) {
        viewModel.pointerMove(_finger(x, y, ms: x.round()));
      }
      viewModel.pointerUp(_finger(210, y, ms: 210));
    }

    /// Erases straight down across x = [x].
    void eraseDown(
      EditorViewModel viewModel,
      double x, {
      double top = 0,
      double bottom = 300,
    }) {
      viewModel
        ..pointerDown(viewModel.pages.single, _finger(x, top, pointer: 5))
        ..pointerMove(_finger(x, (top + bottom) / 2, pointer: 5, ms: 8))
        ..pointerUp(_finger(x, bottom, pointer: 5, ms: 16));
    }

    test('cuts a stroke where it passes', () async {
      final viewModel = await openEditor();
      drawLongLine(viewModel);
      viewModel.setTool(EditorTool.eraser);

      eraseDown(viewModel, 110);
      await viewModel.saved;

      final strokes = await pages.getStrokes(viewModel.pages.single.pageId);
      expect(strokes, hasLength(2));
      // The eraser's radius is 8 and the ink's half width 1.
      for (final stroke in strokes) {
        expect(stroke.points.every((p) => (p.x - 110).abs() > 8), isTrue);
      }
    });

    test('one undo brings back everything an erase took', () async {
      final viewModel = await openEditor();
      drawLongLine(viewModel);
      final page = viewModel.pages.single;
      final original = page.strokes.value.single.stroke;
      viewModel.setTool(EditorTool.eraser);

      // Rubbing along the line cuts it again with every move.
      viewModel.pointerDown(page, _finger(60, 100, pointer: 5));
      for (var x = 70.0; x <= 160; x += 10) {
        viewModel.pointerMove(_finger(x, 100, pointer: 5, ms: x.round()));
      }
      viewModel.pointerUp(_finger(160, 100, pointer: 5, ms: 170));
      expect(await savedStrokeCount(viewModel), 2);

      viewModel.undo();
      await viewModel.saved;
      final restored = (await pages.getStrokes(page.pageId)).single;
      expect(restored.id, original.id);
      expect(restored.points, hasLength(original.points.length));

      viewModel.redo();
      expect(await savedStrokeCount(viewModel), 2);
    });

    test('can remove whole strokes instead', () async {
      final viewModel = await openEditor();
      drawLongLine(viewModel, y: 100);
      drawLongLine(viewModel, y: 200);
      viewModel
        ..setTool(EditorTool.eraser)
        ..setEraseWholeStrokes(true);

      eraseDown(viewModel, 110, top: 90, bottom: 110);
      await viewModel.saved;

      final left = (await pages.getStrokes(viewModel.pages.single.pageId))
          .single;
      expect(left.points.first.y, 200);
      expect(left.points, hasLength(21));
    });

    test('a cancelled erase puts the ink back', () async {
      final viewModel = await openEditor();
      drawLongLine(viewModel);
      viewModel.setTool(EditorTool.eraser);
      final page = viewModel.pages.single;

      viewModel
        ..pointerDown(page, _finger(110, 0, pointer: 5))
        ..pointerMove(_finger(110, 300, pointer: 5, ms: 8));
      expect(page.strokes.value, hasLength(2));
      expect(page.eraser.value, isNotNull);

      viewModel.pointerCancel(5);

      expect(page.strokes.value, hasLength(1));
      expect(page.eraser.value, isNull);
      expect(await savedStrokeCount(viewModel), 1);
    });

    test("the pen's eraser end or side button erases", () async {
      final viewModel = await openEditor();
      drawLongLine(viewModel);
      final page = viewModel.pages.single;

      viewModel
        ..pointerDown(page, _pen(110, 0, wantsEraser: true))
        ..pointerMove(_pen(110, 150, ms: 8, wantsEraser: true))
        ..pointerUp(_pen(110, 300, ms: 16, wantsEraser: true));

      expect(await savedStrokeCount(viewModel), 2);
      expect(viewModel.tool, EditorTool.pen);

      viewModel
        ..pointerDown(page, _pen(150, 0, sideButton: true))
        ..pointerMove(_pen(150, 150, ms: 8, sideButton: true))
        ..pointerUp(_pen(150, 300, ms: 16, sideButton: true));
      expect(await savedStrokeCount(viewModel), 3);
    });

    test(
      'the side button uses the tool picked for it, then goes back',
      () async {
        final viewModel = await openEditor();
        final page = viewModel.pages.single;
        viewModel.setPenButton(EditorTool.highlighter);

        viewModel.pointerDown(page, _pen(20, 20, sideButton: true));
        expect(viewModel.tool, EditorTool.highlighter);
        viewModel
          ..pointerMove(_pen(120, 20, ms: 8, sideButton: true))
          ..pointerUp(_pen(220, 20, ms: 16, sideButton: true));

        expect(viewModel.tool, EditorTool.pen);
        expect(page.strokes.value.single.stroke.tool, StrokeTool.highlighter);

        viewModel
          ..setPenButton(null)
          ..pointerDown(page, _pen(20, 80, sideButton: true))
          ..pointerMove(_pen(120, 80, ms: 8, sideButton: true))
          ..pointerUp(_pen(220, 80, ms: 16, sideButton: true));
        expect(page.strokes.value.last.stroke.tool, StrokeTool.pen);
      },
    );

    test('erasing nothing adds no undo step', () async {
      final viewModel = await openEditor();
      viewModel.setTool(EditorTool.eraser);

      eraseDown(viewModel, 110);

      expect(viewModel.canUndo, isFalse);
    });
  });

  group('shapes', () {
    test('draws the picked shape with even lines', () async {
      final viewModel = await openEditor();
      viewModel
        ..setTool(EditorTool.shapes)
        ..setShape(ShapeKind.rectangle);
      final page = viewModel.pages.single;

      viewModel
        ..pointerDown(page, _finger(10, 10))
        ..pointerMove(_finger(40, 30, ms: 8))
        ..pointerUp(_finger(60, 40, ms: 16));
      await viewModel.saved;

      final stroke = (await pages.getStrokes(page.pageId)).single;
      expect(stroke.tool, StrokeTool.line);
      expect(stroke.width, EditorTool.shapes.defaultSize);
      expect(stroke.points.map((p) => (p.x, p.y)), [
        (10, 10),
        (60, 10),
        (60, 40),
        (10, 40),
        (10, 10),
      ]);
    });

    test('shows the shape while it is dragged', () async {
      final viewModel = await openEditor();
      viewModel.setTool(EditorTool.shapes);
      final page = viewModel.pages.single;

      viewModel
        ..pointerDown(page, _finger(10, 10))
        ..pointerMove(_finger(40, 30, ms: 8));

      expect(page.active.value.single.stroke.points.last.x, 40);
    });

    test('a tap draws nothing', () async {
      final viewModel = await openEditor();
      viewModel.setTool(EditorTool.shapes);
      final page = viewModel.pages.single;

      viewModel
        ..pointerDown(page, _finger(10, 10))
        ..pointerUp(_finger(10.5, 10, ms: 50));

      expect(await savedStrokeCount(viewModel), 0);
      expect(page.active.value, isEmpty);
      expect(viewModel.canUndo, isFalse);
    });
  });

  group('perfect shapes', () {
    const hold = ToolPreferences.minHoldTime;

    /// Puts a finger down and draws through [points], without lifting.
    void drawOn(EditorViewModel viewModel, List<Offset> points) {
      viewModel.pointerDown(
        viewModel.pages.single,
        _finger(points.first.dx, points.first.dy),
      );
      for (final point in points.skip(1)) {
        viewModel.pointerMove(_finger(point.dx, point.dy, ms: 8));
      }
    }

    Future<void> holdStill() =>
        Future<void>.delayed(hold + const Duration(milliseconds: 60));

    List<Offset> shakyLine() => [
      for (var i = 0; i <= 20; i++) Offset(20.0 + i * 10, 100.0 + i % 2),
    ];

    List<Offset> roughCircle() => [
      for (var i = 0; i <= 40; i++)
        const Offset(200, 200) +
            Offset.fromDirection(i / 41 * 2 * math.pi, 50 + (i % 3) * 1.5),
    ];

    /// The shape just made, which stays selected.
    Stroke madeShape(EditorViewModel viewModel) =>
        viewModel.pages.single.selection.value!.strokes.single.stroke;

    Future<EditorViewModel> openHolding() async =>
        (await openEditor())..setHoldTime(hold);

    test('holding still makes a circle perfect, in one undo step', () async {
      final viewModel = await openHolding();

      drawOn(viewModel, roughCircle());
      await holdStill();
      viewModel.pointerUp(_finger(251, 195, ms: 900));

      final circle = madeShape(viewModel);
      expect(circle.tool, StrokeTool.line);
      final from = Offset(circle.points.first.x, circle.points.first.y);
      final across = Offset(circle.points[36].x, circle.points[36].y);
      final center = (from + across) / 2;
      expect(center, offsetNear(const Offset(200, 200), tolerance: 3));
      for (final point in circle.points) {
        expect(
          (Offset(point.x, point.y) - center).distance,
          closeTo((from - center).distance, 1e-6),
        );
      }

      viewModel.undo();
      expect(await savedStrokeCount(viewModel), 0);
    });

    test('holding makes highlights straight and level, still '
        'highlighter', () async {
      final viewModel = await openHolding();
      viewModel.setTool(EditorTool.highlighter);

      drawOn(viewModel, shakyLine());
      await holdStill();
      viewModel.pointerUp(_finger(220, 100, ms: 900));

      final line = madeShape(viewModel);
      expect(line.tool, StrokeTool.highlighterLine);
      expect(line.width, EditorTool.highlighter.defaultSize);
      expect(line.points, hasLength(2));
      expect(line.points.first.y, line.points.last.y);
    });

    test('dragging on after it snaps moves the end of the line', () async {
      final viewModel = await openHolding();

      drawOn(viewModel, shakyLine());
      await holdStill();
      viewModel
        ..pointerMove(_finger(220, 200, ms: 800))
        ..pointerUp(_finger(220, 260, ms: 900));

      final line = madeShape(viewModel);
      expect((line.points.last.x, line.points.last.y), (220, 260));
    });

    test('a perfect shape stays selected, and stretches with the pen '
        'before lifting', () async {
      final viewModel = await openHolding();

      drawOn(viewModel, roughCircle());
      await holdStill();
      // Held at the right of the circle, then pulled further right.
      viewModel
        ..pointerMove(_finger(300, 195, ms: 800))
        ..pointerUp(_finger(300, 195, ms: 900));

      final page = viewModel.pages.single;
      final circle = page.selection.value!.strokes.single.stroke;
      final xs = [for (final point in circle.points) point.x];
      final ys = [for (final point in circle.points) point.y];
      final width = xs.reduce(math.max) - xs.reduce(math.min);
      final height = ys.reduce(math.max) - ys.reduce(math.min);
      expect(width, greaterThan(height + 40));

      // Writing inside it draws, rather than moving it.
      drawOn(viewModel, const [Offset(200, 200), Offset(215, 210)]);
      viewModel.pointerUp(_finger(220, 212, ms: 200));
      expect(page.selection.value, isNull);
      expect(page.strokes.value, hasLength(2));
    });

    test('strokes stay as drawn without a hold, or with it off', () async {
      final viewModel = await openHolding();

      drawOn(viewModel, roughCircle());
      viewModel.pointerUp(_finger(251, 195, ms: 300));
      viewModel.setHoldForShapes(false);
      drawOn(viewModel, roughCircle());
      await holdStill();
      viewModel.pointerUp(_finger(251, 195, ms: 900));

      expect(
        [
          for (final rendered in viewModel.pages.single.strokes.value)
            rendered.stroke.tool,
        ],
        [StrokeTool.pen, StrokeTool.pen],
      );
    });

    test('a second finger while holding cancels the stroke for good', () async {
      final viewModel = await openHolding();

      drawOn(viewModel, shakyLine());
      viewModel.pointerDown(
        viewModel.pages.single,
        _finger(10, 10, pointer: 2),
      );
      await holdStill();

      expect(viewModel.pages.single.active.value, isEmpty);
      expect(await savedStrokeCount(viewModel), 0);
    });

    test('a tool set to straight lines draws only those', () async {
      final viewModel = await openEditor();
      viewModel
        ..setTool(EditorTool.highlighter)
        ..setDrawsStraight(EditorTool.highlighter, true);

      drawOn(viewModel, const [Offset(20, 100), Offset(90, 160)]);
      viewModel.pointerUp(_finger(220, 104, ms: 300));

      final line = viewModel.pages.single.strokes.value.single.stroke;
      expect(line.tool, StrokeTool.highlighterLine);
      expect(
        [for (final p in line.points) (p.x, p.y)],
        [(20, 100), (220, 100)],
      );
      // The pen still draws freely.
      expect(viewModel.drawsStraight(EditorTool.pen), isFalse);
    });

    test('tape gets round ends, and selected tape can change them', () async {
      final viewModel = await openEditor();
      viewModel
        ..setTool(EditorTool.tape)
        ..setTapeRoundEnds(1);

      drawOn(viewModel, const [Offset(20, 100), Offset(90, 100)]);
      viewModel.pointerUp(_finger(220, 100, ms: 300));
      final page = viewModel.pages.single;
      final strip = page.strokes.value.single.stroke;
      expect(strip.roundEnds, 1);

      viewModel.setTool(EditorTool.lasso);
      drawOn(viewModel, const [
        Offset(0, 60),
        Offset(260, 60),
        Offset(260, 140),
        Offset(0, 140),
        Offset(0, 61),
      ]);
      viewModel.pointerUp(_finger(0, 60, ms: 400));
      expect(viewModel.selectionRoundEnds, 1);

      viewModel.setSelectionRoundEnds(0);
      expect(viewModel.selectionRoundEnds, 0);
      viewModel.clearSelection();
      expect(page.strokes.value.single.stroke.roundEnds, 0);
      viewModel.undo();
      expect(page.strokes.value.single.stroke.roundEnds, 1);
    });

    test('straight tape keeps its pattern', () async {
      final viewModel = await openEditor();
      viewModel
        ..setTool(EditorTool.tape)
        ..setDrawsStraight(EditorTool.tape, true)
        ..setTapePattern(TapePattern.cats);

      drawOn(viewModel, const [Offset(20, 100), Offset(90, 160)]);
      viewModel.pointerUp(_finger(220, 104, ms: 300));

      final strip = viewModel.pages.single.strokes.value.single.stroke;
      expect(strip.tool, StrokeTool.washi);
      expect(strip.pattern, 'cats');
    });
  });

  group('typed text', () {
    /// Opens a page with "Mitosis" at (50, 100), as wide as 200 points.
    Future<EditorViewModel> openWithText({
      String content = 'Mitosis',
      String? font,
      FakePdfWriter? pdfWriter,
    }) async {
      final page = (await pages.getPages(notebookId)).single;
      final text = fitted(
        PageText(
          id: 'text',
          pageId: page.id,
          content: content,
          font: font,
          fontSize: 20,
          color: 0xFF000000,
          x: 50,
          y: 100,
          width: 200,
          height: 1,
          addedAt: DateTime.utc(2026, 12, 17),
        ),
      );
      await pages.applyChange(PageChange(addedTexts: [text]));
      final viewModel = await openEditor(pdfWriter: pdfWriter);
      viewModel.setTool(EditorTool.lasso);
      return viewModel;
    }

    void tapText(EditorViewModel viewModel) => viewModel
      ..pointerDown(viewModel.pages.single, _finger(60, 110))
      ..pointerUp(_finger(60, 110));

    PageText textOf(EditorViewModel viewModel) =>
        viewModel.pages.single.texts.value.single;

    test('a tap or a lasso around it selects it', () async {
      final viewModel = await openWithText();
      expect(textOf(viewModel).height, 26);

      tapText(viewModel);
      expect(viewModel.selectedText?.content, 'Mitosis');
      expect(viewModel.selectedImage, isNull);
      expect(viewModel.canSaveSticker, isTrue);
      viewModel.clearSelection();
      expect(viewModel.selectedText, isNull);

      viewModel
        ..pointerDown(viewModel.pages.single, _finger(40, 90))
        ..pointerMove(_finger(260, 90))
        ..pointerMove(_finger(260, 140))
        ..pointerUp(_finger(40, 140));
      expect(viewModel.selectedText?.content, 'Mitosis');
    });

    test('goes into stickers, and back onto pages', () async {
      final viewModel = await openWithText(font: 'google:Lora');
      tapText(viewModel);
      final before = textOf(viewModel);
      await viewModel.saveSticker();

      final sticker = (await stickers.stickers()).single;
      final saved = sticker.texts.single;
      expect(
        (saved.content, saved.font, saved.fontSize, saved.x, saved.y),
        ('Mitosis', 'google:Lora', 20, 0, 0),
      );
      expect((sticker.width, sticker.height), (before.width, before.height));

      final page = viewModel.pages.single;
      await viewModel.addSticker(page, sticker, center: const Offset(300, 400));
      final added = page.texts.value.last;
      expect(page.texts.value, hasLength(2));
      expect((added.content, added.font), ('Mitosis', 'google:Lora'));
      expect(added.frame.center.dx, closeTo(300, 0.5));
      expect(viewModel.selectedText?.id, added.id);
      viewModel.undo();
      expect(page.texts.value, hasLength(1));
    });

    test('is edited, recolored and resized, each undone alone', () async {
      final viewModel = await openWithText();
      tapText(viewModel);

      viewModel
        ..editText('Mitosis\nMeiosis')
        ..recolorSelection(0xFFD32F2F)
        ..resizeText(4);

      final text = textOf(viewModel);
      expect(
        (text.content, text.color, text.fontSize, text.y),
        ('Mitosis\nMeiosis', 0xFFD32F2F, 24, 100),
      );
      expect(text.height, moreOrLessEquals(2 * 24 * 1.3, epsilon: 0.5));
      viewModel.undo();
      expect(textOf(viewModel).fontSize, 20);
      viewModel.undo();
      expect(textOf(viewModel).color, 0xFF000000);
      viewModel.undo();
      expect(textOf(viewModel).content, 'Mitosis');
      await viewModel.saved;
      final page = viewModel.pages.single.pageId;
      expect((await pages.getTexts(page)).single.content, 'Mitosis');
    });

    test('emptied text is deleted', () async {
      final viewModel = await openWithText();
      tapText(viewModel);
      viewModel.editText('  ');
      expect(viewModel.pages.single.texts.value, isEmpty);
      expect(viewModel.hasSelection, isFalse);
    });

    test('a side wraps its lines elsewhere, and leaves its letters', () async {
      // Every letter is as wide as the font size in tests.
      final viewModel = await openWithText(content: 'abcd efgh');
      tapText(viewModel);

      viewModel
        ..pointerDown(viewModel.pages.single, _finger(254, 113))
        ..pointerUp(_finger(154, 113));

      final text = textOf(viewModel);
      expect(text.width, closeTo(100, 1));
      expect((text.fontSize, text.x), (20, 50));
      expect(text.height, 52);
      expect(text.y, closeTo(100, 0.01));
    });

    test('a font is loaded when it opens, and when it is picked', () async {
      final viewModel = await openWithText(font: 'google:Kalam');
      await pumpEventQueue();
      expect(registeredFonts, ['google:Kalam']);

      tapText(viewModel);
      viewModel.setTextFont('google:Caveat');
      await pumpEventQueue();

      expect(registeredFonts, ['google:Kalam', 'google:Caveat']);
      expect(textOf(viewModel).font, 'google:Caveat');
      viewModel.setTextFont(null);
      expect(textOf(viewModel).font, isNull);
    });

    test('is exported as text, each word where it shows', () async {
      final writer = FakePdfWriter();
      final viewModel = await openWithText(
        content: 'to be\nornottobeornot',
        pdfWriter: writer,
      );

      await viewModel.exportPdf();

      final page = writer.writes.single.pages.single;
      final text = page.texts.single;
      expect(page.images, isEmpty);
      final [to, be, ...letters] = text.words;
      expect((to.text, to.x), ('to', 50));
      expect((be.text, be.x), ('be', 110));
      expect(to.baseline, be.baseline);
      expect(to.baseline, inInclusiveRange(110, 126));
      // Too long for a line, so letter by letter.
      expect(letters.map((word) => word.text).join(), 'ornottobeornot');
      expect({for (final word in letters) word.baseline}, hasLength(2));
    });

    test('text its font can\'t show is exported as a picture', () async {
      final writer = FakePdfWriter();
      final viewModel = await openWithText(content: '有丝分裂', pdfWriter: writer);

      await viewModel.exportPdf();

      final page = writer.writes.single.pages.single;
      expect(page.texts, isEmpty);
      expect(page.images.single.bytes, isNotEmpty);
    });
  });

  group('handwriting to text', () {
    /// Writes two lines, a highlight and a shape, and selects them all.
    Future<EditorViewModel> openWritten() async {
      final viewModel = await openEditor();
      viewModel.setToolColor(0xFF1565C0);
      for (final y in [100.0, 150.0]) {
        for (final x in [50.0, 80.0]) {
          drag(viewModel, Offset(x, y), const Offset(20, 30));
        }
      }
      viewModel.setTool(EditorTool.highlighter);
      drag(viewModel, const Offset(50, 115), const Offset(50, 0));
      viewModel.setTool(EditorTool.shapes);
      drag(viewModel, const Offset(50, 190), const Offset(50, 10));
      viewModel
        ..setTool(EditorTool.lasso)
        ..pointerDown(viewModel.pages.single, _finger(20, 60))
        ..pointerMove(_finger(300, 60))
        ..pointerMove(_finger(300, 260))
        ..pointerMove(_finger(20, 260))
        ..pointerUp(_finger(20, 260));
      return viewModel;
    }

    test('reads only the writing, line by line', () async {
      handwriting.answers.addAll(['Cell', 'division']);
      final viewModel = await openWritten();

      expect(viewModel.canConvert, isTrue);
      expect(await viewModel.readHandwriting(), 'Cell\ndivision');

      expect(
        [for (final line in handwriting.lines) line.strokes.length],
        [2, 2],
      );
      expect(handwriting.before, ['', 'Cell']);
      expect(handwriting.languages, {'en'});
    });

    test('puts text where the writing was, in one undo step', () async {
      final viewModel = await openWritten();
      viewModel
        ..setDefaultFont('google:Caveat')
        ..convertHandwriting('Cell\ndivision ');

      final page = viewModel.pages.single;
      final text = page.texts.value.single;
      expect(viewModel.selectedText?.id, text.id);
      expect(
        (text.content, text.font, text.color),
        ('Cell\ndivision', 'google:Caveat', 0xFF1565C0),
      );
      expect((text.x, text.y), (50, 100));
      expect(text.fontSize, closeTo(24, 0.01));
      // Wider than the writing, so "division" doesn't wrap.
      expect(text.width, closeTo(8 * 24 + 1, 0.1));
      expect(text.height, closeTo(2 * 24 * 1.3, 0.5));
      // The highlight and the shape stay.
      expect(
        {for (final stroke in page.allStrokes) stroke.stroke.tool},
        {StrokeTool.highlighter, StrokeTool.line},
      );
      await viewModel.saved;
      expect(await pages.getStrokes(page.pageId), hasLength(2));
      expect(await pages.getTexts(page.pageId), hasLength(1));

      viewModel.undo();
      expect(page.texts.value, isEmpty);
      expect(page.allStrokes, hasLength(6));
      await viewModel.saved;
      expect(await pages.getStrokes(page.pageId), hasLength(6));
    });

    test('remembers the language and the font', () async {
      final viewModel = await openEditor();
      viewModel
        ..setHandwritingLanguage('fil-Latn')
        ..setDefaultFont('google:Kalam');
      await viewModel.saved;

      final reopened = await openEditor();
      expect(reopened.textPreferences.language, 'fil-Latn');
      expect(reopened.textPreferences.font, 'google:Kalam');
      await reopened.downloadHandwriting();
      expect(await reopened.canReadHandwriting(), isTrue);
      expect(handwriting.ready, contains('fil-Latn'));
    });

    test('only handwriting can be read', () async {
      final viewModel = await openEditor();
      viewModel.setTool(EditorTool.highlighter);
      drag(viewModel, const Offset(50, 100), const Offset(50, 0));
      viewModel
        ..setTool(EditorTool.lasso)
        ..pointerDown(viewModel.pages.single, _finger(20, 60))
        ..pointerMove(_finger(300, 60))
        ..pointerMove(_finger(300, 260))
        ..pointerMove(_finger(20, 260))
        ..pointerUp(_finger(20, 260));
      expect(viewModel.hasSelection, isTrue);
      expect(viewModel.canConvert, isFalse);
    });
  });

  group('the text tool', () {
    test('a tap asks for text, and it goes there', () async {
      final viewModel = await openEditor();
      final wanted = <({PageInk page, Offset at, PageText? text})>[];
      final listening = viewModel.onTextWanted.listen(wanted.add);
      addTearDown(listening.cancel);
      viewModel
        ..setTool(EditorTool.text)
        ..setToolSize(20)
        ..setToolColor(0xFFD32F2F);
      final page = viewModel.pages.single;
      viewModel
        ..pointerDown(page, _finger(100, 200))
        ..pointerMove(_finger(101, 200))
        ..pointerUp(_finger(101, 200));
      await pumpEventQueue();

      expect(wanted.single.at, const Offset(100, 200));
      expect(wanted.single.text, isNull);
      viewModel.addTypedText(page, wanted.single.at, 'Krebs cycle\n');
      final text = page.texts.value.single;
      expect(
        (text.content, text.fontSize, text.color, text.x),
        ('Krebs cycle', 20, 0xFFD32F2F, 100),
      );
      expect(text.y + 20 * 1.3 / 2, closeTo(200, 0.01));
      expect(viewModel.selectedText?.id, text.id);
      await viewModel.saved;
      expect(await pages.getTexts(page.pageId), hasLength(1));

      // Tapping it again offers to change it.
      viewModel
        ..clearSelection()
        ..pointerDown(page, _finger(110, 200))
        ..pointerUp(_finger(110, 200));
      await pumpEventQueue();
      expect(wanted.last.text?.id, text.id);
      expect(viewModel.selectedText?.id, text.id);
    });

    test(
      "text from elsewhere goes in the middle, in the text tool's look",
      () async {
        final viewModel = await openEditor();
        viewModel
          ..setTool(EditorTool.text)
          ..setToolSize(20)
          ..setToolColor(0xFFD32F2F)
          // Picked tools don't matter.
          ..setTool(EditorTool.pen);
        final page = viewModel.pages.single;
        final middle = Offset(page.width / 2, page.height / 2);

        viewModel.addTextBlock(page, middle, 'The Krebs cycle makes ATP. \n');

        final text = page.texts.value.single;
        expect(
          (text.content, text.fontSize, text.color),
          ('The Krebs cycle makes ATP.', 20, 0xFFD32F2F),
        );
        expect(text.frame.center.dx, closeTo(middle.dx, 0.01));
        expect(text.frame.center.dy, closeTo(middle.dy, 0.01));
        expect(viewModel.selectedText?.id, text.id);
        viewModel.undo();
        expect(page.texts.value, isEmpty);

        // Long text wraps, and stays on the page.
        final long = List.filled(25, 'mitochondria').join(' ');
        expect(viewModel.addTextBlock(page, const Offset(10, 10), long), '');
        final wrapped = page.texts.value.single;
        expect(wrapped.width, closeTo(page.width * 0.8, 0.01));
        expect(wrapped.x, greaterThanOrEqualTo(0));
        expect(wrapped.y, 0);
        expect(wrapped.height, greaterThan(20 * 1.3 * 10));

        expect(viewModel.addTextBlock(page, middle, '  \n '), '');
        expect(page.texts.value, hasLength(1));
      },
    );

    test('text from elsewhere goes under what is there, not over it', () async {
      final viewModel = await openEditor();
      final page = viewModel.pages.single;
      final middle = Offset(page.width / 2, page.height / 2);
      for (final sum in ['1+1 = 2', '2+2 = 4', '3+3 = 6']) {
        viewModel.addTextBlock(page, middle, sum);
      }
      final tops = [for (final text in page.texts.value) text.bounds.top];
      final height = page.texts.value.first.height;
      expect(tops[1], closeTo(tops[0] + height, 0.01));
      expect(tops[2], closeTo(tops[1] + height, 0.01));

      // Beside them it goes where it was put.
      viewModel.addTextBlock(page, const Offset(60, 60), 'Biology');
      expect(page.texts.value.last.frame.center.dy, closeTo(60, 0.01));

      // Where there's no room under them, it's over them.
      final foot = Offset(page.width / 2, page.height);
      viewModel
        ..addTextBlock(page, foot, 'End')
        ..addTextBlock(page, foot, 'The end');
      final last = page.texts.value.last;
      expect(last.bounds.bottom, closeTo(page.height, 0.01));
    });

    test('text the page has no room for goes on pages after it', () async {
      final viewModel = await openEditor();
      viewModel
        ..setPaper(const PagePaper(style: PaperStyle.grid))
        ..setTool(EditorTool.text)
        ..setToolSize(20);
      final page = viewModel.pages.single;
      final lines = [for (var i = 1; i <= 100; i++) 'Line $i'];

      final rest = viewModel.addTextBlock(
        page,
        Offset(page.width / 2, page.height / 2),
        lines.join('\n'),
      );
      final start = page.texts.value.single;
      expect(start.height, lessThanOrEqualTo(page.height * 0.9));
      expect(rest, isNotEmpty);
      // Another page is in view by the time the rest is wanted.
      viewModel.addPage();
      expect(viewModel.currentPage, 1);

      expect(viewModel.addPagesOfText(page, rest), (first: 1, count: 3));
      expect(viewModel.hasSelection, isFalse);

      expect(viewModel.pages, hasLength(5));
      expect([
        for (final page in viewModel.pages.take(4))
          ...page.texts.value.single.content.split('\n'),
      ], lines);
      expect(viewModel.pages.last.texts.value, isEmpty);
      expect(viewModel.pages[2].paper.style, PaperStyle.grid);
      await viewModel.saved;
      expect(await pages.getPages(notebookId), hasLength(5));

      // Each page's text is an undo step.
      viewModel.undo();
      expect(viewModel.pages[3].texts.value, isEmpty);
      expect(viewModel.pages[2].texts.value, isNotEmpty);
    });

    test('a drag is no tap, and nothing is no text', () async {
      final viewModel = await openEditor();
      final wanted = [];
      final listening = viewModel.onTextWanted.listen(wanted.add);
      addTearDown(listening.cancel);
      viewModel.setTool(EditorTool.text);
      final page = viewModel.pages.single;
      viewModel
        ..pointerDown(page, _finger(100, 200))
        ..pointerMove(_finger(160, 260))
        ..pointerUp(_finger(160, 260))
        ..addTypedText(page, const Offset(10, 10), '  \n ');
      await pumpEventQueue();

      expect(wanted, isEmpty);
      expect(page.texts.value, isEmpty);
    });

    test('a tap ticks a checkbox, which can be undone', () async {
      final viewModel = await openEditor();
      final page = viewModel.pages.single;
      viewModel
        ..setTool(EditorTool.text)
        ..setToolSize(20)
        ..addTypedText(
          page,
          const Offset(100, 200),
          'Read\nWrite',
          look: TextLook(
            lines: List.filled(2, const LineLook(marker: LineMarker.checkbox)),
          ),
        )
        ..clearSelection()
        ..setTool(EditorTool.pen);
      final text = page.texts.value.single;
      final laidOut = LaidOutText(text);
      final box = laidOut.signs.last.box.center + text.frame.topLeft;
      laidOut.dispose();
      List<bool> ticked() => [
        for (final line in page.texts.value.single.look!.lines) line.isDone,
      ];

      viewModel
        ..pointerDown(page, _pen(box.dx, box.dy))
        ..pointerUp(_pen(box.dx, box.dy, ms: 50));
      await viewModel.saved;

      expect(ticked(), [false, true]);
      expect(page.strokes.value, isEmpty);
      final saved = (await pages.getTexts(page.pageId)).single;
      expect(saved.look!.lines.last.isDone, isTrue);

      viewModel.undo();
      expect(ticked(), [false, false]);

      // What it says isn't its checkbox.
      viewModel
        ..pointerDown(page, _pen(box.dx + 30, box.dy))
        ..pointerUp(_pen(box.dx + 30, box.dy, ms: 50));
      expect(ticked(), [false, false]);
    });

    test('text near the right edge moves left to fit', () async {
      final viewModel = await openEditor();
      viewModel.setTool(EditorTool.text);
      final page = viewModel.pages.single;
      viewModel.addTypedText(page, Offset(page.width - 5, 100), 'Mitochondria');

      final text = page.texts.value.single;
      expect(text.x + text.width, lessThanOrEqualTo(page.width + 0.01));
      expect(text.height, closeTo(16 * 1.3, 0.5));
    });
  });

  group('writing turns into text by itself', () {
    /// Opens the notebook with it on, with the shortest pause.
    Future<EditorViewModel> openAuto() async {
      final viewModel = await openEditor();
      viewModel
        ..setAutoText(true)
        ..setAutoTextPause(TextPreferences.minPause);
      return viewModel;
    }

    Future<void> pause() =>
        Future<void>.delayed(TextPreferences.minPause * 1.4);

    /// A word as one stroke, 30 points high.
    void write(EditorViewModel viewModel, double x, double y) =>
        drag(viewModel, Offset(x, y), const Offset(60, 30));

    test('after a pause, in one undo step', () async {
      handwriting.answers.add('Cell');
      final viewModel = await openAuto();
      final page = viewModel.pages.single;
      write(viewModel, 50, 100);
      expect(page.allStrokes, hasLength(1));
      await pause();

      expect(page.allStrokes, isEmpty);
      final text = page.texts.value.single;
      expect((text.content, text.x), ('Cell', 50));
      expect(text.y + text.height / 2, closeTo(115, 0.5));
      expect(viewModel.hasSelection, isFalse);
      await viewModel.saved;
      expect(await pages.getStrokes(page.pageId), isEmpty);

      // The writing comes back, and stays.
      viewModel.undo();
      await pause();
      expect(page.allStrokes, hasLength(1));
      expect(page.texts.value, isEmpty);
    });

    test('words that go on a line are added to its text', () async {
      handwriting.answers.addAll(['Cell', 'divi', 'sion', 'Next']);
      final viewModel = await openAuto();
      final page = viewModel.pages.single;
      write(viewModel, 50, 100);
      await pause();
      write(viewModel, 125, 102);
      await pause();
      // Too close to be another word.
      write(viewModel, 187, 101);
      await pause();
      expect(page.texts.value.single.content, 'Cell division');
      write(viewModel, 50, 150);
      await pause();

      expect(
        [for (final text in page.texts.value) text.content],
        ['Cell division', 'Next'],
      );
      // The last line's writing comes back, goes, and then "sion" does.
      viewModel
        ..undo()
        ..undo()
        ..undo();
      expect(page.texts.value.single.content, 'Cell divi');
      await viewModel.saved;
      expect((await pages.getTexts(page.pageId)).single.content, 'Cell divi');
    });

    test('waits while the user goes on writing', () async {
      final viewModel = await openAuto();
      final page = viewModel.pages.single;
      handwriting
        ..answers.addAll(['Ce', 'Cell'])
        ..onRead = () {
          handwriting.onRead = null;
          write(viewModel, 112, 100);
        };
      write(viewModel, 50, 100);
      await pause();
      expect(page.allStrokes, hasLength(2));
      await pause();

      expect(page.allStrokes, isEmpty);
      expect(page.texts.value.single.content, 'Cell');
      expect(handwriting.lines.last.strokes, hasLength(2));
    });

    test('leaves highlights, shapes and big drawings', () async {
      final viewModel = await openAuto();
      final page = viewModel.pages.single;
      viewModel.setTool(EditorTool.highlighter);
      write(viewModel, 50, 100);
      viewModel.setTool(EditorTool.shapes);
      write(viewModel, 50, 150);
      await pause();
      expect(handwriting.lines, isEmpty);
      viewModel.setTool(EditorTool.pen);
      drag(viewModel, const Offset(50, 300), const Offset(200, 200));
      await pause();

      expect(page.allStrokes, hasLength(3));
      expect(page.texts.value, isEmpty);
    });

    test('leaves writing it cannot read, or made before it was on', () async {
      handwriting.answers.addAll(['']);
      final viewModel = await openEditor();
      final page = viewModel.pages.single;
      write(viewModel, 50, 100);
      viewModel
        ..setAutoText(true)
        ..setAutoTextPause(TextPreferences.minPause);
      write(viewModel, 50, 200);
      await pause();
      await pause();

      expect(handwriting.lines, hasLength(1));
      expect(page.allStrokes, hasLength(2));
    });

    test('turning it off leaves what was just written', () async {
      final viewModel = await openAuto();
      write(viewModel, 50, 100);
      viewModel.setAutoText(false);
      await pause();

      expect(handwriting.lines, isEmpty);
      expect(viewModel.pages.single.allStrokes, hasLength(1));
    });

    test('goes off and says so if the language is missing', () async {
      handwriting.ready.clear();
      final viewModel = await openAuto();
      var told = 0;
      final telling = viewModel.onLanguageMissing.listen((_) => told++);
      addTearDown(telling.cancel);
      for (final y in [100.0, 200.0]) {
        write(viewModel, 50, y);
        await pause();
      }

      expect(told, 1);
      expect(viewModel.textPreferences.auto, isFalse);
      expect(viewModel.pages.single.allStrokes, hasLength(2));
    });

    test('says so before anything is written', () async {
      await (await openAuto()).saved;
      handwriting.ready.clear();
      final viewModel = await openEditor();
      await pumpEventQueue();
      expect(viewModel.textPreferences.auto, isFalse);
      await viewModel.saved;
      expect((await openEditor()).textPreferences.auto, isFalse);
    });

    test('stays on if that could not be checked', () async {
      await (await openAuto()).saved;
      final errors = <Object>[];
      final before = FlutterError.onError;
      FlutterError.onError = (details) => errors.add(details.exception);
      addTearDown(() => FlutterError.onError = before);
      handwriting.wait = Future.error(Exception('not now'))..ignore();
      final viewModel = await openEditor();
      await pumpEventQueue();
      FlutterError.onError = before;
      expect(errors, hasLength(1));
      expect(viewModel.textPreferences.auto, isTrue);
    });

    test('stays on when the notebook is next opened', () async {
      final viewModel = await openAuto();
      await viewModel.saved;

      final text = (await openEditor()).textPreferences;
      expect((text.auto, text.pause), (true, TextPreferences.minPause));
    });
  });

  group('tape', () {
    /// Puts tape from (20, 100) to (220, 100) on the first page.
    Future<EditorViewModel> openTaped() async {
      final viewModel = await openEditor();
      viewModel.setTool(EditorTool.tape);
      drag(viewModel, const Offset(20, 100), const Offset(200, 3));
      return viewModel;
    }

    void tap(
      EditorViewModel viewModel,
      Offset at, {
      InkPointer Function(double x, double y, {int pointer, int ms}) pointer =
          _finger,
      int ms = 80,
    }) => viewModel
      ..pointerDown(viewModel.pages.single, pointer(at.dx, at.dy))
      ..pointerUp(pointer(at.dx + 1, at.dy, ms: ms));

    test('goes on as a straight, level strip', () async {
      final viewModel = await openTaped();

      final tape = viewModel.pages.single.strokes.value.single;
      expect(tape.stroke.tool, StrokeTool.tape);
      expect(tape.stroke.points, hasLength(2));
      expect(tape.stroke.points.last.y, 100);
      expect(tape.paint.color.a, 1);
      expect(await savedStrokeCount(viewModel), 1);
    });

    test('a tap shows what it hides, and another covers it, with any '
        'tool', () async {
      final viewModel = await openTaped();
      final page = viewModel.pages.single;
      final id = page.strokes.value.single.stroke.id;

      for (final tool in [EditorTool.tape, EditorTool.pen, EditorTool.lasso]) {
        viewModel.setTool(tool);
        tap(viewModel, const Offset(100, 105));
        expect(page.shownThrough.value, {id});
        tap(viewModel, const Offset(100, 105));
        expect(page.shownThrough.value, isEmpty);
      }
      // No dots, and nothing to undo but the tape itself.
      expect(await savedStrokeCount(viewModel), 1);
      viewModel.undo();
      expect(viewModel.canUndo, isFalse);
    });

    test('a finger that only scrolls can tap it too', () async {
      final viewModel = await openTaped();
      await viewModel.setDrawWithFinger(false);

      tap(viewModel, const Offset(100, 100));

      expect(viewModel.anyTapeShownThrough, isTrue);
    });

    test('writing over it, resting on it or pinching is no tap', () async {
      final viewModel = await openTaped();
      final page = viewModel.pages.single;
      viewModel.setTool(EditorTool.pen);

      drag(viewModel, const Offset(50, 100), const Offset(60, 0));
      tap(viewModel, const Offset(100, 100), ms: 900);
      viewModel
        ..pointerDown(page, _finger(100, 100))
        ..pointerDown(page, _finger(140, 100, pointer: 2))
        ..pointerUp(_finger(100, 100, ms: 50))
        ..pointerUp(_finger(140, 100, pointer: 2, ms: 50));

      expect(page.shownThrough.value, isEmpty);
    });

    test('the eraser takes it off', () async {
      final viewModel = await openTaped();
      viewModel
        ..setEraseWholeStrokes(true)
        ..setTool(EditorTool.eraser);

      tap(viewModel, const Offset(100, 100));

      expect(viewModel.pages.single.strokes.value, isEmpty);
    });

    test('a tap where there is none puts none on', () async {
      final viewModel = await openTaped();
      tap(viewModel, const Offset(100, 300));
      viewModel.setDrawsStraight(EditorTool.tape, false);
      tap(viewModel, const Offset(100, 300));
      expect(await savedStrokeCount(viewModel), 1);
    });

    test('all of it can be shown and covered at once', () async {
      final viewModel = await openTaped();
      drag(viewModel, const Offset(20, 200), const Offset(100, 0));

      viewModel.showThroughAllTape(true);
      expect(viewModel.pages.single.shownThrough.value, hasLength(2));
      viewModel.showThroughAllTape(false);
      expect(viewModel.anyTapeShownThrough, isFalse);
    });
  });

  group('lasso', () {
    /// Draws a short dash from ([x], [y]) to ([x] + 20, [y]).
    void drawDash(EditorViewModel viewModel, double x, double y) {
      viewModel
        ..pointerDown(viewModel.pages.single, _finger(x, y))
        ..pointerMove(_finger(x + 10, y, ms: 8))
        ..pointerUp(_finger(x + 20, y, ms: 16));
    }

    Future<EditorViewModel> selectDash() async {
      final viewModel = await openEditor();
      drawDash(viewModel, 20, 20);
      drawDash(viewModel, 200, 200);
      viewModel.setTool(EditorTool.lasso);
      lassoAround(viewModel, const Offset(10, 10), const Offset(60, 40));
      return viewModel;
    }

    Future<Stroke> savedStrokeStartingNear(
      EditorViewModel viewModel,
      double y,
    ) async {
      await viewModel.saved;
      final strokes = await pages.getStrokes(viewModel.pages.single.pageId);
      return strokes.singleWhere((s) => s.points.first.y < y);
    }

    test('the eyedropper recolors the selected ink', () async {
      final viewModel = await openEditor();
      drawDash(viewModel, 20, 20);
      viewModel.setToolColor(0xFFD55E00);
      drawDash(viewModel, 200, 200);
      viewModel.setTool(EditorTool.lasso);
      lassoAround(viewModel, const Offset(10, 10), const Offset(60, 40));

      viewModel
        ..startPickingColor()
        ..pointerDown(viewModel.pages.single, _finger(210, 200, pointer: 3))
        ..pointerUp(_finger(210, 200, pointer: 3));

      final recolored = await savedStrokeStartingNear(viewModel, 150);
      expect(recolored.color, 0xFFD55E00);
      expect(viewModel.pickingColor, isFalse);
      expect(viewModel.hasSelection, isTrue);
    });

    test('selects the ink it circles', () async {
      final viewModel = await selectDash();
      final page = viewModel.pages.single;

      expect(viewModel.hasSelection, isTrue);
      expect(page.selection.value!.strokes.single.stroke.points.first.x, 20);
      expect(page.strokes.value.single.stroke.points.first.x, 200);
      expect(page.lasso.value, isEmpty);
    });

    test('a lasso around nothing selects nothing', () async {
      final viewModel = await openEditor();
      drawDash(viewModel, 200, 200);
      viewModel.setTool(EditorTool.lasso);

      lassoAround(viewModel, const Offset(10, 10), const Offset(60, 40));

      expect(viewModel.hasSelection, isFalse);
      expect(viewModel.pages.single.strokes.value, hasLength(1));
    });

    test('dragging the selection moves it, in one undo step', () async {
      final viewModel = await selectDash();

      drag(viewModel, const Offset(30, 20), const Offset(100, 50));

      final moved = await savedStrokeStartingNear(viewModel, 150);
      expect(moved.points.first.x, closeTo(120, 1e-6));
      expect(moved.points.first.y, closeTo(70, 1e-6));
      expect(viewModel.hasSelection, isTrue);

      viewModel.undo();

      final restored = await savedStrokeStartingNear(viewModel, 150);
      expect(restored.points.first.x, 20);
      expect(viewModel.hasSelection, isFalse);
    });

    test('dragging the corner handle resizes the selection', () async {
      final viewModel = await selectDash();
      final selected = viewModel.pages.single.selection.value!;
      final origin = selected.bounds.topLeft;

      drag(
        viewModel,
        selected.frame.bottomRight,
        selected.bounds.bottomRight - origin,
      );

      final resized = await savedStrokeStartingNear(viewModel, 150);
      expect(resized.width, closeTo(EditorTool.pen.defaultSize * 2, 1e-6));
      expect(
        resized.points.first.x,
        closeTo(origin.dx + (20 - origin.dx) * 2, 1e-6),
      );
    });

    test('switching tools puts the selection back', () async {
      final viewModel = await selectDash();
      final page = viewModel.pages.single;

      viewModel.setTool(EditorTool.pen);

      expect(viewModel.hasSelection, isFalse);
      expect(page.selection.value, isNull);
      expect(page.strokes.value, hasLength(2));
    });

    test('tapping outside the selection lets it go', () async {
      final viewModel = await selectDash();

      drag(viewModel, const Offset(400, 400), Offset.zero);

      expect(viewModel.hasSelection, isFalse);
      expect(viewModel.pages.single.strokes.value, hasLength(2));
    });

    test('tapping inside the selection changes nothing', () async {
      final viewModel = await selectDash();

      drag(viewModel, const Offset(30, 20), Offset.zero);

      expect(viewModel.hasSelection, isTrue);
      // The only undo steps left are the two dashes.
      viewModel
        ..undo()
        ..undo();
      expect(await savedStrokeCount(viewModel), 0);
    });

    test('deletes the selected ink, and undo brings it back', () async {
      final viewModel = await selectDash();

      viewModel.deleteSelection();

      expect(viewModel.hasSelection, isFalse);
      expect(await savedStrokeCount(viewModel), 1);
      expect(viewModel.pages.single.selection.value, isNull);

      viewModel.undo();
      expect(await savedStrokeCount(viewModel), 2);
      expect(viewModel.pages.single.strokes.value, hasLength(2));
    });

    test('recolors the selected ink', () async {
      final viewModel = await selectDash();

      viewModel.recolorSelection(0xFFD32F2F);

      final recolored = await savedStrokeStartingNear(viewModel, 150);
      expect(recolored.color, 0xFFD32F2F);
      expect(viewModel.hasSelection, isTrue);
      expect(viewModel.recentColors, [0xFFD32F2F]);
      expect(viewModel.selectionColor, 0xFFD32F2F);
      final other = (await pages.getStrokes(viewModel.pages.single.pageId))
          .singleWhere((s) => s.id != recolored.id);
      expect(other.color, EditorTool.pen.defaultColor);
    });
  });

  test('rules the page with the chosen paper', () async {
    final viewModel = await openEditor();

    viewModel.setPaper(const PagePaper(style: PaperStyle.dotted));
    await viewModel.saved;

    expect(viewModel.paper, const PagePaper(style: PaperStyle.dotted));
    expect(
      viewModel.pages.single.paper,
      const PagePaper(style: PaperStyle.dotted),
    );
    expect(
      (await pages.getPages(notebookId)).single.paper,
      const PagePaper(style: PaperStyle.dotted),
    );
    final reopened = await openEditor();
    expect(reopened.paper, const PagePaper(style: PaperStyle.dotted));
  });

  group('pages', () {
    test('writing goes on onto the next page without lifting', () async {
      final viewModel = await openEditor();
      viewModel.addPage();
      final [first, second] = viewModel.pages;

      viewModel
        ..pointerDown(first, _pen(100, first.height - 40))
        ..pointerMove(_pen(110, first.height - 20, ms: 8))
        // Between the pages.
        ..pointerMove(_pen(118, first.height + 4, ms: 12));
      expect(viewModel.gesturePageOf(9), first);
      expect(viewModel.carriesAcross(9), isTrue);
      viewModel
        ..pointerCrossed(
          _pen(120, first.height + 10, ms: 16),
          second,
          _pen(120, 4, ms: 16),
        )
        ..pointerMove(_pen(130, 30, ms: 24))
        ..pointerUp(_pen(140, 60, ms: 32));

      final before = first.strokes.value.single.stroke;
      expect(before.points.last.y, first.height);
      // It ends where it left the page, not bent along the edge.
      expect(before.points.last.x, closeTo(116.7, 0.1));
      final after = second.strokes.value.single.stroke;
      expect(after.points.first.y, 4);
      expect(after.points.last.y, 60);
      expect(viewModel.gesturePageOf(9), isNull);
    });

    test('erasing goes on onto the next page too', () async {
      final viewModel = await openEditor();
      viewModel.addPage();
      final [first, second] = viewModel.pages;
      for (final page in [first, second]) {
        viewModel
          ..pointerDown(page, _pen(20, 50))
          ..pointerMove(_pen(120, 50, ms: 8))
          ..pointerUp(_pen(220, 50, ms: 16));
      }
      viewModel.setTool(EditorTool.eraser);

      viewModel
        ..pointerDown(first, _pen(120, 0, pointer: 3))
        ..pointerMove(_pen(120, 60, pointer: 3, ms: 8))
        ..pointerCrossed(
          _pen(120, first.height + 5, pointer: 3, ms: 16),
          second,
          _pen(120, 2, pointer: 3, ms: 16),
        )
        ..pointerMove(_pen(120, 60, pointer: 3, ms: 24))
        ..pointerUp(_pen(120, 90, pointer: 3, ms: 32));

      expect(first.strokes.value, hasLength(2));
      expect(second.strokes.value, hasLength(2));
    });

    test('the lasso and shapes stay on their page', () async {
      final viewModel = await openEditor();
      viewModel
        ..setTool(EditorTool.lasso)
        ..pointerDown(viewModel.pages.single, _pen(10, 10));
      expect(viewModel.carriesAcross(9), isFalse);
      viewModel
        ..pointerUp(_pen(10, 10, ms: 8))
        ..setTool(EditorTool.shapes)
        ..pointerDown(viewModel.pages.single, _pen(10, 10));
      expect(viewModel.carriesAcross(9), isFalse);
    });

    test('bookmarks pages, names them and remembers them', () async {
      final viewModel = await openEditor();
      viewModel
        ..addPage()
        ..addPage();
      expect(viewModel.bookmarks, isEmpty);

      viewModel
        ..setBookmark(2, '')
        ..setBookmark(0, '  Chapter 1  ');
      expect(viewModel.bookmarks, [
        (index: 0, name: 'Chapter 1'),
        (index: 2, name: 'Page 3'),
      ]);
      expect(viewModel.bookmarkOf(1), isNull);
      viewModel.setBookmark(0, 'x' * 200);
      expect(
        viewModel.bookmarkOf(0),
        hasLength(EditorViewModel.maxBookmarkLength),
      );

      viewModel.setBookmark(0, null);
      await viewModel.saved;
      final reopened = await openEditor();
      expect(reopened.bookmarks, [(index: 2, name: 'Page 3')]);
    });

    void scribble(EditorViewModel viewModel, PageInk page) => viewModel
      ..pointerDown(page, _finger(10, 10))
      ..pointerMove(_finger(20, 20, ms: 8))
      ..pointerUp(_finger(30, 30, ms: 16));

    test('adds pages after the one being viewed, with its paper', () async {
      final viewModel = await openEditor();
      viewModel.setPaper(const PagePaper(style: PaperStyle.grid));

      expect(viewModel.addPage(), 1);
      expect(viewModel.addPage(), 2);
      viewModel.setCurrentPage(0);
      expect(viewModel.addPage(), 1);
      await viewModel.saved;

      expect(viewModel.currentPage, 1);
      expect(viewModel.pages, hasLength(4));
      expect(
        viewModel.pages.map((page) => page.paper),
        everyElement(const PagePaper(style: PaperStyle.grid)),
      );
      expect(
        [for (final page in await pages.getPages(notebookId)) page.id],
        [for (final page in viewModel.pages) page.pageId],
      );
    });

    test('new pages take the size of the page being viewed', () async {
      await pages.insertPage(
        NotebookPage(
          id: 'slide',
          notebookId: notebookId,
          position: 1,
          width: 720,
          height: 540,
        ),
      );
      final viewModel = await openEditor();

      viewModel.setCurrentPage(1);
      final index = viewModel.addPage();
      await viewModel.saved;

      final added = viewModel.pages[index];
      expect((added.width, added.height), (720, 540));
      final saved = (await pages.getPages(notebookId))[index];
      expect((saved.width, saved.height), (720, 540));
    });

    test('changes the paper of the page being viewed', () async {
      final viewModel = await openEditor();
      viewModel
        ..addPage()
        ..setCurrentPage(0)
        ..setPaper(const PagePaper(style: PaperStyle.lined));
      await viewModel.saved;

      expect(viewModel.pages.map((page) => page.paper), [
        const PagePaper(style: PaperStyle.lined),
        const PagePaper(style: PaperStyle.blank),
      ]);
    });

    test('changes the paper of every page', () async {
      const cream = PagePaper(
        style: PaperStyle.dotted,
        spacing: 7,
        color: 0xFFFFF8E7,
      );
      final viewModel = await openEditor();
      viewModel
        ..addPage()
        ..addPage()
        ..setPaper(cream, everyPage: true);
      await viewModel.saved;

      expect(viewModel.pages.map((page) => page.paper), everyElement(cream));
      expect(
        [for (final page in await pages.getPages(notebookId)) page.paper],
        [cream, cream, cream],
      );
    });

    test('deleting a page deletes its ink and its undo steps', () async {
      final viewModel = await openEditor();
      final first = viewModel.pages.single;
      viewModel.addPage();
      final second = viewModel.pages[1];
      scribble(viewModel, first);
      scribble(viewModel, second);

      viewModel.deletePage(second);
      await viewModel.saved;

      expect(viewModel.pages, [first]);
      expect(viewModel.currentPage, 0);
      expect(await pages.getPages(notebookId), hasLength(1));
      expect(await db.select(db.strokes).get(), hasLength(1));
      viewModel.undo();
      expect(first.strokes.value, isEmpty);
      expect(viewModel.canUndo, isFalse);
    });

    test('the page being viewed stays in view when others go', () async {
      final viewModel = await openEditor();
      viewModel
        ..addPage()
        ..addPage();
      final third = viewModel.pages[2];

      viewModel.deletePage(viewModel.pages.first);
      expect(viewModel.pages[viewModel.currentPage], third);

      viewModel.deletePage(third);
      expect(viewModel.currentPage, 0);
    });

    test('the last page left cannot be deleted', () async {
      final viewModel = await openEditor();

      viewModel.deletePage(viewModel.pages.single);
      await viewModel.saved;

      expect(viewModel.pages, hasLength(1));
      expect(await pages.getPages(notebookId), hasLength(1));
    });
  });

  group('colors', () {
    test('colors the picked tool and remembers the color', () async {
      final viewModel = await openEditor();

      viewModel.setToolColor(0xFFD32F2F);
      drawLine(viewModel, (x, y, ms) => _finger(x, y, ms: ms));
      viewModel
        ..setTool(EditorTool.highlighter)
        ..setToolColor(0xFF69F0AE);
      await viewModel.saved;

      final stroke = (await pages.getStrokes(viewModel.pages.single.pageId))
          .single;
      expect(stroke.color, 0xFFD32F2F);
      final reopened = await openEditor();
      expect(reopened.recentColors, [0xFF69F0AE, 0xFFD32F2F]);
      expect(reopened.toolColor, 0xFF69F0AE);
      reopened.setTool(EditorTool.pen);
      expect(reopened.toolColor, 0xFFD32F2F);
    });

    test('tools without a color ignore colors', () async {
      final viewModel = await openEditor();

      viewModel
        ..setTool(EditorTool.eraser)
        ..setToolColor(0xFFD32F2F);

      expect(viewModel.toolColor, isNull);
      expect(viewModel.recentColors, isEmpty);
    });

    test('keeps favorite colors', () async {
      final viewModel = await openEditor();

      viewModel
        ..addFavoriteColor(0xFF009E73)
        ..addFavoriteColor(0xFFE69F00)
        ..removeFavoriteColor(0xFF009E73);
      await viewModel.saved;

      expect(viewModel.favoriteColors, [0xFFE69F00]);
      expect((await openEditor()).favoriteColors, [0xFFE69F00]);
    });
  });

  group('eyedropper', () {
    test('gives the tool the color of the ink touched', () async {
      final viewModel = await openEditor();
      viewModel.setToolColor(0xFF0072B2);
      drawLine(viewModel, (x, y, ms) => _finger(x, y, ms: ms));
      viewModel
        ..setToolColor(0xFF1B1B1F)
        ..startPickingColor();
      expect(viewModel.pickingColor, isTrue);

      viewModel
        ..pointerDown(viewModel.pages.single, _finger(20, 20, pointer: 3))
        ..pointerUp(_finger(20, 20, pointer: 3));

      expect(viewModel.toolColor, 0xFF0072B2);
      expect(viewModel.pickingColor, isFalse);
      expect(await savedStrokeCount(viewModel), 1);
    });

    test(
      'bare paper picks nothing, and picking goes on until cancelled',
      () async {
        final viewModel = await openEditor();
        viewModel.startPickingColor();

        viewModel
          ..pointerDown(viewModel.pages.single, _finger(300, 300))
          ..pointerMove(_finger(320, 320, ms: 8))
          ..pointerUp(_finger(340, 340, ms: 16));

        expect(viewModel.pickingColor, isTrue);
        expect(await savedStrokeCount(viewModel), 0);
        viewModel.cancelPickingColor();
        expect(viewModel.pickingColor, isFalse);
      },
    );
  });

  group('recording', () {
    /// How long each recording of the notebook is, as that changes.
    Stream<List<Duration?>> durations() => recordingParts
        .repository(db)
        .watchRecordings(notebookId)
        .map(
          (recordings) => [
            for (final recording in recordings) recording.duration,
          ],
        );

    test('records into the notebook until stopped', () async {
      final viewModel = await openEditor();
      // Whether listeners saw it recording, each time that changed.
      final seen = <bool>[];
      viewModel.addListener(() {
        if (seen.lastOrNull != viewModel.isRecording) {
          seen.add(viewModel.isRecording);
        }
      });

      expect(await viewModel.startRecording(), isTrue);

      expect(viewModel.isRecording, isTrue);
      expect(viewModel.isRecordingPaused, isFalse);
      expect(recordingParts.background.running, isTrue);
      expect(await durations().first, [null]);

      await viewModel.stopRecording();

      expect(viewModel.isRecording, isFalse);
      expect(viewModel.recordedTime, Duration.zero);
      expect(seen, [true, false]);
      expect(await durations().first, [const Duration(seconds: 90)]);
    });

    test('pauses and resumes, counting only the time recorded', () async {
      var now = DateTime.utc(2026, 12, 16, 9);
      final viewModel = await openEditor(clock: () => now);
      await viewModel.startRecording();
      final capture = recordingParts.recorder.captures.single;

      now = now.add(const Duration(minutes: 2));
      await viewModel.pauseRecording();
      now = now.add(const Duration(minutes: 5));

      expect(viewModel.isRecordingPaused, isTrue);
      expect(capture.paused, isTrue);
      expect(viewModel.recordedTime, const Duration(minutes: 2));

      await viewModel.resumeRecording();
      now = now.add(const Duration(minutes: 1));

      expect(viewModel.isRecordingPaused, isFalse);
      expect(capture.paused, isFalse);
      expect(viewModel.recordedTime, const Duration(minutes: 3));
    });

    test('stops a paused recording', () async {
      final viewModel = await openEditor();
      await viewModel.startRecording();
      await viewModel.pauseRecording();

      await viewModel.stopRecording();

      expect(viewModel.isRecording, isFalse);
      expect(viewModel.isRecordingPaused, isFalse);
      expect(recordingParts.background.running, isFalse);
      expect(await durations().first, [const Duration(seconds: 90)]);
    });

    test('stays paused when resuming fails', () async {
      var now = DateTime.utc(2026, 12, 16, 9);
      final viewModel = await openEditor(clock: () => now);
      await viewModel.startRecording();
      now = now.add(const Duration(minutes: 2));
      await viewModel.pauseRecording();
      recordingParts.recorder.captures.single.resumeError = Exception(
        'No microphone',
      );

      await expectLater(viewModel.resumeRecording(), throwsException);
      now = now.add(const Duration(minutes: 1));

      expect(viewModel.isRecordingPaused, isTrue);
      expect(viewModel.recordedTime, const Duration(minutes: 2));
    });

    test('goes on recording when checking for sound fails', () async {
      final reported = <FlutterErrorDetails>[];
      final report = FlutterError.onError;
      FlutterError.onError = reported.add;
      addTearDown(() => FlutterError.onError = report);
      final viewModel = newEditor();
      await viewModel.ready;
      await viewModel.startRecording();
      final capture = recordingParts.recorder.captures.single
        ..silenceError = Exception('Recorder gone');

      // Long enough for two checks: the first failure ends them.
      await Future<void>.delayed(EditorViewModel.soundCheckInterval * 2.5);

      expect(reported, hasLength(1));
      expect(viewModel.isRecording, isTrue);
      expect(viewModel.noSound, isNull);
      expect(capture.stopped, isFalse);
      await viewModel.stopRecording();
      viewModel.dispose();
    });

    test('records only if the microphone is allowed', () async {
      recordingParts.recorder.allowed = false;
      final viewModel = await openEditor();

      expect(await viewModel.startRecording(), isFalse);

      expect(viewModel.isRecording, isFalse);
      expect(await durations().first, isEmpty);
    });

    test('closing the notebook ends its recording', () async {
      final viewModel = newEditor();
      await viewModel.ready;
      await viewModel.startRecording();

      viewModel.dispose();

      await expectLater(
        durations(),
        emitsThrough([const Duration(seconds: 90)]),
      );
      expect(recordingParts.recorder.captures.single.stopped, isTrue);
    });

    test('a recording that starts after closing ends at once', () async {
      final viewModel = newEditor();
      await viewModel.ready;
      final hold = recordingParts.recorder.holdStart = Completer();
      final starting = viewModel.startRecording();
      await pumpEventQueue();

      viewModel.dispose();
      hold.complete();
      await starting;

      await expectLater(
        durations(),
        emitsThrough([const Duration(seconds: 90)]),
      );
      expect(recordingParts.background.running, isFalse);
    });

    test('finishes recordings cut off by the app closing', () async {
      // As left by an app killed while recording.
      await recordingParts.repository(db).startRecording(notebookId);

      await openEditor();

      await expectLater(
        durations(),
        emitsThrough([const Duration(seconds: 90)]),
      );
    });
  });

  group('listening', () {
    /// A finished recording of the notebook.
    Future<Recording> recorded() async {
      final active = await recordingParts
          .repository(db)
          .startRecording(notebookId);
      return (await active.stop())!;
    }

    test('lists the notebook’s recordings, oldest first', () async {
      final first = await recorded();
      final viewModel = await openEditor();
      await pumpEventQueue();
      expect(viewModel.recordings.map((recording) => recording.id), [first.id]);

      final second = await recorded();
      await pumpEventQueue();

      expect(viewModel.recordings.map((recording) => recording.id), [
        first.id,
        second.id,
      ]);
    });

    test('plays a recording', () async {
      final recording = await recorded();
      final viewModel = await openEditor();

      await viewModel.listen(recording);
      await pumpEventQueue();

      final playback = recordingParts.player.opened.single;
      expect(playback.path, '/recordings/${recording.id}.m4a');
      expect(playback.isPlaying, isTrue);
      expect(viewModel.isListening, isTrue);
      expect(viewModel.listeningTo?.id, recording.id);
      expect(viewModel.isPlaying, isTrue);
      expect(viewModel.playbackDuration, const Duration(seconds: 90));

      playback.playTo(const Duration(seconds: 12));
      await pumpEventQueue();

      expect(viewModel.playbackPosition.value, const Duration(seconds: 12));
    });

    test('pauses and plays', () async {
      final viewModel = await openEditor();
      await viewModel.listen(await recorded());
      final playback = recordingParts.player.opened.single;

      viewModel.togglePlaying();
      await pumpEventQueue();
      expect((viewModel.isPlaying, playback.isPlaying), (false, false));

      viewModel.togglePlaying();
      await pumpEventQueue();
      expect((viewModel.isPlaying, playback.isPlaying), (true, true));

      // As at the end of the recording.
      await playback.pause();
      await pumpEventQueue();
      expect(viewModel.isPlaying, isFalse);
    });

    test('seeks and skips within the recording', () async {
      final viewModel = await openEditor();
      await viewModel.listen(await recorded());
      final playback = recordingParts.player.opened.single;

      viewModel.seekPlayback(const Duration(seconds: 30));
      expect(viewModel.playbackPosition.value, const Duration(seconds: 30));
      viewModel.skipPlayback(const Duration(seconds: -40));
      expect(viewModel.playbackPosition.value, Duration.zero);
      viewModel.skipPlayback(const Duration(minutes: 5));
      await pumpEventQueue();

      expect(playback.position, const Duration(seconds: 90));
    });

    test('plays at the chosen speed, the next recording too', () async {
      final first = await recorded();
      final second = await recorded();
      final viewModel = await openEditor();
      await viewModel.listen(first);

      viewModel.setPlaybackSpeed(1.5);
      await viewModel.listen(second);

      final [firstPlayback, secondPlayback] = recordingParts.player.opened;
      expect(firstPlayback.speed, 1.5);
      expect(firstPlayback.closed, isTrue);
      expect(secondPlayback.speed, 1.5);
      expect(viewModel.listeningTo?.id, second.id);
    });

    test('switches recordings without closing the player', () async {
      final first = await recorded();
      final second = await recorded();
      final viewModel = await openEditor();
      await viewModel.listen(first);
      final listening = <bool>[];
      viewModel.addListener(() => listening.add(viewModel.isListening));

      await viewModel.listen(second);

      expect(listening, everyElement(isTrue));
      expect(recordingParts.player.opened.first.closed, isTrue);
    });

    test('goes on where a recording was left', () async {
      final recording = await recorded();
      final viewModel = await openEditor();
      await viewModel.listen(recording);
      recordingParts.player.opened.single.playTo(const Duration(seconds: 42));
      await pumpEventQueue();

      await viewModel.closePlayer();
      expect(viewModel.isListening, isFalse);
      expect(recordingParts.player.opened.single.closed, isTrue);
      await viewModel.listen(recording);

      expect(
        recordingParts.player.opened.last.position,
        const Duration(seconds: 42),
      );
    });

    test('starts over a recording played to the end', () async {
      final recording = await recorded();
      final viewModel = await openEditor();
      await viewModel.listen(recording);
      recordingParts.player.opened.single.playTo(const Duration(seconds: 90));
      await pumpEventQueue();

      await viewModel.closePlayer();
      await viewModel.listen(recording);

      expect(recordingParts.player.opened.last.position, Duration.zero);
    });

    test('pens write while a recording plays', () async {
      final viewModel = await openEditor();
      await viewModel.listen(await recorded());

      drawLine(viewModel, (x, y, ms) => _pen(x, y, ms: ms));

      expect(viewModel.pages.single.strokes.value, hasLength(1));
      expect(viewModel.isListening, isTrue);
    });

    test('recording closes the player and nothing plays meanwhile', () async {
      final recording = await recorded();
      final viewModel = await openEditor();
      await viewModel.listen(recording);

      await viewModel.startRecording();
      expect(viewModel.isListening, isFalse);
      expect(recordingParts.player.opened.single.closed, isTrue);
      await viewModel.listen(recording);

      expect(viewModel.isListening, isFalse);
      expect(recordingParts.player.opened, hasLength(1));
    });

    test('deletes a recording, closing the player if it plays it', () async {
      final recording = await recorded();
      final viewModel = await openEditor();
      await viewModel.listen(recording);

      await viewModel.deleteRecording(recording);
      await pumpEventQueue();

      expect(viewModel.isListening, isFalse);
      expect(viewModel.recordings, isEmpty);
      expect(recordingParts.store.files, isEmpty);
    });
  });

  group('with another notebook open beside it', () {
    late RecordingRepository recordings;
    late EditorViewModel left;
    late EditorViewModel right;

    setUp(() async {
      recordings = recordingParts.repository(db);
      final other = await NotebookRepository(db).createNotebook('Chemistry');
      left = await openEditor(recordings: recordings);
      right = await openEditor(notebook: other.id, recordings: recordings);
    });

    test('what one changes of the pens, colors, text and tool bar goes for '
        'both at once, but each keeps the tool it has', () async {
      left
        ..setTool(EditorTool.highlighter)
        ..setSizeOf(EditorTool.pen, 7)
        ..setColorOf(EditorTool.pen, 0xFF00AA00)
        ..setDefaultFont('caveat')
        ..setToolBar(
          WhichToolBar.first,
          const ToolBarPreferences(place: ToolBarPlace.left),
        );
      await pumpEventQueue();
      expect(right.sizeOf(EditorTool.pen), 7);
      expect(right.colorOf(EditorTool.pen), 0xFF00AA00);
      expect(right.textPreferences.font, left.textPreferences.font);
      expect(right.toolBars.first.place, ToolBarPlace.left);
      expect((left.tool, right.tool), (EditorTool.highlighter, EditorTool.pen));

      // The other's next change doesn't bring back how it was before.
      right.setSizeOf(EditorTool.eraser, 30);
      await left.saved;
      await right.saved;
      final saved = await settings.toolPreferences();
      expect(saved.sizeOf(EditorTool.pen), 7);
      expect(saved.sizeOf(EditorTool.eraser), 30);
    });

    test('a pen used in one keeps fingers from drawing in both', () async {
      final told = <EditorViewModel>[];
      for (final each in [left, right]) {
        final listening = each.onPenFirstUsed.listen((_) => told.add(each));
        addTearDown(listening.cancel);
      }
      drawLine(left, (x, y, ms) => _pen(x, y, ms: ms));
      await pumpEventQueue();
      expect((left.drawWithFinger, right.drawWithFinger), (false, false));
      // Said once, where it was used.
      expect(told, [left]);

      drawLine(right, (x, y, ms) => _finger(x, y, ms: ms));
      expect(await savedStrokeCount(right), 0);
      drawLine(right, (x, y, ms) => _pen(x, y, ms: ms));
      await pumpEventQueue();
      expect(await savedStrokeCount(right), 1);
      expect(told, [left]);
    });

    test('a pen that lands in the other ends what a finger does', () async {
      final page = left.pages.single;
      left
        ..pointerDown(page, _finger(10, 10))
        ..pointerMove(_finger(20, 20, ms: 8));
      expect(page.active.value, isNotEmpty);
      left.cancelFinger();
      expect(page.active.value, isEmpty);
      left
        ..pointerMove(_finger(30, 30, ms: 16))
        ..pointerUp(_finger(40, 40, ms: 24));
      expect(await savedStrokeCount(left), 0);

      // Not what a pen does.
      left.pointerDown(page, _pen(10, 10));
      left.cancelFinger();
      left
        ..pointerMove(_pen(20, 20, ms: 8))
        ..pointerUp(_pen(30, 30, ms: 16));
      expect(await savedStrokeCount(left), 1);
    });

    test('one of them records at a time', () async {
      expect(await left.startRecording(), isTrue);
      expect((left.recordsElsewhere, right.recordsElsewhere), (false, true));
      await left.stopRecording();
      expect(right.recordsElsewhere, isFalse);
      expect(await right.startRecording(), isTrue);
      expect((left.isRecording, right.isRecording), (false, true));
      expect((left.recordsElsewhere, right.recordsElsewhere), (true, false));
      await right.stopRecording();
    });
  });

  group('page designs', () {
    /// Puts a line, a text box and a picture on the first page.
    Future<String> fillFirstPage() async {
      final pageId = (await pages.getPages(notebookId)).single.id;
      final file = await images.importBytes(
        notebookId,
        fakeImage(40, 30),
        name: 'logo.png',
      );
      await pages.applyChange(
        PageChange(
          addedStrokes: [
            Stroke(
              id: 'line',
              pageId: pageId,
              tool: StrokeTool.pen,
              color: 0xFF000000,
              width: 2,
              points: const [
                StrokePoint(x: 10, y: 10, pressure: 0.5),
                StrokePoint(x: 200, y: 10, pressure: 0.5, time: 8),
              ],
              startedAt: DateTime.utc(2026, 12, 20),
            ),
          ],
          addedTexts: [
            PageText(
              id: 'cues',
              pageId: pageId,
              content: 'Cues',
              fontSize: 16,
              color: 0xFF000000,
              x: 10,
              y: 30,
              width: 80,
              height: 20,
              rotation: 0,
              addedAt: DateTime.utc(2026, 12, 20),
            ),
          ],
          addedImages: [
            PageImage(
              id: 'logo',
              pageId: pageId,
              fileId: file.id,
              x: 300,
              y: 30,
              width: 40,
              height: 30,
              crop: const ImageCrop(0, 0, 1, 1),
              rotation: 0,
              addedAt: DateTime.utc(2026, 12, 20),
            ),
          ],
        ),
      );
      return pageId;
    }

    test('saves a page with all on it, and adds pages like it', () async {
      final first = await fillFirstPage();
      final viewModel = await openEditor();
      viewModel.setPaper(const PagePaper(style: PaperStyle.lined));
      expect(viewModel.canSaveDesign, isTrue);

      final design = (await viewModel.savePageAsDesign('Cornell'))!;
      await pumpEventQueue();
      expect(viewModel.designs, [design]);
      expect(design.paper.style, PaperStyle.lined);

      final index = await viewModel.addPageFromDesign(design);

      expect(index, 1);
      expect(viewModel.currentPage, 1);
      final added = viewModel.pages[1];
      expect(added.paper.style, PaperStyle.lined);
      expect(added.strokes.value.single.stroke.points.last.x, 200);
      expect(added.texts.value.single.content, 'Cues');
      expect(added.images.value.single.x, 300);
      await viewModel.saved;
      expect(await pages.getStrokes(added.pageId), hasLength(1));
      expect(await pages.getTexts(added.pageId), hasLength(1));
      final shown = (await pages.getImages(added.pageId)).single;
      expect((await images.readFile(shown.fileId)).bytes, fakeImage(40, 30));
      expect(await pages.getStrokes(first), hasLength(1));
    });

    test('renames and deletes designs', () async {
      await fillFirstPage();
      final viewModel = await openEditor();
      final design = (await viewModel.savePageAsDesign('Cornell'))!;

      await viewModel.renameDesign(design.id, 'Lab report');
      await pumpEventQueue();
      expect(viewModel.designs.single.name, 'Lab report');
      final content = await viewModel.designContent(design.id);
      expect(content.strokes, hasLength(1));

      await viewModel.deleteDesign(design.id);
      await pumpEventQueue();
      expect(viewModel.designs, isEmpty);
    });
  });

  group('binder planner', () {
    late String planner;
    final book = PlannerTemplate.book(
      start: DateTime(2027, 1),
      binder: true,
      spreads: true,
    );

    setUp(() async {
      planner = (await NotebookRepository(
        db,
      ).createNotebook('Planner', planner: book)).id;
    });

    Future<void> tap(EditorViewModel viewModel, int index, PlannerLink link) {
      final page = viewModel.pages[index];
      final at = link.area.center;
      viewModel
        ..pointerDown(page, _pen(at.dx, at.dy))
        ..pointerUp(_pen(at.dx, at.dy, ms: 50));
      return pumpEventQueue();
    }

    PlannerLink linkOn(
      EditorViewModel viewModel,
      int index,
      bool Function(PlannerLink) which,
    ) {
      final page = viewModel.pages[index];
      return plannerPrint(
        page.paper.template!,
        Size(page.width, page.height),
      ).links.firstWhere(which);
    }

    test("its pages show the phone's calendar for its year", () async {
      final phone = FakePhoneCalendar(
        calendars: [
          const PhoneCalendar(id: '1', name: 'School', color: 0xFF3F51B5),
        ],
        events: [
          PhoneEvent(
            id: 'a',
            calendarId: '1',
            title: 'Org meeting',
            start: DateTime(2027, 3, 4, 16),
            end: DateTime(2027, 3, 4, 17),
          ),
        ],
      );
      final calendar = PhoneCalendarRepository(db, service: phone);
      final entries = PlannerRepository(db);
      final now = DateTime.now().toUtc();
      await entries.add(
        PlanItem(
          id: '',
          title: 'Quiz',
          kind: PlanKind.exam,
          startsAt: DateTime(2027, 3, 5, 8).toUtc(),
          createdAt: now,
          updatedAt: now,
        ),
      );
      final viewModel = await openEditor(
        notebook: planner,
        plannerRepository: entries,
        phoneCalendarRepository: calendar,
      );
      await pumpEventQueue();
      List<String> titles() => [
        for (final item in viewModel.plannerFill.value.items) item.title,
      ];
      expect(titles(), ['Quiz']);

      phone.allowed = CalendarAccess.allowed;
      await calendar.saveSettings(const PhoneCalendarSettings(on: true));
      await pumpEventQueue();
      expect(titles(), ['Quiz', 'Org meeting']);
      // The planner's year, from January 2027, and the weeks around it.
      expect(phone.reads.last, (DateTime(2026, 12, 25), DateTime(2028, 1, 8)));

      await calendar.saveSettings(const PhoneCalendarSettings());
      await pumpEventQueue();
      expect(titles(), ['Quiz']);
    });

    test('its tabs go to the months and the sections', () async {
      final viewModel = await openEditor(notebook: planner);
      final jumps = <PageJump>[];
      viewModel.pagesToShow.listen(jumps.add);

      await tap(
        viewModel,
        3,
        linkOn(
          viewModel,
          3,
          (link) => link.kind == PlannerPageKind.month && link.date.month == 3,
        ),
      );
      await tap(
        viewModel,
        2,
        linkOn(viewModel, 2, (link) => link.kind == PlannerPageKind.stickers),
      );
      final shown = [for (final jump in jumps) jump.index];

      // Each page takes the place of the page tapped, so the view stays.
      expect([for (final jump in jumps) jump.inPlaceOf], [3, 2]);
      expect(viewModel.pages[shown[0]].paper.template!.date, DateTime(2027, 3));
      expect(viewModel.pages[shown[0]].paper.template!.side, PlannerSide.left);
      expect(
        viewModel.pages[shown[1]].paper.template!.kind,
        PlannerPageKind.stickers,
      );
      expect(viewModel.plannerHasTabs, isTrue);
    });

    test('the side tabs keep the view of the page being viewed', () async {
      final viewModel = await openEditor(notebook: planner);
      final shown = <PageJump>[];
      viewModel.pagesToShow.listen(shown.add);

      viewModel
        ..setCurrentPage(4)
        ..showPlannerPage(PlannerPageKind.month, DateTime(2027, 5));
      await pumpEventQueue();

      expect(shown.single.inPlaceOf, 4);
      expect(
        viewModel.pages[shown.single.index].paper.template!.date,
        DateTime(2027, 5),
      );
    });

    test('shows its spreads side by side unless told not to', () async {
      final viewModel = await openEditor(notebook: planner);

      expect(viewModel.twoPages, isTrue);
      expect(viewModel.pageColumns.take(4), [0, 1, 0, 1]);
      await viewModel.setTwoPages(false);
      expect(viewModel.twoPages, isFalse);

      final reopened = await openEditor(notebook: planner);
      expect(reopened.twoPages, isFalse);
      // Other notebooks still start with one page at a time.
      final notes = await openEditor();
      expect(notes.twoPages, isFalse);
      notes.addPage();
      expect(notes.pageColumns, [0, 1]);
    });

    test('tapping a paper in the notes section adds a page of it', () async {
      final viewModel = await openEditor(notebook: planner);
      final shown = <PageJump>[];
      viewModel.pagesToShow.listen(shown.add);
      final notes = viewModel.pages.length - 1;
      PlannerLink paper(PaperStyle style) =>
          linkOn(viewModel, notes, (link) => link.paper == style);

      await tap(viewModel, notes, paper(PaperStyle.grid));
      await tap(viewModel, notes, paper(PaperStyle.dotted));

      expect(viewModel.pages, hasLength(book.length + 2));
      final added = viewModel.pages.skip(notes + 1).toList();
      expect(
        [for (final page in added) page.paper.style],
        [PaperStyle.grid, PaperStyle.dotted],
      );
      expect(
        [for (final page in added) page.paper.template!.side],
        [PlannerSide.right, PlannerSide.left],
      );
      // Each takes the place of the page tapped.
      expect(shown, [
        (index: notes + 1, inPlaceOf: notes),
        (index: notes + 2, inPlaceOf: notes),
      ]);
      expect(viewModel.pages[notes].strokes.value, isEmpty);
      // Kept.
      final pages = await PageRepository(db).getPages(planner);
      expect(pages.last.paper.style, PaperStyle.dotted);
    });

    test('tabs of your own get pages of their own', () async {
      final viewModel = await openEditor(notebook: planner);
      final shown = <PageJump>[];
      viewModel.pagesToShow.listen(shown.add);
      final count = viewModel.pages.length;
      final notes = count - 1;

      viewModel
        ..addPlannerTab('  Thesis  ', 0xFF5B8DBE)
        ..addPlannerTab('Organizations', 0xFFE0A458);
      await pumpEventQueue();
      final tabs = viewModel.plannerOwnTabs;
      expect([for (final tab in tabs) tab.name], ['Thesis', 'Organization']);
      // On every page, and kept.
      expect(
        viewModel.pages.every((page) => page.paper.template!.tabs.length == 2),
        isTrue,
      );
      await viewModel.saved;
      final reopened = await openEditor(notebook: planner);
      expect(reopened.plannerOwnTabs, tabs);

      // A tab's first page is made when it's first opened, at the end.
      bool tabOf(PlannerLink link) => link.section == tabs.first.id;
      await tap(viewModel, 0, linkOn(viewModel, 0, tabOf));
      expect(viewModel.pages, hasLength(count + 1));
      final first = viewModel.pages.last.paper.template!;
      expect(
        (first.kind, first.section),
        (PlannerPageKind.notes, tabs.first.id),
      );
      expect(plannerTitle(first), 'Thesis');
      expect(shown.last, (index: count, inPlaceOf: 0));
      // Opened again, it's the same page.
      await tap(viewModel, 2, linkOn(viewModel, 2, tabOf));
      expect(viewModel.pages, hasLength(count + 1));
      expect(shown.last, (index: count, inPlaceOf: 2));

      // Its papers add pages to it, and the notes section's to that.
      await tap(
        viewModel,
        count,
        linkOn(viewModel, count, (link) => link.paper == PaperStyle.grid),
      );
      await tap(
        viewModel,
        notes,
        linkOn(viewModel, notes, (link) => link.paper == PaperStyle.dotted),
      );
      expect(viewModel.pages, hasLength(count + 3));
      expect(viewModel.pages[notes + 1].paper.template!.section, isNull);
      expect(viewModel.pages[notes + 1].paper.style, PaperStyle.dotted);
      expect(viewModel.pages.last.paper.template!.section, tabs.first.id);
      expect(viewModel.pages.last.paper.style, PaperStyle.grid);
      expect(viewModel.sectionPageCount(tabs.first.id), 2);
      expect(viewModel.sectionPageCount(tabs.last.id), 0);

      // Renamed and recolored on every page.
      viewModel.changePlannerTab(
        tabs.first.copyWith(name: 'My thesis', color: 0xFF5E9E8B),
      );
      expect(plannerTitle(viewModel.pages.last.paper.template!), 'My thesis');
      expect(
        viewModel.pages.first.paper.template!.tabs.first.color,
        0xFF5E9E8B,
      );

      // Deleted with its pages.
      viewModel.deletePlannerTab(tabs.first.id);
      await viewModel.saved;
      expect(viewModel.pages, hasLength(count + 1));
      expect(viewModel.plannerOwnTabs.map((tab) => tab.name), ['Organization']);
      final saved = await PageRepository(db).getPages(planner);
      expect(saved, hasLength(count + 1));
      expect(
        saved.every((page) => page.paper.template!.section == null),
        isTrue,
      );
      expect(saved.first.paper.template!.tabs.single.name, 'Organization');
    });

    test('has room for six tabs of your own', () async {
      final viewModel = await openEditor(notebook: planner);

      for (var i = 0; i < PlannerTab.most + 2; i++) {
        viewModel.addPlannerTab('Tab $i', 0xFF5B8DBE);
      }
      viewModel.addPlannerTab('   ', 0xFF5B8DBE);

      expect(viewModel.plannerOwnTabs, hasLength(PlannerTab.most));
    });
  });

  group('day pages', () {
    // A binder planner as phones make it: pages alone, weeks but no days.
    late String planner;

    setUp(() async {
      planner = (await NotebookRepository(db).createNotebook(
        'Planner',
        planner: PlannerTemplate.book(start: DateTime(2027, 1), binder: true),
      )).id;
    });

    Future<void> tap(EditorViewModel viewModel, int index, PlannerLink link) {
      final page = viewModel.pages[index];
      final at = link.area.center;
      viewModel
        ..pointerDown(page, _pen(at.dx, at.dy))
        ..pointerUp(_pen(at.dx, at.dy, ms: 50));
      return pumpEventQueue();
    }

    PlannerLink linkOn(
      EditorViewModel viewModel,
      int index,
      bool Function(PlannerLink) which,
    ) {
      final page = viewModel.pages[index];
      return plannerPrint(
        page.paper.template!,
        Size(page.width, page.height),
      ).links.firstWhere(which);
    }

    bool Function(PlannerLink) dayLink(DateTime day) =>
        (link) => link.kind == PlannerPageKind.day && link.date == day;
    bool addsNotes(PlannerLink link) => link.kind == PlannerPageKind.dayNotes;

    int pageOf(
      EditorViewModel viewModel,
      PlannerPageKind kind,
      DateTime date,
    ) => viewModel.pages.indexWhere(
      (page) =>
          page.paper.template?.kind == kind &&
          page.paper.template?.date == date,
    );

    test('a day gets its page when first opened, after its week', () async {
      final viewModel = await openEditor(notebook: planner);
      final shown = <PageJump>[];
      viewModel.pagesToShow.listen(shown.add);
      final january = pageOf(
        viewModel,
        PlannerPageKind.month,
        DateTime(2027, 1),
      );
      final count = viewModel.pages.length;

      await tap(
        viewModel,
        january,
        linkOn(viewModel, january, dayLink(DateTime(2027, 1, 6))),
      );

      expect(viewModel.pages, hasLength(count + 1));
      final day = pageOf(viewModel, PlannerPageKind.day, DateTime(2027, 1, 6));
      expect(
        day,
        pageOf(viewModel, PlannerPageKind.week, DateTime(2027, 1, 4)) + 1,
      );
      // It takes the month's place on screen.
      expect(shown, [(index: day, inPlaceOf: january)]);
      // Kept.
      await viewModel.saved;
      final saved = await PageRepository(db).getPages(planner);
      expect(saved[day].paper.template?.kind, PlannerPageKind.day);
      expect(saved[day].paper.template?.date, DateTime(2027, 1, 6));
      expect(saved[day].paper.template?.binder, isTrue);
    });

    test("a week's days keep their order, and each has one page", () async {
      final viewModel = await openEditor(notebook: planner);
      final january = pageOf(
        viewModel,
        PlannerPageKind.month,
        DateTime(2027, 1),
      );
      Future<void> open(DateTime day) =>
          tap(viewModel, january, linkOn(viewModel, january, dayLink(day)));

      await open(DateTime(2027, 1, 8));
      await open(DateTime(2027, 1, 5));
      final count = viewModel.pages.length;
      await open(DateTime(2027, 1, 8));

      expect(viewModel.pages, hasLength(count));
      final week = pageOf(
        viewModel,
        PlannerPageKind.week,
        DateTime(2027, 1, 4),
      );
      expect(
        pageOf(viewModel, PlannerPageKind.day, DateTime(2027, 1, 5)),
        week + 1,
      );
      expect(
        pageOf(viewModel, PlannerPageKind.day, DateTime(2027, 1, 8)),
        week + 2,
      );
    });

    test('a day whose week starts in the month before goes after it', () async {
      final viewModel = await openEditor(notebook: planner);
      final shown = <PageJump>[];
      viewModel.pagesToShow.listen(shown.add);
      final april = pageOf(viewModel, PlannerPageKind.month, DateTime(2027, 4));

      await tap(
        viewModel,
        april,
        linkOn(viewModel, april, dayLink(DateTime(2027, 4, 2))),
      );

      final day = pageOf(viewModel, PlannerPageKind.day, DateTime(2027, 4, 2));
      expect(
        day,
        pageOf(viewModel, PlannerPageKind.week, DateTime(2027, 3, 29)) + 1,
      );
      expect(
        pageOf(viewModel, PlannerPageKind.month, DateTime(2027, 4)),
        april + 1,
      );
      // In place of the month as the screen shows it, before the day's
      // page went in front of it.
      expect(shown, [(index: day, inPlaceOf: april)]);
    });

    test("a day's notes pages follow it, in order", () async {
      final viewModel = await openEditor(notebook: planner);
      final shown = <PageJump>[];
      viewModel.pagesToShow.listen(shown.add);
      // As Today does, from the page being viewed.
      viewModel.showPlannerPage(PlannerPageKind.day, DateTime(2027, 1, 6));
      await pumpEventQueue();
      final day = pageOf(viewModel, PlannerPageKind.day, DateTime(2027, 1, 6));
      expect(shown.single, (index: day, inPlaceOf: 0));

      await tap(viewModel, day, linkOn(viewModel, day, addsNotes));
      await tap(viewModel, day + 1, linkOn(viewModel, day + 1, addsNotes));
      await tap(viewModel, day, linkOn(viewModel, day, addsNotes));

      expect(
        [
          for (final page in viewModel.pages.skip(day).take(5))
            page.paper.template?.kind,
        ],
        [
          PlannerPageKind.day,
          PlannerPageKind.dayNotes,
          PlannerPageKind.dayNotes,
          PlannerPageKind.dayNotes,
          PlannerPageKind.week,
        ],
      );
      for (final page in viewModel.pages.skip(day + 1).take(3)) {
        expect(page.paper.template?.date, DateTime(2027, 1, 6));
        expect(page.paper.style, PaperStyle.blank);
      }
      expect(shown.skip(1), [
        (index: day + 1, inPlaceOf: day),
        (index: day + 2, inPlaceOf: day + 1),
        (index: day + 3, inPlaceOf: day),
      ]);
      // Notes are about their day.
      viewModel.setCurrentPage(day + 2);
      expect(viewModel.plannerDay, DateTime(2027, 1, 6));
    });

    test('its to-dos tick off on it, and its hours and "+ To-do" add '
        'entries', () async {
      final reminders = FakeReminders();
      final entries = PlannerRepository(db);
      final now = DateTime.utc(2027);
      PlanItem todo(String title, {bool done = false}) => PlanItem(
        id: '',
        title: title,
        kind: PlanKind.todo,
        startsAt: DateTime(2027, 1, 6).toUtc(),
        allDay: true,
        done: done,
        createdAt: now,
        updatedAt: now,
      );
      await entries.add(todo('Read'));
      await entries.add(todo('Essay', done: true));
      final viewModel = await openEditor(
        notebook: planner,
        plannerRepository: entries,
        reminderRepository: ReminderRepository(reminders, clock: () => now),
      );
      viewModel.showPlannerPage(PlannerPageKind.day, DateTime(2027, 1, 6));
      await pumpEventQueue();
      final day = pageOf(viewModel, PlannerPageKind.day, DateTime(2027, 1, 6));
      final page = viewModel.pages[day];
      Offset boxOf(String title) {
        final label = plannerEntries(
          page.paper.template!,
          Size(page.width, page.height),
          viewModel.plannerFill.value.items,
          const {},
        ).singleWhere((label) => label.content == title);
        return Offset(label.x - 11, label.y + 5);
      }

      Future<void> tapAt(Offset at) {
        viewModel
          ..pointerDown(page, _pen(at.dx, at.dy))
          ..pointerUp(_pen(at.dx, at.dy, ms: 50));
        return pumpEventQueue();
      }

      Future<Map<String, bool>> done() async => {
        for (final item in await entries.items()) item.title: item.done,
      };

      await tapAt(boxOf('Read'));
      expect(await done(), {'Read': true, 'Essay': true});
      await tapAt(boxOf('Essay'));
      expect(await done(), {'Read': true, 'Essay': false});
      // Taps, not dots.
      expect(page.strokes.value, isEmpty);

      final adds = <PlanAdd>[];
      viewModel.entriesToAdd.listen(adds.add);
      await tap(
        viewModel,
        day,
        linkOn(
          viewModel,
          day,
          (link) => link.add == PlannerAdd.atHour && link.date.hour == 15,
        ),
      );
      await tap(
        viewModel,
        day,
        linkOn(viewModel, day, (link) => link.add == PlannerAdd.todo),
      );
      expect(adds, [
        (day: DateTime(2027, 1, 6), hour: 15, todo: false),
        (day: DateTime(2027, 1, 6), hour: null, todo: true),
      ]);
      expect(page.strokes.value, isEmpty);

      // What the form makes is added, with its reminder.
      await viewModel.addPlanEntry(
        PlanItem(
          id: '',
          title: 'Study group',
          kind: PlanKind.event,
          startsAt: DateTime(2027, 1, 6, 15).toUtc(),
          remindBefore: const Duration(minutes: 10),
          createdAt: now,
          updatedAt: now,
        ),
      );
      await pumpEventQueue();
      expect([
        for (final item in viewModel.plannerFill.value.items) item.title,
      ], contains('Study group'));
      expect(reminders.askedToNotify, 1);
      expect(
        [
          for (final reminder in reminders.scheduled.values)
            reminder.at.toUtc(),
        ],
        [DateTime(2027, 1, 6, 14, 50).toUtc()],
      );
    });

    test("its day pages' parts and clock change on every page", () async {
      final viewModel = await openEditor(notebook: planner);
      viewModel.showPlannerPage(PlannerPageKind.day, DateTime(2027, 1, 6));
      await pumpEventQueue();
      final now = viewModel.plannerDayPage!;
      expect(
        (now.template.kind, now.template.date, now.template.day),
        (PlannerPageKind.day, DateTime(2027, 1, 6), const DayPageLayout()),
      );
      const day = DayPageLayout(
        firstHour: 8,
        lastHour: 20,
        parts: {DayPart.schedule, DayPart.water},
      );

      viewModel.setPlannerDayPages(day, clock24: true);
      await pumpEventQueue();

      bool changed(EditorViewModel editor) => editor.pages.every(
        (page) =>
            page.paper.template?.day == day && page.paper.template!.clock24,
      );
      expect(changed(viewModel), isTrue);
      expect(viewModel.plannerDayPage!.template.day, day);
      // Kept, and day pages made later have them too.
      final again = await openEditor(notebook: planner);
      again.showPlannerPage(PlannerPageKind.day, DateTime(2027, 2, 3));
      await pumpEventQueue();
      expect(changed(again), isTrue);
    });

    test('in spreads, a day and its notes make a spread', () async {
      final spreads = (await NotebookRepository(db).createNotebook(
        'Spreads',
        planner: PlannerTemplate.book(
          start: DateTime(2027, 1),
          binder: true,
          spreads: true,
        ),
      )).id;
      final viewModel = await openEditor(notebook: spreads);
      viewModel.showPlannerPage(PlannerPageKind.day, DateTime(2027, 1, 6));
      await pumpEventQueue();
      final day = pageOf(viewModel, PlannerPageKind.day, DateTime(2027, 1, 6));

      await tap(viewModel, day, linkOn(viewModel, day, addsNotes));

      expect(viewModel.pages[day].paper.template?.side, PlannerSide.left);
      expect(viewModel.pages[day + 1].paper.template?.side, PlannerSide.right);
      // The week's right page, the day and its notes, the next week.
      expect(viewModel.pageColumns.sublist(day - 1, day + 3), [1, 0, 1, 0]);
    });

    test('without weeks, a day goes after its month', () async {
      final noWeeks = (await NotebookRepository(db).createNotebook(
        'No weeks',
        planner: PlannerTemplate.book(
          start: DateTime(2027, 1),
          hasWeeks: false,
        ),
      )).id;
      final viewModel = await openEditor(notebook: noWeeks);

      viewModel
        ..showPlannerPage(PlannerPageKind.day, DateTime(2027, 1, 20))
        ..showPlannerPage(PlannerPageKind.day, DateTime(2027, 1, 3));
      await pumpEventQueue();

      final january = pageOf(
        viewModel,
        PlannerPageKind.month,
        DateTime(2027, 1),
      );
      expect(
        pageOf(viewModel, PlannerPageKind.day, DateTime(2027, 1, 3)),
        january + 1,
      );
      expect(
        pageOf(viewModel, PlannerPageKind.day, DateTime(2027, 1, 20)),
        january + 2,
      );
    });
  });

  group('PDF pages', () {
    late FakePdfReader reader;
    late String slides;

    setUp(() async {
      reader = FakePdfReader([const Size(720, 540), const Size(720, 540)]);
      slides = (await PdfRepository(
        db,
        MemoryPdfStore(),
        reader: reader,
      ).importPdf('/Slides.pdf', fileName: 'Slides.pdf')).id;
    });

    test("can't be saved as page designs", () async {
      final viewModel = await openEditor(notebook: slides, pdfReader: reader);

      expect(viewModel.canSaveDesign, isFalse);
      expect(await viewModel.savePageAsDesign('Slide'), isNull);
      expect(await PageDesignRepository(db).designs(), isEmpty);
    });

    test('highlighting snaps to the words, unless switched off', () async {
      final viewModel = await openEditor(notebook: slides, pdfReader: reader);
      final page = viewModel.pages.first;
      reader.opened.single.pages.first.letters = [
        for (var i = 0; i < 10; i++) Rect.fromLTWH(100.0 + i * 8, 100, 8, 12),
      ];
      viewModel.setTool(EditorTool.highlighter);

      Future<void> highlight(double y) async {
        viewModel.pointerDown(page, _pen(110, y));
        // The letters are read as the highlighter touches the page.
        await Future<void>.delayed(Duration.zero);
        viewModel
          ..pointerMove(_pen(140, y + 2, ms: 8))
          ..pointerUp(_pen(170, y - 1, ms: 16));
      }

      await highlight(105);
      final neat = page.strokes.value.single.stroke;
      expect(neat.tool, StrokeTool.highlighterLine);
      expect(neat.points.first.y, 106);
      expect(neat.points.last.y, 106);

      viewModel.setSnapHighlights(false);
      await highlight(105);
      expect(page.strokes.value.last.stroke.tool, StrokeTool.highlighter);
    });

    test('a tap on a link goes to its page or offers its website', () async {
      reader.links = [
        [
          (areas: [const Rect.fromLTWH(600, 20, 60, 20)], page: 1, url: null),
          (
            areas: [const Rect.fromLTWH(20, 500, 100, 12)],
            page: null,
            url: Uri.parse('https://example.com/a'),
          ),
        ],
      ];
      final viewModel = await openEditor(notebook: slides, pdfReader: reader);
      await pumpEventQueue();
      final shown = <PageJump>[];
      final websites = <Uri>[];
      viewModel.pagesToShow.listen(shown.add);
      viewModel.webLinks.listen(websites.add);
      final page = viewModel.pages.first;

      viewModel
        ..pointerDown(page, _pen(630, 30))
        ..pointerUp(_pen(631, 30, ms: 50));
      viewModel
        ..pointerDown(page, _pen(50, 505))
        ..pointerUp(_pen(50, 505, ms: 50));
      await pumpEventQueue();

      // A PDF's link shows the page from its top.
      expect(shown, [(index: 1, inPlaceOf: null)]);
      expect(websites, [Uri.parse('https://example.com/a')]);
      // Taps on links aren't dots.
      expect(page.strokes.value, isEmpty);

      // Writing across a link still writes.
      viewModel
        ..pointerDown(page, _pen(610, 30))
        ..pointerMove(_pen(640, 34, ms: 200))
        ..pointerUp(_pen(700, 40, ms: 500));
      expect(page.strokes.value, hasLength(1));
    });

    test('open their PDF once and close it with the editor', () async {
      final viewModel = newEditor(notebook: slides, pdfReader: reader);
      await viewModel.ready;

      final pdf = reader.opened.single;
      for (final page in viewModel.pages) {
        await page.pdfPage!.drawPng(2);
      }
      expect(
        [for (final page in pdf.pages) page.pngScales],
        [
          [2],
          [2],
        ],
      );
      expect(pdf.closed, isFalse);

      viewModel.dispose();
      expect(pdf.closed, isTrue);
    });

    test('still open when their PDF is missing', () async {
      final errors = <FlutterErrorDetails>[];
      final onError = FlutterError.onError;
      FlutterError.onError = errors.add;
      addTearDown(() => FlutterError.onError = onError);

      final viewModel = await openEditor(
        notebook: slides,
        pdfReader: FakePdfReader(null),
      );

      expect(viewModel.pages, hasLength(2));
      expect(viewModel.pages.map((page) => page.pdfPage), everyElement(isNull));
      expect(errors, hasLength(1));
    });

    test('are blank after the app closed while it read their PDF, until the '
        'user asks for them', () async {
      final folder = await Directory.systemTemp.createTemp('left_out');
      addTearDown(() => folder.delete(recursive: true));
      final fileId = (await pages.getPages(slides)).first.pdf!.fileId;
      File('${folder.path}/$fileId.pdf').createSync();
      File('${folder.path}/reading').writeAsStringSync(fileId);
      final viewModel = newEditor(
        notebook: slides,
        pdfReader: reader,
        pdfStore: MemoryPdfStore()..readings = PdfReadings(() async => folder),
      );
      await viewModel.ready;

      expect(viewModel.leavesOutPdf, isTrue);
      expect(reader.opened, isEmpty);
      expect(viewModel.pages.map((page) => page.pdfPage), everyElement(isNull));

      await viewModel.showLeftOutPdfs();

      expect(viewModel.leavesOutPdf, isFalse);
      expect(reader.opened, hasLength(1));
      expect(
        viewModel.pages.map((page) => page.pdfPage),
        everyElement(isNotNull),
      );
      await pumpEventQueue();
      expect(File('${folder.path}/reading').existsSync(), isFalse);
      viewModel.dispose();
      expect(reader.opened.single.closed, isTrue);
    });

    test('are exported as the PDF pages they are', () async {
      final writer = FakePdfWriter();
      final viewModel = await openEditor(
        notebook: slides,
        pdfReader: reader,
        pdfWriter: writer,
      );

      await viewModel.exportPdf();

      final fileId = (await pages.getPages(slides)).first.pdf!.fileId;
      final written = writer.writes.single;
      expect(written.pages.map((page) => page.pdf), [
        PdfPageRef(fileId: fileId, index: 0),
        PdfPageRef(fileId: fileId, index: 1),
      ]);
      expect(written.pdfPaths, {fileId: '/pdfs/$fileId.pdf'});
      expect(written.pages.first.paper, isEmpty);
      expect(written.pages.first.ink, isEmpty);
    });

    test('new pages take their size but not their PDF', () async {
      final viewModel = await openEditor(notebook: slides, pdfReader: reader);

      final index = viewModel.addPage();
      final added = viewModel.pages[index];
      await viewModel.saved;

      expect((added.width, added.height), (720, 540));
      expect(added.pdfPage, isNull);
      final saved = await pages.getPages(slides);
      expect(saved.map((page) => page.pdf != null), [true, false, true]);
    });
  });

  group('images', () {
    late Directory temp;

    setUp(() async {
      temp = await Directory.systemTemp.createTemp('editor_images_test');
    });

    tearDown(() => temp.delete(recursive: true));

    /// Keeps an image file [width] by [height] pixels for the notebook.
    Future<ImageFile> keepImage(
      String name, {
      int width = 400,
      int height = 300,
    }) async {
      final file = File('${temp.path}/$name')
        ..writeAsBytesSync(fakeImage(width, height));
      return images.importImage(notebookId, file.path, name: name);
    }

    Future<PageImage> placeImage(
      ImageFile file, {
      required String id,
      DateTime? addedAt,
      double rotation = 0,
    }) async {
      final pageId = (await pages.getPages(notebookId)).single.id;
      final image = PageImage(
        id: id,
        pageId: pageId,
        fileId: file.id,
        x: 100,
        y: 100,
        width: 200,
        height: 150,
        rotation: rotation,
        addedAt: addedAt ?? DateTime.utc(2026, 12, 17),
      );
      await pages.applyChange(PageChange(addedImages: [image]));
      return image;
    }

    test('shows the images on each page, bottom first', () async {
      final file = await keepImage('a.png');
      await placeImage(
        file,
        id: 'top',
        addedAt: DateTime.utc(2026, 12, 17, 10),
      );
      await placeImage(
        file,
        id: 'bottom',
        addedAt: DateTime.utc(2026, 12, 17, 9),
      );

      final viewModel = await openEditor();

      expect(viewModel.pages.single.images.value.map((image) => image.id), [
        'bottom',
        'top',
      ]);
      expect(viewModel.pictures[file.id], isNull);
      await Future<void>.delayed(Duration.zero);
      expect(viewModel.pictures[file.id], isNotNull);
      expect(pictureDecoder.decoded, ['/images/${file.id}.png']);
    });

    Future<PageImage> savedImage(EditorViewModel viewModel) async {
      await viewModel.saved;
      return (await pages.getImages(viewModel.pages.single.pageId)).single;
    }

    /// Opens the editor with image 'a' on the page, from (100, 100) to
    /// (300, 250), and selects it with the lasso.
    Future<EditorViewModel> selectImage() async {
      await placeImage(await keepImage('a.png'), id: 'a');
      final viewModel = await openEditor();
      viewModel.setTool(EditorTool.lasso);
      lassoAround(viewModel, const Offset(90, 90), const Offset(310, 260));
      return viewModel;
    }

    test('the lasso selects images it goes around', () async {
      final viewModel = await selectImage();

      expect(viewModel.hasSelection, isTrue);
      expect(viewModel.selectionHasColor, isFalse);
      expect(viewModel.pages.single.selection.value!.images.single.id, 'a');
    });

    test('dragging moves selected images, in one undo step', () async {
      final viewModel = await selectImage();

      drag(viewModel, const Offset(200, 175), const Offset(50, -40));

      final moved = await savedImage(viewModel);
      expect(
        (moved.x, moved.y, moved.width, moved.height),
        (150, 60, 200, 150),
      );
      expect(viewModel.pages.single.images.value.single.x, 150);
      expect(viewModel.hasSelection, isTrue);

      viewModel.undo();

      final restored = await savedImage(viewModel);
      expect((restored.x, restored.y), (100, 100));
      expect(viewModel.pages.single.images.value.single.x, 100);
      expect(viewModel.hasSelection, isFalse);
    });

    test('crops a selected image, in one undo step', () async {
      final viewModel = await selectImage();
      expect(viewModel.selectedImage?.id, 'a');
      expect(
        await viewModel.loadPicture(viewModel.selectedImage!.fileId),
        isNotNull,
      );

      viewModel.cropImage('a', const ImageCrop(0.5, 0, 1, 0.5));

      // What still shows stays where it was.
      final cropped = await savedImage(viewModel);
      expect(
        (cropped.x, cropped.y, cropped.width, cropped.height),
        (200, 100, 100, 75),
      );
      expect(cropped.crop, const ImageCrop(0.5, 0, 1, 0.5));
      expect(
        viewModel.pages.single.selection.value!.images.single.crop,
        cropped.crop,
      );

      viewModel.undo();

      final restored = await savedImage(viewModel);
      expect(
        (restored.x, restored.y, restored.width, restored.height),
        (100, 100, 200, 150),
      );
      expect(restored.crop, ImageCrop.whole);
    });

    test('puts another picture in the place of a turned one', () async {
      final viewModel = await selectImage();
      viewModel.turnSelection();
      final before = await savedImage(viewModel);

      await viewModel.replacePicture('a', fakeImage(600, 800, format: 'jpeg'));

      final after = await savedImage(viewModel);
      expect(after.fileId, isNot(before.fileId));
      expect(after.rotation, before.rotation);
      expect(after.crop, ImageCrop.whole);
      expect((after.width, after.height), (112.5, 150));
      expect(after.frame.center, before.frame.center);
      expect(viewModel.selectedImage?.fileId, after.fileId);

      viewModel.undo();
      expect((await savedImage(viewModel)).fileId, before.fileId);
    });

    test(
      "doesn't put a picture in the place of one no longer selected",
      () async {
        final viewModel = await selectImage();
        final before = await savedImage(viewModel);

        final replacing = viewModel.replacePicture('a', fakeImage(600, 800));
        viewModel.clearSelection();
        await replacing;
        await viewModel.replacePicture('other', fakeImage(600, 800));

        expect((await savedImage(viewModel)).fileId, before.fileId);
        expect(viewModel.canUndo, isFalse);
      },
    );

    test('crops only an image selected alone', () async {
      final viewModel = await selectImage();
      viewModel.cropImage('other', const ImageCrop(0.5, 0, 1, 0.5));
      expect((await savedImage(viewModel)).crop, ImageCrop.whole);

      viewModel.clearSelection();
      expect(viewModel.selectedImage, isNull);
      viewModel.cropImage('a', const ImageCrop(0.5, 0, 1, 0.5));
      expect((await savedImage(viewModel)).crop, ImageCrop.whole);
      expect(viewModel.canUndo, isFalse);
    });

    test('the corner handle resizes images, keeping their shape', () async {
      final viewModel = await selectImage();
      final frame = viewModel.pages.single.selection.value!.frame;

      drag(viewModel, frame.bottomRight, const Offset(100, 75));

      final resized = await savedImage(viewModel);
      expect(resized.x, closeTo(100, 1e-9));
      expect(resized.y, closeTo(100, 1e-9));
      expect(resized.width, closeTo(300, 1e-9));
      expect(resized.height, closeTo(225, 1e-9));
    });

    test('dragging a side stretches images that way only', () async {
      final viewModel = await selectImage();
      final frame = viewModel.pages.single.selection.value!.frame;

      drag(viewModel, frame.centerRight, const Offset(100, 30));

      final stretched = await savedImage(viewModel);
      expect(
        stretched.frame,
        rectNear(const Rect.fromLTWH(100, 100, 300, 150)),
      );

      viewModel.undo();
      expect((await savedImage(viewModel)).width, 200);
    });

    test('the turning handle turns images about their middle, standing '
        'them straight near quarter turns, in one undo step', () async {
      final viewModel = await selectImage();
      final page = viewModel.pages.single;
      final selected = page.selection.value!;
      final handle = selected
          .turnHandle(pixel: 0.5, pageHeight: page.height)
          .handle;
      const middle = Offset(200, 175);
      // From above the middle round to a little below its right.
      final to =
          middle +
          Offset.fromDirection(2 * math.pi / 180, (handle - middle).distance);

      drag(viewModel, handle, to - handle);

      final turned = await savedImage(viewModel);
      expect(turned.rotation, math.pi / 2);
      expect(turned.frame, rectNear(const Rect.fromLTWH(100, 100, 200, 150)));
      expect(
        page.selection.value!.bounds,
        rectNear(Rect.fromCenter(center: middle, width: 150, height: 200)),
      );

      viewModel.undo();

      expect((await savedImage(viewModel)).rotation, 0);
    });

    test('a tap on a turned image selects it only where it shows', () async {
      await placeImage(
        await keepImage('a.png'),
        id: 'a',
        rotation: math.pi / 2,
      );
      final viewModel = await openEditor();
      final page = viewModel.pages.single;
      viewModel.setTool(EditorTool.lasso);

      // Where it was before it turned.
      viewModel
        ..pointerDown(page, _finger(110, 175, pointer: 7))
        ..pointerUp(_finger(110, 175, pointer: 7, ms: 50));
      expect(viewModel.hasSelection, isFalse);

      viewModel
        ..pointerDown(page, _finger(200, 90, pointer: 7))
        ..pointerUp(_finger(200, 90, pointer: 7, ms: 50));
      expect(page.selection.value?.images.single.id, 'a');
    });

    test('turns the selection a quarter turn, ink and images together, in '
        'one undo step', () async {
      await placeImage(await keepImage('a.png'), id: 'a');
      final viewModel = await openEditor();
      drawLine(viewModel, (x, y, ms) => _finger(x, y, ms: ms));
      viewModel.setTool(EditorTool.lasso);
      lassoAround(viewModel, Offset.zero, const Offset(310, 260));
      final middle = viewModel.pages.single.selection.value!.bounds.center;
      // Where a point ends up a quarter turn clockwise about the middle.
      Offset quarter(Offset point) =>
          middle + Offset(middle.dy - point.dy, point.dx - middle.dx);

      viewModel.turnSelection();

      final image = await savedImage(viewModel);
      expect(image.rotation, math.pi / 2);
      expect(image.frame.center, offsetNear(quarter(const Offset(200, 175))));
      final stroke = (await pages.getStrokes(viewModel.pages.single.pageId))
          .single;
      expect(
        Offset(stroke.points.first.x, stroke.points.first.y),
        offsetNear(quarter(const Offset(10, 10)), tolerance: 1e-3),
      );
      expect(viewModel.hasSelection, isTrue);

      viewModel.undo();

      expect((await savedImage(viewModel)).rotation, 0);
      final restored = (await pages.getStrokes(viewModel.pages.single.pageId))
          .single;
      expect(restored.points.first.x, closeTo(10, 1e-3));
      expect(viewModel.canUndo, isTrue);
    });

    test('a tap with the lasso selects the image on top there', () async {
      final file = await keepImage('a.png');
      await placeImage(file, id: 'below', addedAt: DateTime.utc(2026, 12, 17));
      await placeImage(file, id: 'above', addedAt: DateTime.utc(2026, 12, 18));
      final viewModel = await openEditor();
      viewModel.setTool(EditorTool.lasso);

      viewModel
        ..pointerDown(viewModel.pages.single, _finger(160, 160, pointer: 7))
        ..pointerUp(_finger(160, 160, pointer: 7, ms: 50));

      expect(viewModel.pages.single.selection.value!.images.single.id, 'above');
    });

    test('a lasso around ink on an image selects just the ink', () async {
      final file = await keepImage('a.png');
      final pageId = (await pages.getPages(notebookId)).single.id;
      await pages.applyChange(
        PageChange(
          addedImages: [
            PageImage(
              id: 'big',
              pageId: pageId,
              fileId: file.id,
              x: 0,
              y: 0,
              width: 500,
              height: 500,
              addedAt: DateTime.utc(2026, 12, 17),
            ),
          ],
        ),
      );
      final viewModel = await openEditor();
      viewModel
        ..pointerDown(viewModel.pages.single, _finger(100, 100))
        ..pointerMove(_finger(110, 100, ms: 8))
        ..pointerUp(_finger(120, 100, ms: 16))
        ..setTool(EditorTool.lasso);

      lassoAround(viewModel, const Offset(90, 90), const Offset(140, 120));

      final selected = viewModel.pages.single.selection.value!;
      expect(selected.strokes, hasLength(1));
      expect(selected.images, isEmpty);
    });

    test('deletes selected images, and undo brings them back', () async {
      final viewModel = await selectImage();

      viewModel.deleteSelection();

      expect(viewModel.hasSelection, isFalse);
      expect(viewModel.pages.single.images.value, isEmpty);
      await viewModel.saved;
      expect(await pages.getImages(viewModel.pages.single.pageId), isEmpty);

      viewModel.undo();

      expect(viewModel.pages.single.images.value.single.id, 'a');
      expect((await savedImage(viewModel)).id, 'a');
    });

    test('recoloring leaves images alone', () async {
      final viewModel = await selectImage();

      viewModel.recolorSelection(0xFFD32F2F);

      expect(viewModel.hasSelection, isTrue);
      expect(viewModel.canUndo, isFalse);
      expect(viewModel.recentColors, isEmpty);
    });

    test("when fingers don't draw, they move the selection instead of the "
        'page', () async {
      await placeImage(await keepImage('a.png'), id: 'a');
      final viewModel = await openEditor();
      await viewModel.setDrawWithFinger(false);
      viewModel
        ..setTool(EditorTool.lasso)
        ..pointerDown(viewModel.pages.single, _pen(90, 90))
        ..pointerMove(_pen(310, 90, ms: 8))
        ..pointerMove(_pen(310, 260, ms: 16))
        ..pointerMove(_pen(90, 260, ms: 24))
        ..pointerUp(_pen(90, 91, ms: 32));
      expect(viewModel.hasSelection, isTrue);

      viewModel
        ..pointerDown(viewModel.pages.single, _finger(200, 175, pointer: 3))
        ..pointerMove(_finger(220, 175, pointer: 3, ms: 8));
      expect(viewModel.dragsWithFinger, isTrue);
      viewModel.pointerUp(_finger(250, 175, pointer: 3, ms: 16));

      expect(viewModel.dragsWithFinger, isFalse);
      expect((await savedImage(viewModel)).x, 150);

      // Elsewhere, a finger neither draws nor lets go of the selection.
      viewModel
        ..pointerDown(viewModel.pages.single, _finger(450, 450, pointer: 4))
        ..pointerUp(_finger(460, 450, pointer: 4, ms: 8));
      expect(viewModel.hasSelection, isTrue);
      expect(viewModel.pages.single.strokes.value, isEmpty);
    });

    test('exports images under the ink, selected ones too', () async {
      final file = await keepImage('a.png');
      await placeImage(file, id: 'a');
      final writer = FakePdfWriter();
      final viewModel = await openEditor(pdfWriter: writer);
      viewModel.setTool(EditorTool.lasso);
      lassoAround(viewModel, const Offset(90, 90), const Offset(310, 260));
      expect(viewModel.hasSelection, isTrue);

      await viewModel.exportPdf();

      final exported = writer.writes.single.pages.single.images.single;
      expect(exported.path, '/images/${file.id}.png');
      expect(exported.format, ImageFormat.png);
      expect(
        (exported.x, exported.y, exported.width, exported.height),
        (100, 100, 200, 150),
      );
    });

    test('opening a notebook deletes images deleted before', () async {
      final shown = await keepImage('shown.png');
      final deleted = await keepImage('deleted.png');
      await placeImage(shown, id: 'shown');
      final gone = await placeImage(deleted, id: 'gone');
      await pages.applyChange(PageChange(removedImages: [gone]));

      await openEditor();

      expect(await imageStore.fileIds(), {shown.id});
    });

    /// Writes an image file [width] by [height] pixels, to add.
    ({String path, String name}) imageFile(
      String name, {
      int width = 400,
      int height = 300,
    }) {
      final file = File('${temp.path}/$name')
        ..writeAsBytesSync(fakeImage(width, height));
      return (path: file.path, name: name);
    }

    test('adds images where asked, selected, in one undo step', () async {
      final viewModel = await openEditor();
      final page = viewModel.pages.single;

      final failed = await viewModel.addImages(
        page,
        [imageFile('capture.png')],
        center: const Offset(300, 400),
        pointsPerPixel: 0.5,
      );

      expect(failed, 0);
      final added = await savedImage(viewModel);
      expect(
        (added.x, added.y, added.width, added.height),
        (200, 325, 200, 150),
      );
      expect(page.images.value.single.id, added.id);
      expect(page.selection.value!.images.single.id, added.id);
      expect(viewModel.hasSelection, isTrue);
      expect(await images.load(added.fileId), isNotNull);

      viewModel.undo();

      expect(page.images.value, isEmpty);
      await viewModel.saved;
      expect(await pages.getImages(page.pageId), isEmpty);
    });

    test(
      'a big image shrinks to fit most of the page, and stays on it',
      () async {
        final viewModel = await openEditor();
        final page = viewModel.pages.single;

        await viewModel.addImages(
          page,
          [imageFile('photo.jpg', width: 4000, height: 3000)],
          center: Offset.zero,
          pointsPerPixel: 1,
        );

        final added = await savedImage(viewModel);
        expect(added.width, closeTo(page.width * 0.8, 1e-9));
        expect(added.height, closeTo(page.width * 0.8 * 3 / 4, 1e-9));
        expect((added.x, added.y), (0, 0));
      },
    );

    test('each image comes a little below and right of the one before, on '
        'top of it', () async {
      final viewModel = await openEditor();
      final page = viewModel.pages.single;

      await viewModel.addImages(
        page,
        [imageFile('first.png'), imageFile('second.png')],
        center: const Offset(300, 400),
        pointsPerPixel: 0.5,
      );

      final [first, second] = page.images.value;
      expect((first.x, first.y), (200, 325));
      expect((second.x, second.y), (224, 349));
      expect(page.selection.value!.images, hasLength(2));
      viewModel.undo();
      expect(page.images.value, isEmpty);
    });

    test("counts the files it couldn't add", () async {
      final viewModel = await openEditor();
      final notes = File('${temp.path}/notes.txt')..writeAsStringSync('hello');

      final failed = await viewModel.addImages(
        viewModel.pages.single,
        [(path: notes.path, name: 'notes.txt'), imageFile('capture.png')],
        center: const Offset(300, 400),
        pointsPerPixel: 0.5,
      );

      expect(failed, 1);
      expect(viewModel.pages.single.images.value, hasLength(1));
    });

    test(
      'takes images dropped from other apps while the notebook is open',
      () async {
        final viewModel = newEditor();
        expect(droppedImages.accepting, isFalse);

        await viewModel.ready;
        expect(droppedImages.accepting, isTrue);
        final drops = <ImageDrop>[];
        viewModel.onImagesDropped.listen(drops.add);
        const drop = ImageDrop(
          x: 10,
          y: 20,
          files: [(path: '/cache/dropped/0/a.png', name: 'a.png')],
        );
        droppedImages.drop(drop);
        expect(drops, [drop]);

        viewModel.dispose();
        expect(droppedImages.accepting, isFalse);
      },
    );

    test('knows when images are dragged over it', () async {
      final viewModel = await openEditor();
      var changes = 0;
      viewModel.addListener(() => changes++);

      droppedImages.hover(true);
      expect(viewModel.imagesDraggedOver, isTrue);

      droppedImages.hover(false);
      expect(viewModel.imagesDraggedOver, isFalse);
      expect(changes, 2);
    });

    test('adds nothing when no file is an image', () async {
      final viewModel = await openEditor();
      final notes = File('${temp.path}/notes.txt')..writeAsStringSync('hello');

      final failed = await viewModel.addImages(
        viewModel.pages.single,
        [(path: notes.path, name: 'notes.txt')],
        center: const Offset(300, 400),
        pointsPerPixel: 0.5,
      );

      expect(failed, 1);
      expect(viewModel.hasSelection, isFalse);
      expect(viewModel.canUndo, isFalse);
    });

    group('stickers', () {
      const corner = StrokePoint(x: 10, y: 5, pressure: 0.5, time: 0);
      const end = StrokePoint(x: 90, y: 45, pressure: 0.7, time: 8);

      /// A sticker 100 by 50 points: a picture filling it, showing its right
      /// half, and a line across it.
      Future<Sticker> saveSticker({double width = 100, double height = 50}) =>
          stickers.addSticker(
            width: width,
            height: height,
            ink: const [
              StickerInk(
                tool: StrokeTool.pen,
                color: 0xFF112233,
                width: 2,
                points: [corner, end],
              ),
            ],
            images: [
              (
                bytes: fakeImage(40, 10),
                name: 'Star.png',
                format: ImageFormat.png,
                x: 0,
                y: 0,
                width: width,
                height: height,
                crop: const ImageCrop(0.5, 0, 1, 1),
                rotation: 0,
              ),
            ],
          );

      test('saves the selection as a sticker, from its top left', () async {
        await placeImage(await keepImage('a.png'), id: 'a');
        final viewModel = await openEditor();
        drawLine(viewModel, (x, y, ms) => _finger(x, y, ms: ms));
        viewModel.setTool(EditorTool.lasso);
        lassoAround(viewModel, Offset.zero, const Offset(310, 260));
        final bounds = viewModel.pages.single.selection.value!.bounds;

        await viewModel.saveSticker();

        final sticker = (await stickers.stickers()).single;
        expect((sticker.width, sticker.height), (bounds.width, bounds.height));
        final image = sticker.images.single;
        expect(
          (image.x, image.y, image.width, image.height),
          (100 - bounds.left, 100 - bounds.top, 200.0, 150.0),
        );
        expect((image.name, image.format), ('a.png', ImageFormat.png));
        expect(await stickers.readImage(image), fakeImage(400, 300));
        final ink = sticker.ink.single;
        expect(
          (ink.points.first.x, ink.points.first.y),
          (10 - bounds.left, 10 - bounds.top),
        );
        // The page stays as it was.
        expect(await savedStrokeCount(viewModel), 1);
        expect((await savedImage(viewModel)).x, 100);
        expect(viewModel.hasSelection, isTrue);
      });

      test('keeps turned pictures turned in stickers', () async {
        await placeImage(
          await keepImage('a.png'),
          id: 'a',
          rotation: math.pi / 2,
        );
        final viewModel = await openEditor();
        viewModel.setTool(EditorTool.lasso);
        lassoAround(viewModel, const Offset(90, 60), const Offset(310, 290));

        await viewModel.saveSticker();

        final sticker = (await stickers.stickers()).single;
        expect((sticker.width, sticker.height), (150, 200));
        final saved = sticker.images.single;
        expect(saved.rotation, math.pi / 2);
        expect(
          (saved.x, saved.y, saved.width, saved.height),
          (-25, 25, 200, 150),
        );

        viewModel.clearSelection();
        await viewModel.addSticker(
          viewModel.pages.single,
          sticker,
          center: const Offset(300, 400),
        );
        await viewModel.saved;

        final placed = (await pages.getImages(viewModel.pages.single.pageId))
            .singleWhere((image) => image.id != 'a');
        expect(placed.rotation, math.pi / 2);
        expect(placed.frame.center, offsetNear(const Offset(300, 400)));
      });

      test('puts a sticker on the page, selected, in one undo step', () async {
        final sticker = await saveSticker();
        final viewModel = await openEditor();

        final failed = await viewModel.addSticker(
          viewModel.pages.single,
          sticker,
          center: const Offset(300, 400),
        );

        expect(failed, 0);
        final image = await savedImage(viewModel);
        expect(
          (image.x, image.y, image.width, image.height),
          (250, 375, 100, 50),
        );
        expect(image.crop, const ImageCrop(0.5, 0, 1, 1));
        final file = await images.readFile(image.fileId);
        expect(file.bytes, fakeImage(40, 10));
        expect(file.name, 'Star.png');
        final stroke = (await pages.getStrokes(viewModel.pages.single.pageId))
            .single;
        expect(
          (stroke.tool, stroke.color, stroke.width),
          (StrokeTool.pen, 0xFF112233, 2.0),
        );
        expect(
          [for (final point in stroke.points) (point.x, point.y)],
          [(260.0, 380.0), (340.0, 420.0)],
        );
        expect(stroke.points.last.pressure, closeTo(0.7, 1e-6));
        final selected = viewModel.pages.single.selection.value!;
        expect(selected.strokes.single.stroke.id, stroke.id);
        expect(selected.images.single.id, image.id);

        viewModel.undo();

        expect(await savedStrokeCount(viewModel), 0);
        expect(await pages.getImages(viewModel.pages.single.pageId), isEmpty);
      });

      test('keeps one copy of a sticker picture in a notebook', () async {
        final sticker = await saveSticker();
        final viewModel = await openEditor();
        final page = viewModel.pages.single;

        await viewModel.addSticker(
          page,
          sticker,
          center: const Offset(100, 100),
        );
        await viewModel.addSticker(
          page,
          sticker,
          center: const Offset(300, 300),
        );

        await viewModel.saved;
        final placed = await pages.getImages(page.pageId);
        expect(placed, hasLength(2));
        expect(placed.first.fileId, placed.last.fileId);
        expect(await db.select(db.imageFiles).get(), hasLength(1));
      });

      test('makes stickers too big for the page smaller', () async {
        final sticker = await saveSticker(width: 2000, height: 1000);
        final viewModel = await openEditor();
        final page = viewModel.pages.single;

        await viewModel.addSticker(page, sticker, center: Offset.zero);

        final scale = page.width * 0.8 / 2000;
        final image = await savedImage(viewModel);
        expect(
          (image.x, image.y, image.width, image.height),
          (0, 0, 2000 * scale, 1000 * scale),
        );
        final stroke = (await pages.getStrokes(page.pageId)).single;
        expect(stroke.width, 2 * scale);
        expect(stroke.points.first.x, closeTo(10 * scale, 1e-4));
      });

      test("leaves out sticker pictures that can't be read", () async {
        final sticker = await saveSticker();
        stickerStore.files.clear();
        final viewModel = await openEditor();

        final failed = await viewModel.addSticker(
          viewModel.pages.single,
          sticker,
          center: const Offset(300, 400),
        );

        expect(failed, 1);
        expect(await savedStrokeCount(viewModel), 1);
        expect(await pages.getImages(viewModel.pages.single.pageId), isEmpty);
      });
    });

    group('copying', () {
      /// Opens the editor with image 'a' and a line on the page, and selects
      /// both.
      Future<EditorViewModel> selectBoth() async {
        await placeImage(await keepImage('a.png'), id: 'a');
        final viewModel = await openEditor();
        drawLine(viewModel, (x, y, ms) => _finger(x, y, ms: ms));
        viewModel.setTool(EditorTool.lasso);
        lassoAround(viewModel, Offset.zero, const Offset(310, 260));
        return viewModel;
      }

      test('copies the selection to another notebook', () async {
        final viewModel = await selectBoth();
        final bounds = viewModel.pages.single.selection.value!.bounds;
        expect(viewModel.offersPaste, isFalse);

        await viewModel.copySelection();

        // The page stays as it was.
        expect(viewModel.hasSelection, isFalse);
        expect(viewModel.offersPaste, isTrue);
        expect(await savedStrokeCount(viewModel), 1);
        expect((await savedImage(viewModel)).x, 100);

        // Pasting works even with the notebook it's from gone.
        imageStore.files.clear();
        final other = await NotebookRepository(db).createNotebook('Chemistry');
        final there = await openEditor(notebook: other.id);
        there.setTool(EditorTool.pen);
        expect(there.offersPaste, isTrue);

        await there.paste(there.pages.single, center: const Offset(300, 400));

        final shift = const Offset(300, 400) - bounds.center;
        final image = await savedImage(there);
        expect(
          image.frame,
          rectNear(
            const Rect.fromLTWH(100, 100, 200, 150).shift(shift),
            tolerance: 1e-4,
          ),
        );
        final file = await images.readFile(image.fileId);
        expect(file.name, 'a.png');
        expect(file.bytes, fakeImage(400, 300));
        final row = await (db.select(
          db.imageFiles,
        )..where((row) => row.id.equals(image.fileId))).getSingle();
        expect(row.notebookId, other.id);
        final stroke = (await pages.getStrokes(there.pages.single.pageId))
            .single;
        expect(stroke.points.first.x, closeTo(10 + shift.dx, 1e-4));
        final selected = there.pages.single.selection.value!;
        expect(selected.strokes.single.stroke.id, stroke.id);
        expect(selected.images.single.id, image.id);

        // Once pasted, it's offered with the lasso only.
        there.clearSelection();
        expect(there.offersPaste, isFalse);
        there.setTool(EditorTool.lasso);
        expect(there.offersPaste, isTrue);

        there.undo();
        expect(await savedStrokeCount(there), 0);
        expect(await pages.getImages(there.pages.single.pageId), isEmpty);
      });

      test('pastes in the same notebook with one file for the picture, each '
          'copy a little further than the one before', () async {
        final viewModel = await selectBoth();
        final page = viewModel.pages.single;
        await viewModel.copySelection();

        await viewModel.paste(page, center: const Offset(300, 400));
        final first = page.selection.value!.bounds.center;
        await viewModel.paste(page, center: const Offset(300, 400));
        final second = page.selection.value!.bounds.center;
        await viewModel.paste(page, center: const Offset(200, 500));
        final elsewhere = page.selection.value!.bounds.center;

        expect(first, offsetNear(const Offset(300, 400), tolerance: 1e-4));
        expect(second, offsetNear(const Offset(324, 424), tolerance: 1e-4));
        expect(elsewhere, offsetNear(const Offset(200, 500), tolerance: 1e-4));
        await viewModel.saved;
        final placed = await pages.getImages(page.pageId);
        expect(placed, hasLength(4));
        expect({for (final image in placed) image.fileId}, hasLength(1));
        expect(await db.select(db.imageFiles).get(), hasLength(1));
      });

      test('cuts the selection, in one undo step', () async {
        final viewModel = await selectBoth();
        final page = viewModel.pages.single;

        await viewModel.cutSelection();

        expect(viewModel.hasSelection, isFalse);
        expect(await savedStrokeCount(viewModel), 0);
        expect(await pages.getImages(page.pageId), isEmpty);

        await viewModel.paste(page, center: const Offset(300, 400));
        expect(await savedStrokeCount(viewModel), 1);
        expect(await pages.getImages(page.pageId), hasLength(1));

        viewModel
          ..undo()
          ..undo();
        expect(await savedStrokeCount(viewModel), 1);
        expect((await savedImage(viewModel)).x, 100);
      });

      test('keeps the size of what fits the page, and makes the rest '
          'fit', () async {
        final viewModel = await openEditor();
        final page = viewModel.pages.single;
        Future<Rect> paste(double width, double height) async {
          clips.copy(
            PageClip(
              content: Sticker(
                id: 'copy',
                width: width,
                height: height,
                images: [
                  StickerImage(
                    fileId: 'cells',
                    name: 'Cells.png',
                    format: ImageFormat.png,
                    x: 0,
                    y: 0,
                    width: width,
                    height: height,
                  ),
                ],
                createdAt: DateTime.utc(2026, 12, 23),
              ),
              pictures: {'cells': fakeImage(40, 30)},
            ),
          );
          await viewModel.paste(page, center: Offset.zero);
          return page.selection.value!.images.single.frame;
        }

        expect(
          (await paste(page.width, page.height / 2)).size,
          Size(page.width, page.height / 2),
        );
        expect(
          (await paste(page.width * 2, page.height)).size.width,
          closeTo(page.width, 1e-6),
        );
      });

      test('knows whether the copy or something from another app is '
          'newer', () async {
        final now = DateTime.utc(2026, 12, 23, 8);
        final viewModel = await openEditor(clock: () => now);
        phoneClipboard.copied = now.subtract(const Duration(minutes: 1));
        expect(await viewModel.pastesCopy(), isFalse);

        drawLine(viewModel, (x, y, ms) => _finger(x, y, ms: ms));
        viewModel.setTool(EditorTool.lasso);
        lassoAround(viewModel, Offset.zero, const Offset(50, 50));
        await viewModel.copySelection();
        expect(await viewModel.pastesCopy(), isTrue);

        phoneClipboard.copied = now.add(const Duration(minutes: 1));
        expect(await viewModel.pastesCopy(), isFalse);

        // No picture there, or the phone doesn't say.
        phoneClipboard.copied = null;
        expect(await viewModel.pastesCopy(), isTrue);

        viewModel.forgetCopy();
        expect(viewModel.offersPaste, isFalse);
        expect(await viewModel.pastesCopy(), isFalse);
      });
    });
  });
}
