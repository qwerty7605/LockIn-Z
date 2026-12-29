import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/notebook_repository.dart';
import 'package:lockin_z/data/repositories/page_clip_repository.dart';
import 'package:lockin_z/data/repositories/page_repository.dart';
import 'package:lockin_z/data/repositories/pdf_repository.dart';
import 'package:lockin_z/data/repositories/planner_repository.dart';
import 'package:lockin_z/data/repositories/reminder_repository.dart';
import 'package:lockin_z/data/repositories/settings_repository.dart';
import 'package:lockin_z/data/repositories/sticker_repository.dart';
import 'package:lockin_z/data/services/pdf_readings.dart';
import 'package:lockin_z/domain/models/image_drop.dart';
import 'package:lockin_z/domain/models/notebook_page.dart';
import 'package:lockin_z/domain/models/photo_corners.dart';
import 'package:lockin_z/domain/models/page_change.dart';
import 'package:lockin_z/domain/models/page_image.dart';
import 'package:lockin_z/domain/models/plan_item.dart';
import 'package:lockin_z/ui/editor/widgets/planner_print.dart';
import 'package:lockin_z/domain/models/sticker.dart';
import 'package:lockin_z/domain/models/stroke.dart';
import 'package:lockin_z/domain/models/tool_preferences.dart';
import 'package:lockin_z/ui/crop/widgets/crop_screen.dart';
import 'package:lockin_z/ui/editor/widgets/color_picker.dart';
import 'package:lockin_z/ui/editor/widgets/page_canvas.dart';
import 'package:lockin_z/ui/editor/widgets/page_scroller.dart';
import 'package:lockin_z/ui/editor/widgets/paper_painter.dart';
import 'package:lockin_z/ui/editor/widgets/pdf_page_layer.dart';
import 'package:lockin_z/ui/editor/widgets/player_bar.dart';
import 'package:lockin_z/ui/editor/widgets/tool_bar.dart';
import 'package:lockin_z/ui/stickers/widgets/sticker_painter.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus_platform_interface/share_plus_platform_interface.dart';

import '../../helpers/database.dart';
import '../../helpers/editor.dart';
import '../../helpers/files.dart';
import '../../helpers/images.dart';
import '../../helpers/pdf.dart';
import '../../helpers/photos.dart';
import '../../helpers/recording.dart';
import '../../helpers/reminders.dart';

/// A spot on the first page with room around it, on screen whatever the
/// page's size: pages fill the width, so on tablets they reach below the
/// screen.
/// A place on the first page to draw from, clear of a tool's open options.
Offset _onPage(WidgetTester tester) {
  final page = tester.getRect(find.byType(PageCanvas).first);
  final options = find.byType(ToolOptionsPanel);
  final covered = options.evaluate().isEmpty
      ? Rect.zero
      : tester.getRect(options).inflate(8);
  final places = [
    page.topLeft + const Offset(150, 150),
    page.bottomLeft + const Offset(150, -200),
    page.topRight + const Offset(-250, 150),
    page.bottomRight + const Offset(-250, -200),
  ];
  return places.firstWhere(
    (place) =>
        !covered.contains(place) &&
        !covered.contains(place + const Offset(80, 40)),
    orElse: () => places.first,
  );
}

Future<int> _strokeCount(AppDatabase db) async =>
    (await db.select(db.strokes).get()).length;

/// The buttons filled in on the phone's tool bar.
List<String?> _picked(WidgetTester tester) => [
  for (final button in tester.widgetList<IconButton>(
    find.descendant(
      of: find.byType(CompactToolBar),
      matching: find.byType(IconButton),
    ),
  ))
    if (button.isSelected ?? false) button.tooltip,
];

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

/// Where a handout is in a photo.
const _handout = PhotoCorners(
  topLeft: math.Point(0.2, 0.1),
  topRight: math.Point(0.8, 0.2),
  bottomRight: math.Point(0.9, 0.9),
  bottomLeft: math.Point(0.1, 0.8),
);

void main() {
  setUpAll(() => SharePlatform.instance = _share);
  setUp(_share.shared.clear);

  testWidgetsWithDatabase('shows the notebook name and a blank page', (
    tester,
    db,
  ) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');

    await pumpEditor(tester, db, notebook.id);

    expect(find.text('Biology'), findsOneWidget);
    expect(find.byType(PageCanvas), findsOneWidget);
  });

  testWidgetsWithDatabase('planner links turn the page where it is, and a '
      'day opens on a page of its own', (tester, db) async {
    final planner = await NotebookRepository(db).createNotebook(
      'Planner',
      planner: PlannerTemplate.book(start: DateTime(2027, 1), binder: true),
    );
    final pages = await PageRepository(db).getPages(planner.id);
    await pumpEditor(tester, db, planner.id);
    Rect rectOf(String pageId) => tester.getRect(find.byKey(ValueKey(pageId)));
    // Taps the link of [page] that [which] picks, where it is on screen.
    Future<void> tapLink(
      NotebookPage page,
      Rect onScreen,
      bool Function(PlannerLink) which,
    ) async {
      final link = plannerPrint(
        page.paper.template!,
        Size(page.width, page.height),
      ).links.lastWhere(which);
      final scale = onScreen.width / page.width;
      await tester.tapAt(
        onScreen.topLeft + (link.area.topLeft + const Offset(6, 6)) * scale,
      );
      await tester.pumpAndSettle();
    }

    // January, from the year page: it takes the year's place.
    final year = rectOf(pages[0].id);
    await tapLink(
      pages[0],
      year,
      (link) =>
          link.kind == PlannerPageKind.month && link.date == DateTime(2027, 1),
    );
    final month = rectOf(pages[1].id);
    expect(month.topLeft, year.topLeft);

    // Then a day, which gets its page there.
    await tapLink(
      pages[1],
      month,
      (link) =>
          link.kind == PlannerPageKind.day && link.date == DateTime(2027, 1, 6),
    );
    final now = await PageRepository(db).getPages(planner.id);
    expect(now, hasLength(pages.length + 1));
    final day = now.firstWhere(
      (page) => page.paper.template?.kind == PlannerPageKind.day,
    );
    expect(day.paper.template?.date, DateTime(2027, 1, 6));
    expect(rectOf(day.id).topLeft, month.topLeft);
  });

  testWidgetsWithDatabase('a day page plans something at the hour tapped', (
    tester,
    db,
  ) async {
    final planner = await NotebookRepository(db).createNotebook(
      'Planner',
      planner: PlannerTemplate.book(start: DateTime(2027, 1), binder: true),
    );
    final entries = PlannerRepository(db);
    final reminders = FakeReminders();
    await pumpEditor(
      tester,
      db,
      planner.id,
      planner: entries,
      reminders: ReminderRepository(reminders, clock: () => DateTime.utc(2027)),
    );
    Future<void> tapLink(
      NotebookPage page,
      bool Function(PlannerLink) which,
    ) async {
      final onScreen = tester.getRect(find.byKey(ValueKey(page.id)));
      final link = plannerPrint(
        page.paper.template!,
        Size(page.width, page.height),
      ).links.lastWhere(which);
      final scale = onScreen.width / page.width;
      await tester.tapAt(
        onScreen.topLeft + (link.area.topLeft + const Offset(6, 6)) * scale,
      );
      await tester.pumpAndSettle();
    }

    final pages = await PageRepository(db).getPages(planner.id);
    await tapLink(
      pages[0],
      (link) =>
          link.kind == PlannerPageKind.month && link.date == DateTime(2027, 1),
    );
    await tapLink(
      pages[1],
      (link) =>
          link.kind == PlannerPageKind.day && link.date == DateTime(2027, 1, 6),
    );
    final day = (await PageRepository(db).getPages(planner.id))
        .firstWhere((page) => page.paper.template?.kind == PlannerPageKind.day);
    await tapLink(
      day,
      (link) => link.add == PlannerAdd.atHour && link.date.hour == 15,
    );

    // The form waits for the planner's kinds and the notebooks.
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pumpAndSettle();

    // The form starts at the hour, as an event, which shows there, and
    // with a reminder.
    expect(find.text('Wednesday, January 6, 2027'), findsOneWidget);
    expect(find.text('3:00 PM'), findsOneWidget);
    expect(
      tester.widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'Event')),
      isA<ChoiceChip>().having((chip) => chip.selected, 'selected', isTrue),
    );
    expect(find.text('10 minutes before'), findsOneWidget);
    await tester.enterText(find.widgetWithText(TextField, 'What'), 'Choir');
    await tester.ensureVisible(find.text('Save'));
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(find.text('Added to your calendar.'), findsOneWidget);
    final saved = (await entries.items()).single;
    expect(
      (saved.title, saved.kind.id, saved.startsAt, saved.remindBefore),
      (
        'Choir',
        PlanKind.event.id,
        DateTime(2027, 1, 6, 15).toUtc(),
        const Duration(minutes: 10),
      ),
    );
    expect(reminders.scheduled, hasLength(1));
  });

  testWidgetsWithDatabase("a planner's day pages are picked from its menu", (
    tester,
    db,
  ) async {
    final planner = await NotebookRepository(db).createNotebook(
      'Planner',
      planner: PlannerTemplate.book(start: DateTime(2027, 1), binder: true),
    );
    await pumpEditor(tester, db, planner.id);

    await tester.tap(find.byTooltip('More options'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Day pages'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilterChip, 'Notes'));
    await tester.tap(find.widgetWithText(FilterChip, 'Mood'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('24-hour, 15:00'));
    await tester.tap(find.text('24-hour, 15:00'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('06:00'));
    await tester.tap(find.text('06:00'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('08:00').last);
    await tester.pumpAndSettle();

    // The page shown changes as things are picked.
    final preview = tester
        .widgetList<CustomPaint>(find.byType(CustomPaint))
        .map((paint) => paint.painter)
        .whereType<PaperPainter>()
        .last;
    const picked = DayPageLayout(
      firstHour: 8,
      parts: {DayPart.schedule, DayPart.todo, DayPart.mood},
    );
    expect(preview.paper.template!.day, picked);
    expect(preview.paper.template!.kind, PlannerPageKind.day);

    await tester.ensureVisible(find.text('Save'));
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    for (final page in await PageRepository(db).getPages(planner.id)) {
      expect(
        (page.paper.template!.day, page.paper.template!.clock24),
        (picked, true),
      );
    }
  });

  testWidgetsWithDatabase(
    "a binder planner's own tabs are made from its menu",
    (tester, db) async {
      final planner = await NotebookRepository(db).createNotebook(
        'Planner',
        planner: PlannerTemplate.book(start: DateTime(2027, 1), binder: true),
      );
      await pumpEditor(tester, db, planner.id);
      Future<void> openTabs() async {
        await tester.tap(find.byTooltip('More options'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Your tabs'));
        await tester.pumpAndSettle();
      }

      await openTabs();
      expect(find.text('No tabs of your own yet.'), findsOneWidget);
      await tester.tap(find.text('Add a tab'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Thesis');
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(TextButton, 'Save'));
      await tester.pumpAndSettle();

      expect(find.text('Thesis'), findsOneWidget);
      expect(find.text('No pages yet'), findsOneWidget);
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      for (final page in await PageRepository(db).getPages(planner.id)) {
        expect(page.paper.template!.tabs.single.name, 'Thesis');
      }

      // Deleting it asks first.
      await tester.tap(find.byTooltip('Delete Thesis'));
      await tester.pumpAndSettle();
      expect(find.text('Delete the tab "Thesis"?'), findsOneWidget);
      await tester.tap(find.widgetWithText(TextButton, 'Delete'));
      await tester.pumpAndSettle();
      expect(find.text('No tabs of your own yet.'), findsOneWidget);
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      for (final page in await PageRepository(db).getPages(planner.id)) {
        expect(page.paper.template!.tabs, isEmpty);
      }
    },
  );

  testWidgetsWithDatabase("the page number keeps off a binder planner's tabs", (
    tester,
    db,
  ) async {
    final notes = await NotebookRepository(db).createNotebook('Notes');
    final planner = await NotebookRepository(db).createNotebook(
      'Planner',
      planner: PlannerTemplate.book(start: DateTime(2027, 1), binder: true),
    );
    Rect pageNumber() => tester.getRect(
      find.byWidgetPredicate(
        (widget) =>
            widget is Semantics &&
            (widget.properties.label?.startsWith('Page 1 of') ?? false),
      ),
    );

    await pumpEditor(tester, db, notes.id);
    final screen = tester.getRect(find.byType(PageScroller));
    expect(pageNumber().top, lessThan(screen.center.dy));

    // A new editor, as when the planner is opened from the library.
    await tester.pumpWidget(const SizedBox());
    await pumpEditor(tester, db, planner.id);
    expect(pageNumber().top, greaterThan(screen.center.dy));
    expect(pageNumber().left, lessThan(screen.center.dx));
  });

  testWidgetsWithDatabase('planners without printed tabs have no tabs to add', (
    tester,
    db,
  ) async {
    final planner = await NotebookRepository(db).createNotebook(
      'Planner',
      planner: PlannerTemplate.book(start: DateTime(2027, 1)),
    );
    await pumpEditor(tester, db, planner.id);

    await tester.tap(find.byTooltip('More options'));
    await tester.pumpAndSettle();

    expect(find.text('Day pages'), findsOneWidget);
    expect(find.text('Your tabs'), findsNothing);
  });

  testWidgetsWithDatabase('shows PDF pages under their ink', (
    tester,
    db,
  ) async {
    final reader = FakePdfReader([const Size(720, 540)]);
    final notebook = await PdfRepository(
      db,
      MemoryPdfStore(),
      reader: reader,
    ).importPdf('/Slides.pdf', fileName: 'Slides.pdf');

    await pumpEditor(tester, db, notebook.id, pdfReader: reader);

    expect(
      find.descendant(
        of: find.byType(PageCanvas),
        matching: find.byType(PdfPageLayer),
      ),
      findsOneWidget,
    );
    expect(reader.opened.single.pages.single.drawings, isNotEmpty);
  });

  testWidgetsWithDatabase('asks before showing a PDF the app closed at', (
    tester,
    db,
  ) async {
    final reader = FakePdfReader();
    final notebook = await PdfRepository(
      db,
      MemoryPdfStore(),
      reader: reader,
    ).importPdf('/Slides.pdf', fileName: 'Slides.pdf');
    final fileId = (await PageRepository(db).getPages(notebook.id))
        .single
        .pdf!
        .fileId;
    final folder = Directory.systemTemp.createTempSync('left_out');
    addTearDown(() => folder.deleteSync(recursive: true));
    File('${folder.path}/$fileId.pdf').createSync();
    File('${folder.path}/reading').writeAsStringSync(fileId);
    MemoryPdfStore store() =>
        MemoryPdfStore()..readings = PdfReadings(() async => folder);

    await pumpEditor(
      tester,
      db,
      notebook.id,
      pdfReader: reader,
      pdfStore: store(),
    );
    expect(find.text('Show the PDF?'), findsOneWidget);
    await tester.tap(find.text('Not now'));
    await tester.pumpAndSettle();
    expect(find.byType(PdfPageLayer), findsNothing);

    // It asks each time the notebook opens.
    await tester.pumpWidget(const SizedBox());
    await pumpEditor(
      tester,
      db,
      notebook.id,
      pdfReader: reader,
      pdfStore: store(),
    );
    expect(reader.opened, isEmpty);
    await tester.tap(find.text('Show it'));
    await tester.pumpAndSettle();
    expect(find.byType(PdfPageLayer), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await pumpEditor(
      tester,
      db,
      notebook.id,
      pdfReader: reader,
      pdfStore: store(),
    );
    expect(find.text('Show the PDF?'), findsNothing);
    expect(find.byType(PdfPageLayer), findsOneWidget);
  });

  testWidgetsWithDatabase('exports the notebook as a PDF to share', (
    tester,
    db,
  ) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    await pumpEditor(tester, db, notebook.id);

    await tester.tap(find.byTooltip('More options'));
    await tester.pumpAndSettle();
    // At the bottom of a long menu.
    await tester.ensureVisible(find.text('Export PDF'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Export PDF'));
    await tester.pumpAndSettle();

    final file = _share.shared.single.files!.single;
    expect(file.path, '/exports/Biology.pdf');
    expect(file.mimeType, 'application/pdf');
    expect(find.byType(LinearProgressIndicator), findsNothing);
  });

  testWidgetsWithDatabase('shares the page as an image', (tester, db) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    await pumpEditor(tester, db, notebook.id);

    await tester.tap(find.byTooltip('More options'));
    await tester.pumpAndSettle();
    // At the bottom of a long menu.
    await tester.ensureVisible(find.text('Share page as image'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Share page as image'));
    await tester.pumpAndSettle();

    final file = _share.shared.single.files!.single;
    expect(file.path, '/exports/Biology page 1.png');
    expect(file.mimeType, 'image/png');
  });

  testWidgetsWithDatabase('records audio from the app bar', (tester, db) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    final parts = FakeRecordingParts();
    await pumpEditor(tester, db, notebook.id, recordingParts: parts);

    await tester.tap(find.byTooltip('Record'));
    await tester.pumpAndSettle();

    expect(find.bySemanticsLabel(RegExp('^Recording, ')), findsOneWidget);
    expect(parts.recorder.captures, hasLength(1));

    await tester.tap(find.byTooltip('Stop recording'));
    await tester.pumpAndSettle();

    expect(find.bySemanticsLabel(RegExp('^Recording, ')), findsNothing);
    expect(find.byTooltip('Record'), findsOneWidget);
    final recordings = await db.select(db.recordings).get();
    expect(recordings.single.durationMs, 90000);
  });

  testWidgetsWithDatabase('offers to play a recording once saved', (
    tester,
    db,
  ) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    await pumpEditor(tester, db, notebook.id);
    await tester.tap(find.byTooltip('Record'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Stop recording'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Play'));
    await tester.pumpAndSettle();

    expect(find.byType(PlayerBar), findsOneWidget);
  });

  testWidgetsWithDatabase('only offers that for a moment', (tester, db) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    await pumpEditor(tester, db, notebook.id);
    await tester.tap(find.byTooltip('Record'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Stop recording'));
    await tester.pumpAndSettle();
    expect(find.text('Recording saved.'), findsOneWidget);

    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();

    expect(find.text('Recording saved.'), findsNothing);
  });

  testWidgetsWithDatabase('plays recordings above the tools', (
    tester,
    db,
  ) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    final parts = FakeRecordingParts();
    final recording = await parts.repository(db).startRecording(notebook.id);
    await recording.stop();
    await pumpEditor(tester, db, notebook.id, recordingParts: parts);

    await tester.tap(find.byTooltip('More options'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Recordings'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Recordings'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('1:30'));
    await tester.pumpAndSettle();

    expect(
      parts.player.opened.single.path,
      '/recordings/${recording.recording.id}.m4a',
    );
    expect(find.byType(PlayerBar), findsOneWidget);
    expect(find.byType(CompactToolBar), findsOneWidget);
    expect(find.byTooltip('Pause'), findsOneWidget);

    // As much room at one side as at the other, and play in the middle
    // however long the words of the speed are.
    final bar = tester.getRect(find.byType(PlayerBar));
    Rect inBar(Finder finder) => tester.getRect(
      find.descendant(of: find.byType(PlayerBar), matching: finder),
    );
    for (final (now, next) in [('1×', '1.25×'), ('1.25×', '1×')]) {
      expect(inBar(find.text(now)).left - bar.left, 16);
      expect(inBar(find.text('0:00')).left - bar.left, 16);
      expect(bar.right - inBar(find.text('1:30')).right, 16);
      expect(bar.right - inBar(find.byIcon(LucideIcons.x)).right, 16);
      expect(
        inBar(find.byIcon(Icons.pause)).center.dx,
        closeTo(bar.center.dx, 0.01),
      );
      await tester.tap(find.byTooltip('Playback speed'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(next).last);
      await tester.pumpAndSettle();
    }

    await tester.tap(find.byTooltip('Close player'));
    await tester.pumpAndSettle();

    expect(find.byType(PlayerBar), findsNothing);
    expect(find.byType(CompactToolBar), findsOneWidget);
  });

  testWidgetsWithDatabase('deletes recordings from the list', (
    tester,
    db,
  ) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    final parts = FakeRecordingParts();
    await (await parts.repository(db).startRecording(notebook.id)).stop();
    await pumpEditor(tester, db, notebook.id, recordingParts: parts);
    await tester.tap(find.byTooltip('More options'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Recordings'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Recordings'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Delete recording'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();

    expect(find.text('No recordings left.'), findsOneWidget);
    expect(await db.select(db.recordings).get(), isEmpty);
  });

  testWidgetsWithDatabase('the study timer leaves room for Back', (
    tester,
    db,
  ) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    final now = DateTime.now().toUtc();
    await SettingsRepository(db)
        .changeStudyTimer((timer) => timer.started(now).paused(now));
    final timer = find.byTooltip('Study timer');

    // A phone's top bar has none left, so it floats over the pages.
    await pumpEditor(tester, db, notebook.id);
    expect(
      tester.getRect(timer).top,
      greaterThanOrEqualTo(tester.getRect(find.byType(AppBar).first).bottom),
    );
    expect(
      tester.getSemantics(timer),
      isSemantics(
        label: '25:00 left',
        tooltip: 'Study timer',
        isButton: true,
        hasTapAction: true,
      ),
    );
    await tester.tap(timer);
    await tester.pumpAndSettle();
    expect(find.text('Resume'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await pumpEditor(tester, db, notebook.id, size: const Size(600, 960));
    expect(
      find.descendant(of: find.byType(AppBar), matching: timer),
      findsOneWidget,
    );
    expect(tester.getRect(timer).left, greaterThan(kToolbarHeight));
  });

  group('the name of the notebook', () {
    const long = 'Mathematics in the Modern World';

    Future<RenderParagraph> nameOf(
      WidgetTester tester,
      AppDatabase db,
      String name, {
      Size size = const Size(360, 640),
    }) async {
      final notebook = await NotebookRepository(db).createNotebook(name);
      await pumpEditor(tester, db, notebook.id, size: size);
      expect(tester.takeException(), isNull);
      return tester.renderObject<RenderParagraph>(
        find.descendant(
          of: find.byType(AppBar).first,
          matching: find.text(name),
        ),
      );
    }

    testWidgetsWithDatabase('is above the buttons on a phone, all of it', (
      tester,
      db,
    ) async {
      final name = await nameOf(tester, db, long);
      expect(name.didExceedMaxLines, isFalse);
      final at = tester.getRect(find.text(long));
      final buttons = tester.getRect(find.byTooltip('Undo'));
      expect(at.top, greaterThanOrEqualTo(0));
      expect(at.bottom, lessThanOrEqualTo(buttons.top));
    });

    testWidgetsWithDatabase('has room for bigger words', (tester, db) async {
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final name = await nameOf(tester, db, 'Mathematics, midterms');
      expect(name.didExceedMaxLines, isFalse);
      expect(
        tester.getRect(find.text('Mathematics, midterms')).bottom,
        lessThanOrEqualTo(tester.getRect(find.byTooltip('Undo')).top),
      );
    });

    testWidgetsWithDatabase('shows whole when held, if it is cut off', (
      tester,
      db,
    ) async {
      final name = List.filled(10, 'Biologies').join(' ');
      expect((await nameOf(tester, db, name)).didExceedMaxLines, isTrue);
      await tester.longPress(find.text(name));
      await tester.pumpAndSettle();
      expect(find.text(name), findsNWidgets(2));
    });

    for (final (device, size) in const [
      ('a tablet', Size(1280, 800)),
      ('a phone held on its side', Size(592, 360)),
    ]) {
      testWidgetsWithDatabase('is beside the buttons on $device', (
        tester,
        db,
      ) async {
        await nameOf(tester, db, long, size: size);
        expect(find.byType(AppBar), findsOneWidget);
        expect(
          tester.getRect(find.text(long)).center.dy,
          closeTo(tester.getRect(find.byTooltip('Undo')).center.dy, 1),
        );
      });
    }
  });

  for (final (width, place) in [(360.0, 'menu'), (412.0, 'top bar')]) {
    testWidgetsWithDatabase('while recording on a phone $width wide, web '
        'search is in the $place', (tester, db) async {
      final notebook = await NotebookRepository(db).createNotebook('Biology');
      await pumpEditor(tester, db, notebook.id, size: Size(width, 780));
      expect(find.byTooltip('Web search'), findsOneWidget);
      await tester.tap(find.byTooltip('Record'));
      await tester.pumpAndSettle();
      final inBar = place == 'top bar';
      expect(
        find.byTooltip('Web search'),
        inBar ? findsOneWidget : findsNothing,
      );
      await tester.tap(find.byTooltip('More options'));
      await tester.pumpAndSettle();
      expect(find.text('Web search'), inBar ? findsNothing : findsOneWidget);

      await tester.tapAt(const Offset(5, 600));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Stop recording'));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Web search'), findsOneWidget);
    });
  }

  testWidgetsWithDatabase('pauses and resumes recording', (tester, db) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    final parts = FakeRecordingParts();
    await pumpEditor(tester, db, notebook.id, recordingParts: parts);
    await tester.tap(find.byTooltip('Record'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Pause recording'));
    await tester.pumpAndSettle();

    expect(parts.recorder.captures.single.paused, isTrue);
    expect(find.textContaining('Paused'), findsOneWidget);

    await tester.tap(find.byTooltip('Resume recording'));
    await tester.pumpAndSettle();

    expect(parts.recorder.captures.single.paused, isFalse);
    expect(find.textContaining('Paused'), findsNothing);
    expect(find.byTooltip('Pause recording'), findsOneWidget);

    await tester.tap(find.byTooltip('Stop recording'));
    await tester.pumpAndSettle();

    expect(find.text('Recording saved.'), findsOneWidget);
  });

  testWidgetsWithDatabase('says when a call keeps the microphone', (
    tester,
    db,
  ) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    final parts = FakeRecordingParts();
    await pumpEditor(tester, db, notebook.id, recordingParts: parts);
    // An earlier recording, whose message still shows.
    await tester.tap(find.byTooltip('Record'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Stop recording'));
    await tester.pumpAndSettle();
    expect(find.text('Recording saved.'), findsOneWidget);

    parts.calls.onCall = true;
    await tester.tap(find.byTooltip('Record'));
    await tester.pumpAndSettle();
    final capture = parts.recorder.captures.last..silent = true;

    // The microphone may just be starting.
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(find.textContaining('No sound'), findsNothing);

    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(find.textContaining('No sound'), findsOneWidget);
    expect(find.textContaining("You're on a call"), findsOneWidget);
    expect(find.text('Recording saved.'), findsNothing);

    // The call ended.
    capture.silent = false;
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(find.textContaining('No sound'), findsNothing);
    expect(find.bySemanticsLabel(RegExp('^Recording, ')), findsOneWidget);

    await tester.tap(find.byTooltip('Stop recording'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Record'), findsOneWidget);
  });

  testWidgetsWithDatabase('says when another app keeps the microphone', (
    tester,
    db,
  ) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    final parts = FakeRecordingParts();
    await pumpEditor(tester, db, notebook.id, recordingParts: parts);
    await tester.tap(find.byTooltip('Record'));
    await tester.pumpAndSettle();
    parts.recorder.captures.single.silent = true;

    await tester.pump(const Duration(seconds: 3));
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(find.textContaining('Another app may be'), findsOneWidget);

    // Paused, it's silent on purpose.
    await tester.tap(find.byTooltip('Pause recording'));
    await tester.pumpAndSettle();
    expect(find.textContaining('No sound'), findsNothing);
    expect(find.textContaining('Paused'), findsOneWidget);

    await tester.tap(find.byTooltip('Stop recording'));
    await tester.pumpAndSettle();
  });

  testWidgetsWithDatabase('asks to allow the microphone', (tester, db) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    final parts = FakeRecordingParts();
    parts.recorder.allowed = false;
    await pumpEditor(tester, db, notebook.id, recordingParts: parts);

    await tester.tap(find.byTooltip('Record'));
    await tester.pump();

    expect(
      find.textContaining('allow LockIn Z to use the microphone'),
      findsOneWidget,
    );
    expect(find.byTooltip('Stop recording'), findsNothing);

    await tester.pumpAndSettle();
    await tester.tap(find.text('Settings'));
    expect(parts.permissions.calls, ['settings']);
  });

  testWidgetsWithDatabase('says so when the notebook no longer exists', (
    tester,
    db,
  ) async {
    await pumpEditor(tester, db, 'deleted-id');

    expect(find.text('This notebook no longer exists.'), findsOneWidget);
    expect(find.byType(PageCanvas), findsNothing);
  });

  testWidgetsWithDatabase('keeps A4 proportions on phones and tablets', (
    tester,
    db,
  ) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    final page = find.descendant(
      of: find.byType(PageCanvas),
      matching: find.byType(Material),
    );

    for (final size in const [Size(412, 915), Size(1280, 800)]) {
      await pumpEditor(tester, db, notebook.id, size: size);
      final pageSize = tester.getSize(page);
      expect(pageSize.width / pageSize.height, closeTo(210 / 297, 0.001));
    }
  });

  testWidgetsWithDatabase('drawing on the page saves a stroke', (
    tester,
    db,
  ) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    await pumpEditor(tester, db, notebook.id);

    await tester.dragFrom(_onPage(tester), const Offset(80, 40));
    await tester.pumpAndSettle();

    expect(await _strokeCount(db), 1);
  });

  testWidgetsWithDatabase('the menu turns finger drawing off', (
    tester,
    db,
  ) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    await pumpEditor(tester, db, notebook.id);

    await tester.tap(find.byTooltip('More options'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Draw with finger'));
    await tester.pumpAndSettle();
    await tester.dragFrom(_onPage(tester), const Offset(80, 40));
    await tester.pumpAndSettle();

    expect(await _strokeCount(db), 0);
  });

  testWidgetsWithDatabase('the hand switches one finger between drawing and '
      'scrolling', (tester, db) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    await pumpEditor(tester, db, notebook.id, size: const Size(1280, 800));
    double pageTop() => tester.getTopLeft(find.byType(PageCanvas).first).dy;
    final top = pageTop();

    await tester.tap(find.byTooltip('Scroll with finger'));
    await tester.pumpAndSettle();
    await tester.dragFrom(_onPage(tester), const Offset(0, -100));
    await tester.pumpAndSettle();

    expect(await _strokeCount(db), 0);
    final scrolled = pageTop();
    expect(scrolled, lessThan(top - 50));

    await tester.tap(find.byTooltip('Scroll with finger'));
    await tester.pumpAndSettle();
    await tester.dragFrom(_onPage(tester), const Offset(0, -100));
    await tester.pumpAndSettle();

    expect(await _strokeCount(db), 1);
    expect(pageTop(), scrolled);
  });

  testWidgetsWithDatabase('without a pen, the hand is picked instead of a '
      'tool', (tester, db) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    await pumpEditor(tester, db, notebook.id);
    expect(_picked(tester), ['Pen']);

    await tester.tap(find.byTooltip('Scroll with finger'));
    await tester.pumpAndSettle();
    expect(_picked(tester), ['Scroll with finger']);

    // The pen is picked again, without its options.
    await tester.tap(find.byTooltip('Pen'));
    await tester.pumpAndSettle();
    expect(_picked(tester), ['Pen']);
    expect(find.byType(BottomSheet), findsNothing);
    expect(find.byType(ToolOptionsPanel), findsNothing);

    await tester.dragFrom(_onPage(tester), const Offset(80, 40));
    await tester.pumpAndSettle();
    expect(await _strokeCount(db), 1);
  });

  testWidgetsWithDatabase('with a pen, the hand stays picked with any tool', (
    tester,
    db,
  ) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    await pumpEditor(tester, db, notebook.id);

    final pen = await tester.startGesture(
      _onPage(tester),
      kind: PointerDeviceKind.stylus,
    );
    await pen.moveBy(const Offset(40, 20));
    await pen.up();
    await tester.pumpAndSettle();
    expect(_picked(tester), ['Scroll with finger', 'Pen']);

    await tester.tap(find.byTooltip('Highlighter'));
    await tester.pumpAndSettle();
    expect(_picked(tester), ['Scroll with finger', 'Highlighter']);
  });

  testWidgetsWithDatabase('the first pen stroke explains the pen mode', (
    tester,
    db,
  ) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    await pumpEditor(tester, db, notebook.id);

    final pen = await tester.startGesture(
      _onPage(tester),
      kind: PointerDeviceKind.stylus,
    );
    await pen.moveBy(const Offset(40, 20));
    await pen.up();
    await tester.pump();

    expect(find.textContaining('Pen detected'), findsOneWidget);
    expect(await _strokeCount(db), 1);
  });

  testWidgetsWithDatabase('two fingers tapping undo, and three redo', (
    tester,
    db,
  ) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    await pumpEditor(tester, db, notebook.id);
    await tester.dragFrom(_onPage(tester), const Offset(80, 40));
    await tester.pumpAndSettle();
    expect(await _strokeCount(db), 1);
    Future<void> tap(int fingers) async {
      final touches = [
        for (var i = 0; i < fingers; i++)
          await tester.startGesture(_onPage(tester) + Offset(30.0 * i, 0)),
      ];
      for (final touch in touches) {
        await touch.up();
      }
      await tester.pump();
    }

    await tap(2);
    expect(find.text('Undo'), findsOne, reason: 'says what it did');
    await tester.pumpAndSettle();
    expect(await _strokeCount(db), 0);

    await tap(3);
    expect(find.text('Redo'), findsOne);
    await tester.pumpAndSettle();
    expect(await _strokeCount(db), 1);
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Redo'), findsNothing);
  });

  testWidgetsWithDatabase('undo and redo buttons', (tester, db) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    await pumpEditor(tester, db, notebook.id);
    IconButton button(IconData icon) =>
        tester.widget(find.widgetWithIcon(IconButton, icon));
    expect(button(LucideIcons.undo2).onPressed, isNull);

    await tester.dragFrom(_onPage(tester), const Offset(80, 40));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Undo'));
    await tester.pumpAndSettle();

    expect(await _strokeCount(db), 0);
    expect(button(LucideIcons.redo2).onPressed, isNotNull);

    await tester.tap(find.byTooltip('Redo'));
    await tester.pumpAndSettle();

    expect(await _strokeCount(db), 1);
  });

  testWidgetsWithDatabase('the tool bar picks what to draw with', (
    tester,
    db,
  ) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    await pumpEditor(tester, db, notebook.id);

    await tester.tap(find.byTooltip('Highlighter'));
    await tester.pumpAndSettle();
    await tester.dragFrom(_onPage(tester), const Offset(80, 40));
    await tester.pumpAndSettle();

    final stroke = (await db.select(db.strokes).get()).single;
    expect(stroke.tool, StrokeTool.highlighter);
  });

  testWidgetsWithDatabase(
    'phones show the size when the tool is tapped again',
    (tester, db) async {
      final notebook = await NotebookRepository(db).createNotebook('Biology');
      await pumpEditor(tester, db, notebook.id);
      expect(find.byType(Slider), findsNothing);

      await tester.tap(find.byTooltip('Pen'));
      await tester.pumpAndSettle();
      expect(find.byType(ToolSizeSlider), findsOneWidget);

      // Tapping it again closes them.
      await tester.tap(find.byTooltip('Pen'));
      await tester.pumpAndSettle();
      expect(find.byType(Slider), findsNothing);
    },
  );

  testWidgetsWithDatabase('a tap picks a tool and another opens its options '
      'beside it; touching the page closes them without drawing', (
    tester,
    db,
  ) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    await pumpEditor(tester, db, notebook.id, size: const Size(1280, 800));
    expect(find.byType(Slider), findsNothing);

    await tester.tap(find.byTooltip('Highlighter'));
    await tester.pumpAndSettle();
    expect(find.byType(ToolOptionsPanel), findsNothing);

    await tester.tap(find.byTooltip('Highlighter'));
    await tester.pumpAndSettle();
    expect(find.byType(ToolSizeSlider), findsOneWidget);
    final button = tester.getRect(find.byTooltip('Highlighter'));
    final options = tester.getRect(find.byType(ToolOptionsPanel));
    expect((options.left - button.left).abs(), lessThan(24));
    expect(options.top, greaterThanOrEqualTo(button.bottom));

    // The first touch only closes them; the next draws.
    await tester.dragFrom(_onPage(tester), const Offset(80, 40));
    await tester.pumpAndSettle();
    expect(find.byType(Slider), findsNothing);
    expect(await _strokeCount(db), 0);
    await tester.dragFrom(_onPage(tester), const Offset(80, 40));
    await tester.pumpAndSettle();
    expect(await _strokeCount(db), 1);

    // A tap on another tool, while they're open, picks it.
    await tester.tap(find.byTooltip('Highlighter'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Pencil'));
    await tester.pumpAndSettle();
    expect(find.byType(ToolOptionsPanel), findsNothing);
    await tester.dragFrom(_onPage(tester), const Offset(80, 40));
    await tester.pumpAndSettle();
    final strokes = await db.select(db.strokes).get();
    expect(strokes.map((stroke) => stroke.tool), [
      StrokeTool.highlighter,
      StrokeTool.pencil,
    ]);
  });

  testWidgetsWithDatabase("the writing tools' options set how steady their "
      'lines are, and it stays', (tester, db) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    await pumpEditor(tester, db, notebook.id);
    await openToolOptions(tester, 'Pen');
    final stability = find.byType(ToolStabilitySlider);
    expect(
      find.descendant(of: stability, matching: find.text('Off')),
      findsOne,
    );

    tester
        .widget<Slider>(
          find.descendant(of: stability, matching: find.byType(Slider)),
        )
        .onChanged!(0.5);
    await tester.pumpAndSettle();
    expect(find.descendant(of: stability, matching: find.text('5')), findsOne);

    await tester.pump(const Duration(seconds: 1));
    final tools = await SettingsRepository(db).toolPreferences();
    expect(tools.steadinessOf(EditorTool.pen), 0.5);

    // Tools that don't write have none.
    await openToolOptions(tester, 'Eraser');
    expect(find.byType(ToolStabilitySlider), findsNothing);
  });

  testWidgetsWithDatabase('the pen draws with the kind of ink picked', (
    tester,
    db,
  ) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    await pumpEditor(tester, db, notebook.id, size: const Size(1280, 800));

    await openToolOptions(tester, 'Pen');
    await tester.tap(find.text('Calligraphy'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Pen'));
    await tester.pumpAndSettle();
    await tester.dragFrom(_onPage(tester), const Offset(80, 40));
    await tester.pumpAndSettle();

    expect(
      (await db.select(db.strokes).get()).single.tool,
      StrokeTool.calligraphy,
    );
  });

  testWidgetsWithDatabase('saved sizes are one tap away, and stay', (
    tester,
    db,
  ) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    await pumpEditor(tester, db, notebook.id, size: const Size(1280, 800));
    await openToolOptions(tester, 'Eraser');

    await tester.tap(find.bySemanticsLabel('Eraser size 40'));
    await tester.pumpAndSettle();
    expect(tester.widget<Slider>(find.byType(Slider)).value, 40);
    expect(
      tester
          .widget<IconButton>(find.widgetWithIcon(IconButton, LucideIcons.pin))
          .onPressed,
      isNull,
    );

    await tester.longPress(find.bySemanticsLabel('Eraser size 8'));
    await tester.pumpAndSettle();
    tester.widget<Slider>(find.byType(Slider)).onChanged!(30);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Save this size'));
    await tester.pumpAndSettle();

    await tester.pump(const Duration(seconds: 1));
    final tools = await SettingsRepository(db).toolPreferences();
    expect(tools.pinnedSizesOf(EditorTool.eraser), [16, 30, 40]);
  });

  testWidgetsWithDatabase('phones fit the hand and every tool', (
    tester,
    db,
  ) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    final buttons = find.descendant(
      of: find.byType(CompactToolBar),
      matching: find.byType(IconButton),
    );

    for (final width in const [360.0, 375.0, 412.0, 599.0]) {
      await pumpEditor(tester, db, notebook.id, size: Size(width, 800));
      expect(find.byTooltip('Scroll with finger').hitTestable(), findsOne);
      expect(find.byTooltip('Text').hitTestable(), findsOne);
      for (final button in buttons.evaluate()) {
        final box = tester.getRect(find.byWidget(button.widget));
        expect(box.left, greaterThanOrEqualTo(0));
        expect(box.right, lessThanOrEqualTo(width));
        expect(box.width, inInclusiveRange(30, 48));
      }
    }
  });

  testWidgetsWithDatabase('the tools stay put on phones when one has no '
      'color', (tester, db) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    await pumpEditor(tester, db, notebook.id);
    final eraser = tester.getCenter(find.byTooltip('Eraser'));

    await tester.tap(find.byTooltip('Eraser'));
    await tester.pumpAndSettle();

    expect(find.byTooltip('Color'), findsNothing);
    expect(tester.getCenter(find.byTooltip('Eraser')), eraser);
  });

  testWidgetsWithDatabase('the eraser can remove whole strokes', (
    tester,
    db,
  ) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    await pumpEditor(tester, db, notebook.id, size: const Size(1280, 800));
    final center = _onPage(tester);
    await tester.dragFrom(center - const Offset(100, 0), const Offset(200, 0));
    await tester.pumpAndSettle();

    await openToolOptions(tester, 'Eraser');
    await tester.tap(find.text('Erase whole strokes'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Eraser'));
    await tester.pumpAndSettle();
    await tester.dragFrom(center - const Offset(0, 50), const Offset(0, 100));
    await tester.pumpAndSettle();

    expect(await _strokeCount(db), 0);
  });

  testWidgetsWithDatabase('the shapes tool offers its shapes', (
    tester,
    db,
  ) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    await pumpEditor(tester, db, notebook.id, size: const Size(1280, 800));

    await openToolOptions(tester, 'Shapes');
    await tester.tap(find.byTooltip('Rectangle'));
    await tester.pumpAndSettle();
    await tester.dragFrom(_onPage(tester), const Offset(80, 40));
    await tester.pumpAndSettle();

    final stroke = (await db.select(db.strokes).get()).single;
    expect(stroke.tool, StrokeTool.line);
    expect(stroke.points, hasLength(5));
  });

  testWidgetsWithDatabase('the lasso has no size to pick', (tester, db) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    await pumpEditor(tester, db, notebook.id);

    await tester.tap(find.byTooltip('Lasso'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Lasso'));
    await tester.pumpAndSettle();

    expect(find.byType(BottomSheet), findsNothing);
    expect(find.byType(Slider), findsNothing);
  });

  testWidgetsWithDatabase('selected ink can be recolored and deleted', (
    tester,
    db,
  ) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    await pumpEditor(tester, db, notebook.id, size: const Size(1280, 800));
    final center = _onPage(tester);
    await tester.dragFrom(center - const Offset(40, 0), const Offset(80, 0));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Lasso'));
    await tester.pumpAndSettle();

    final lasso = await tester.startGesture(center + const Offset(-60, -30));
    for (final corner in const [
      Offset(60, -30),
      Offset(60, 30),
      Offset(-60, 30),
      Offset(-60, -29),
    ]) {
      await lasso.moveTo(center + corner);
    }
    await lasso.up();
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Red'));
    await tester.pumpAndSettle();
    expect((await db.select(db.strokes).get()).single.color, 0xFFD32F2F);

    await tester.tap(find.byTooltip('Delete'));
    await tester.pumpAndSettle();
    expect(await _strokeCount(db), 0);
    expect(find.byTooltip('Delete'), findsNothing);
  });

  testWidgetsWithDatabase('selected images can be deleted, and have no '
      'colors to pick', (tester, db) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    final now = DateTime.utc(2026, 12, 17);
    await db
        .into(db.imageFiles)
        .insert(
          ImageFileRow(
            id: 'file',
            notebookId: notebook.id,
            name: 'Capture.png',
            format: ImageFormat.png,
            createdAt: now,
            updatedAt: now,
          ),
        );
    final pageId = (await PageRepository(db).getPages(notebook.id)).single.id;
    await PageRepository(db).applyChange(
      PageChange(
        addedImages: [
          PageImage(
            id: 'image',
            pageId: pageId,
            fileId: 'file',
            x: 50,
            y: 50,
            width: 100,
            height: 80,
            addedAt: now,
          ),
        ],
      ),
    );
    await pumpEditor(tester, db, notebook.id, size: const Size(1280, 800));
    final page = tester.getRect(find.byType(PageCanvas).first);
    final scale = page.width / NotebookPage.a4Width;
    Offset onPage(double x, double y) => page.topLeft + Offset(x, y) * scale;
    await tester.tap(find.byTooltip('Lasso'));
    await tester.pumpAndSettle();

    final lasso = await tester.startGesture(onPage(40, 40));
    for (final corner in [onPage(160, 40), onPage(160, 140), onPage(40, 140)]) {
      await lasso.moveTo(corner);
    }
    await lasso.moveTo(onPage(40, 41));
    await lasso.up();
    await tester.pumpAndSettle();

    expect(find.byTooltip('More colors'), findsNothing);
    await tester.tap(find.byTooltip('Delete'));
    await tester.pumpAndSettle();
    expect(await db.select(db.pageImages).get(), isEmpty);
    expect(find.byTooltip('Delete'), findsNothing);
  });

  testWidgetsWithDatabase('inserts images from files, in the middle of the '
      'page in view', (tester, db) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    final temp = Directory.systemTemp.createTempSync('editor_screen_test');
    addTearDown(() => temp.deleteSync(recursive: true));
    final capture = File('${temp.path}/capture.png')
      ..writeAsBytesSync(fakeImage(200, 100));
    final picker = pickFiles([XFile(capture.path)]);
    await pumpEditor(tester, db, notebook.id);

    await tester.tap(find.byTooltip('More options'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Insert image'));
    await readFiles(tester);
    await tester.pumpAndSettle();

    expect(picker.acceptedTypeGroups!.single.mimeTypes, ['image/*']);
    final file = (await db.select(db.imageFiles).get()).single;
    expect(file.name, 'capture.png');
    final image = (await db.select(db.pageImages).get()).single;
    final page = tester.getRect(find.byType(PageCanvas).first);
    // As big as its pixels on screen.
    final pointsPerPixel = NotebookPage.a4Width / page.width;
    expect(image.width, closeTo(200 * pointsPerPixel, 1e-6));
    expect(image.height, closeTo(100 * pointsPerPixel, 1e-6));
    expect(image.x + image.width / 2, closeTo(NotebookPage.a4Width / 2, 1e-6));
    expect(find.byTooltip('Delete'), findsOneWidget);
  });

  testWidgetsWithDatabase('puts images dropped from other apps where they '
      'were dropped, as big as they were there', (tester, db) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    final temp = Directory.systemTemp.createTempSync('editor_screen_test');
    addTearDown(() => temp.deleteSync(recursive: true));
    final capture = File('${temp.path}/capture.png')
      ..writeAsBytesSync(fakeImage(200, 100));
    final dropped = FakeDroppedImages();
    await pumpEditor(
      tester,
      db,
      notebook.id,
      pixelRatio: 2,
      droppedImages: dropped,
    );
    expect(dropped.accepting, isTrue);

    dropped.hover(true);
    await tester.pump();
    expect(find.text('Drop on a page to add it'), findsOneWidget);

    final page = tester.getRect(find.byType(PageCanvas).first);
    final at = page.topLeft + const Offset(150, 200);
    // Android gives physical pixels.
    dropped.drop(
      ImageDrop(
        x: at.dx * 2,
        y: at.dy * 2,
        files: [(path: capture.path, name: 'Capture.png')],
      ),
    );
    await readFiles(tester);
    await tester.pumpAndSettle();

    expect(find.text('Drop on a page to add it'), findsNothing);
    final image = (await db.select(db.pageImages).get()).single;
    final pointsPerPixel = NotebookPage.a4Width / page.width;
    expect(image.width, closeTo(100 * pointsPerPixel, 1e-6));
    expect(image.height, closeTo(50 * pointsPerPixel, 1e-6));
    expect(image.x + image.width / 2, closeTo(150 * pointsPerPixel, 1e-6));
    expect(image.y + image.height / 2, closeTo(200 * pointsPerPixel, 1e-6));
    expect(find.byTooltip('Delete'), findsOneWidget);
  });

  testWidgetsWithDatabase("says when dropped images can't be read", (
    tester,
    db,
  ) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    final dropped = FakeDroppedImages();
    await pumpEditor(tester, db, notebook.id, droppedImages: dropped);

    dropped.drop(const ImageDrop(x: 100, y: 300, files: [], failed: 2));
    await tester.pumpAndSettle();

    expect(
      find.text("Couldn't add 2 images. They may be too big, or not pictures."),
      findsOneWidget,
    );
  });

  testWidgetsWithDatabase('pastes the picture on the clipboard in the middle '
      'of the page in view', (tester, db) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    final temp = Directory.systemTemp.createTempSync('editor_screen_test');
    addTearDown(() => temp.deleteSync(recursive: true));
    final capture = File('${temp.path}/Capture.png')
      ..writeAsBytesSync(fakeImage(200, 100));
    final clipboard = FakePhoneClipboard()
      ..image = (path: capture.path, name: 'Capture.png');
    await pumpEditor(tester, db, notebook.id, phoneClipboard: clipboard);

    await tester.tap(find.byTooltip('More options'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Paste'));
    await readFiles(tester);
    await tester.pumpAndSettle();

    expect((await db.select(db.imageFiles).getSingle()).name, 'Capture.png');
    final image = (await db.select(db.pageImages).get()).single;
    expect(image.x + image.width / 2, closeTo(NotebookPage.a4Width / 2, 1e-6));
    expect(find.byTooltip('Delete'), findsOneWidget);

    // Ctrl+V pastes it again.
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyV);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await readFiles(tester);
    await tester.pumpAndSettle();

    expect(await db.select(db.pageImages).get(), hasLength(2));
  });

  group('copy and paste', () {
    /// Draws a line in the middle of the page, and circles it.
    Future<void> selectLine(WidgetTester tester) async {
      final center = _onPage(tester);
      await tester.dragFrom(center - const Offset(40, 0), const Offset(80, 0));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Lasso'));
      await tester.pumpAndSettle();
      final lasso = await tester.startGesture(center + const Offset(-60, -30));
      for (final corner in const [
        Offset(60, -30),
        Offset(60, 30),
        Offset(-60, 30),
        Offset(-60, -29),
      ]) {
        await lasso.moveTo(center + corner);
      }
      await lasso.up();
      await tester.pumpAndSettle();
    }

    Future<void> press(WidgetTester tester, LogicalKeyboardKey key) async {
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(key);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pumpAndSettle();
    }

    testWidgetsWithDatabase('copies what the lasso went around, and pastes it '
        'in another notebook', (tester, db) async {
      final clips = PageClipRepository();
      final from = await NotebookRepository(db).createNotebook('Biology');
      final to = await NotebookRepository(db).createNotebook('Chemistry');
      Future<int> inkIn(String notebookId) async {
        final page = (await PageRepository(db).getPages(notebookId)).single;
        return (await PageRepository(db).getStrokes(page.id)).length;
      }

      await pumpEditor(tester, db, from.id, clips: clips);
      await selectLine(tester);
      expect(find.text('Paste'), findsNothing);

      await tester.tap(find.byTooltip('Copy'));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Copy'), findsNothing);
      expect(find.text('Paste'), findsOneWidget);
      expect(await inkIn(from.id), 1);

      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
      await pumpEditor(tester, db, to.id, clips: clips);
      await tester.tap(find.text('Paste'));
      await tester.pumpAndSettle();

      expect(await inkIn(to.id), 1);
      expect(find.text('Paste'), findsNothing);
      expect(find.byTooltip('Copy'), findsOneWidget);

      // It's offered with the lasso from then on, until it's put away.
      await tester.tap(find.byTooltip('Deselect'));
      await tester.pumpAndSettle();
      expect(find.text('Paste'), findsOneWidget);
      await tester.tap(find.byTooltip('Pencil'));
      await tester.pumpAndSettle();
      expect(find.text('Paste'), findsNothing);
      await tester.tap(find.byTooltip('Lasso'));
      await tester.pumpAndSettle();
      expect(find.text('Paste'), findsOneWidget);
      await tester.tap(find.byTooltip("Don't paste"));
      await tester.pumpAndSettle();
      expect(find.text('Paste'), findsNothing);
      expect(clips.clip, isNull);
    });

    testWidgetsWithDatabase('cuts, copies and pastes with a keyboard, '
        'whatever was copied last', (tester, db) async {
      final notebook = await NotebookRepository(db).createNotebook('Biology');
      final temp = Directory.systemTemp.createTempSync('editor_screen_test');
      addTearDown(() => temp.deleteSync(recursive: true));
      final capture = File('${temp.path}/Capture.png')
        ..writeAsBytesSync(fakeImage(200, 100));
      final clipboard = FakePhoneClipboard();
      await pumpEditor(tester, db, notebook.id, phoneClipboard: clipboard);

      // Nothing is selected yet.
      await press(tester, LogicalKeyboardKey.keyC);
      expect(find.text('Paste'), findsNothing);

      await selectLine(tester);
      await press(tester, LogicalKeyboardKey.keyX);
      expect(await _strokeCount(db), 0);
      await press(tester, LogicalKeyboardKey.keyV);
      expect(await _strokeCount(db), 1);
      await press(tester, LogicalKeyboardKey.keyC);
      await press(tester, LogicalKeyboardKey.keyV);
      expect(await _strokeCount(db), 2);
      expect(await db.select(db.pageImages).get(), isEmpty);

      // A picture copied in another app since.
      clipboard
        ..image = (path: capture.path, name: 'Capture.png')
        ..copied = DateTime.now().add(const Duration(seconds: 1));
      await press(tester, LogicalKeyboardKey.keyV);
      await readFiles(tester);
      await tester.pumpAndSettle();
      expect(await _strokeCount(db), 2);
      expect(await db.select(db.pageImages).get(), hasLength(1));

      // Then a message.
      clipboard
        ..image = null
        ..text = 'Quiz on Friday 😀\n'
        ..copied = DateTime.now().add(const Duration(seconds: 2));
      await press(tester, LogicalKeyboardKey.keyV);
      expect(await _strokeCount(db), 2);
      expect(await db.select(db.pageImages).get(), hasLength(1));
      expect(
        (await db.select(db.pageTexts).get()).single.content,
        'Quiz on Friday 😀',
      );
    });

    testWidgetsWithDatabase('pastes text from another app in the middle of the '
        'page in view, selected', (tester, db) async {
      final notebook = await NotebookRepository(db).createNotebook('Biology');
      final clipboard = FakePhoneClipboard()..text = 'The cell makes ATP.';
      await pumpEditor(tester, db, notebook.id, phoneClipboard: clipboard);

      await tester.tap(find.byTooltip('More options'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Paste'));
      await tester.pumpAndSettle();

      final text = await db.select(db.pageTexts).getSingle();
      expect(text.content, 'The cell makes ATP.');
      expect(text.x + text.width / 2, closeTo(NotebookPage.a4Width / 2, 1e-6));
      expect(find.byTooltip('Delete'), findsOneWidget);
      expect(find.byType(SnackBar), findsNothing);
    });

    testWidgetsWithDatabase('puts text the page has no room for on new '
        'pages, if wanted', (tester, db) async {
      final notebook = await NotebookRepository(db).createNotebook('Biology');
      final lines = [for (var i = 1; i <= 100; i++) 'Line $i'];
      final clipboard = FakePhoneClipboard()..text = lines.join('\n');
      await pumpEditor(tester, db, notebook.id, phoneClipboard: clipboard);

      await press(tester, LogicalKeyboardKey.keyV);
      expect(
        find.text("Page 1 is full, but there's more text."),
        findsOneWidget,
      );
      expect(await db.select(db.pageTexts).get(), hasLength(1));

      await tester.tap(find.text('Add pages'));
      await tester.pumpAndSettle();
      final added = (await db.select(db.pages).get()).length;
      expect(added, greaterThan(2));
      expect(find.text('The rest is on pages 2 to $added.'), findsOneWidget);
      expect(find.text('2 / $added'), findsOneWidget);
      expect(await db.select(db.pageTexts).get(), hasLength(added));
    });
  });

  testWidgetsWithDatabase('takes a photo, straightens it, and puts it in the '
      'middle of the page in view', (tester, db) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    final camera = FakePhotoPicker();
    final straightener = FakePhotoStraightener(page: _handout);
    await pumpEditor(
      tester,
      db,
      notebook.id,
      photoPicker: camera,
      straightener: straightener,
    );

    await tester.tap(find.byTooltip('More options'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Take a photo'));
    await tester.pumpAndSettle();
    expect(find.text('Straighten'), findsOneWidget);
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();

    expect(straightener.straightened, [_handout]);
    expect((await db.select(db.imageFiles).getSingle()).name, 'Photo.jpg');
    final image = await db.select(db.pageImages).getSingle();
    expect(image.width / image.height, closeTo(600 / 800, 1e-6));
    expect(image.x + image.width / 2, closeTo(NotebookPage.a4Width / 2, 1e-6));
    expect(find.byTooltip('Delete'), findsOneWidget);
    // Only what's on the page is kept.
    expect(camera.forgotten, ['photo.jpg']);

    await tester.tap(find.byTooltip('Undo'));
    await tester.pumpAndSettle();
    expect(await db.select(db.pageImages).get(), isEmpty);
  });

  testWidgetsWithDatabase("adds nothing if the photo isn't wanted", (
    tester,
    db,
  ) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    final camera = FakePhotoPicker();
    await pumpEditor(tester, db, notebook.id, photoPicker: camera);
    Future<void> takePhoto() async {
      await tester.tap(find.byTooltip('More options'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Take a photo'));
      await tester.pumpAndSettle();
    }

    await takePhoto();
    await tester.tap(find.byTooltip('Cancel'));
    await tester.pumpAndSettle();
    expect(camera.forgotten, ['photo.jpg']);

    // Backing out of the camera.
    camera.photo = null;
    await takePhoto();
    expect(find.text('Straighten'), findsNothing);

    camera.error = PlatformException(code: 'no_available_camera');
    await takePhoto();
    expect(tester.takeException(), isA<PlatformException>());
    expect(find.text("Couldn't open the camera."), findsOneWidget);
    expect(await db.select(db.pageImages).get(), isEmpty);
  });

  testWidgetsWithDatabase('goes on with a photo taken while Android had '
      'closed the app', (tester, db) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    await SettingsRepository(db).setPhotoNotebook(notebook.id);
    final camera = FakePhotoPicker(lost: 'lost.jpg');

    await pumpEditor(tester, db, notebook.id, photoPicker: camera);

    expect(find.text('Straighten'), findsOneWidget);
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(await db.select(db.pageImages).get(), hasLength(1));
    expect(camera.forgotten, ['lost.jpg']);
  });

  testWidgetsWithDatabase('straightens the selected image where it is', (
    tester,
    db,
  ) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    final temp = Directory.systemTemp.createTempSync('editor_screen_test');
    addTearDown(() => temp.deleteSync(recursive: true));
    final capture = File('${temp.path}/capture.png')
      ..writeAsBytesSync(fakeImage(200, 100));
    pickFiles([XFile(capture.path)]);
    final straightener = FakePhotoStraightener(page: _handout);
    await pumpEditor(tester, db, notebook.id, straightener: straightener);
    await tester.tap(find.byTooltip('More options'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Insert image'));
    await readFiles(tester);
    await tester.pumpAndSettle();
    final before = await db.select(db.pageImages).getSingle();

    await tester.tap(find.byTooltip('Straighten'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();

    expect(straightener.straightened, [_handout]);
    final after = await db.select(db.pageImages).getSingle();
    expect(after.id, before.id);
    expect(after.imageFileId, isNot(before.imageFileId));
    // As big as fits where it was: 3 wide for 4 high.
    expect(after.height, closeTo(before.height, 1e-6));
    expect(after.width, closeTo(before.height * 0.75, 1e-6));
    expect(
      after.x + after.width / 2,
      closeTo(before.x + before.width / 2, 1e-6),
    );

    await tester.tap(find.byTooltip('Undo'));
    await tester.pumpAndSettle();
    final undone = await db.select(db.pageImages).getSingle();
    expect(undone.imageFileId, before.imageFileId);
    expect(undone.width, closeTo(before.width, 1e-6));
  });

  testWidgetsWithDatabase('crops the selected image', (tester, db) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    final temp = Directory.systemTemp.createTempSync('editor_screen_test');
    addTearDown(() => temp.deleteSync(recursive: true));
    final capture = File('${temp.path}/capture.png')
      ..writeAsBytesSync(fakeImage(200, 100));
    pickFiles([XFile(capture.path)]);
    await pumpEditor(tester, db, notebook.id);
    await tester.tap(find.byTooltip('More options'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Insert image'));
    await readFiles(tester);
    await tester.pumpAndSettle();
    final before = await db.select(db.pageImages).getSingle();

    await tester.tap(find.byTooltip('Crop'));
    await tester.pumpAndSettle();
    final picture = find.byWidgetPredicate(
      (widget) => widget is CustomPaint && widget.painter is CropPainter,
    );
    final shown = (tester.widget<CustomPaint>(picture).painter! as CropPainter)
        .shown
        .shift(tester.getTopLeft(picture));
    // Keeps the bottom-right quarter.
    await tester.dragFrom(shown.topLeft, shown.size.center(Offset.zero));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();

    final after = await db.select(db.pageImages).getSingle();
    expect(
      (after.cropLeft, after.cropTop, after.cropRight, after.cropBottom),
      (0.5, 0.5, 1.0, 1.0),
    );
    expect(after.x, closeTo(before.x + before.width / 2, 1e-6));
    expect(after.width, closeTo(before.width / 2, 1e-6));
    expect(find.byTooltip('Crop'), findsOneWidget);
  });

  testWidgetsWithDatabase('turns the selected image a quarter turn', (
    tester,
    db,
  ) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    final temp = Directory.systemTemp.createTempSync('editor_screen_test');
    addTearDown(() => temp.deleteSync(recursive: true));
    final capture = File('${temp.path}/capture.png')
      ..writeAsBytesSync(fakeImage(200, 100));
    pickFiles([XFile(capture.path)]);
    await pumpEditor(tester, db, notebook.id);
    await tester.tap(find.byTooltip('More options'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Insert image'));
    await readFiles(tester);
    await tester.pumpAndSettle();
    final before = await db.select(db.pageImages).getSingle();

    await tester.tap(find.byTooltip('Turn right'));
    await tester.pumpAndSettle();

    final after = await db.select(db.pageImages).getSingle();
    expect(after.rotation, math.pi / 2);
    // It turns about its middle, so its unturned frame stays put.
    expect(after.x, closeTo(before.x, 1e-6));
    expect(after.y, closeTo(before.y, 1e-6));
    expect(after.width, closeTo(before.width, 1e-6));
    expect(after.height, closeTo(before.height, 1e-6));
    await tester.tap(find.byTooltip('Undo'));
    await tester.pumpAndSettle();
    expect((await db.select(db.pageImages).getSingle()).rotation, 0);
  });

  testWidgetsWithDatabase('saves the selection as a sticker', (
    tester,
    db,
  ) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    final temp = Directory.systemTemp.createTempSync('editor_screen_test');
    addTearDown(() => temp.deleteSync(recursive: true));
    final capture = File('${temp.path}/capture.png')
      ..writeAsBytesSync(fakeImage(200, 100));
    pickFiles([XFile(capture.path)]);
    final stickerStore = MemoryImageStore();
    await pumpEditor(tester, db, notebook.id, stickerStore: stickerStore);
    await tester.tap(find.byTooltip('More options'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Insert image'));
    await readFiles(tester);
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Save as sticker'));
    await tester.pumpAndSettle();

    expect(
      find.text('Saved to your stickers. Find them in the menu.'),
      findsOneWidget,
    );
    final saved = await StickerRepository(db, stickerStore).stickers();
    expect(saved.single.images.single.name, 'capture.png');
    expect(stickerStore.files.values.single, fakeImage(200, 100));
  });

  testWidgetsWithDatabase('puts a ready-made sticker on the page', (
    tester,
    db,
  ) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    await pumpEditor(tester, db, notebook.id);

    await tester.tap(find.byTooltip('More options'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Stickers'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ChoiceChip, 'Labels'));
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Important'));
    await tester.pumpAndSettle();

    expect((await db.select(db.pageTexts).getSingle()).content, 'Important');
    expect(
      (await db.select(db.strokes).getSingle()).tool,
      StrokeTool.highlighterLine,
    );

    await tester.tap(find.byTooltip('More options'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Stickers'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ChoiceChip, 'Marks'));
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Star'));
    await tester.pumpAndSettle();
    expect(await db.select(db.strokes).get(), hasLength(2));
  });

  testWidgetsWithDatabase('puts a sticker from the collection on the page', (
    tester,
    db,
  ) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    final stickerStore = MemoryImageStore();
    await StickerRepository(db, stickerStore).addSticker(
      width: 100,
      height: 50,
      ink: const [
        StickerInk(
          tool: StrokeTool.pen,
          color: 0xFF112233,
          width: 2,
          points: [
            StrokePoint(x: 10, y: 10, pressure: 0.5, time: 0),
            StrokePoint(x: 90, y: 40, pressure: 0.5, time: 8),
          ],
        ),
      ],
      images: [
        (
          bytes: fakeImage(40, 20),
          name: 'Star.png',
          format: ImageFormat.png,
          x: 0,
          y: 0,
          width: 100,
          height: 50,
          crop: ImageCrop.whole,
          rotation: 0,
        ),
      ],
    );
    await pumpEditor(tester, db, notebook.id, stickerStore: stickerStore);

    await tester.tap(find.byTooltip('More options'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Stickers'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.byWidgetPredicate(
        (widget) => widget is CustomPaint && widget.painter is StickerPainter,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Stickers'), findsNothing);
    final image = await db.select(db.pageImages).getSingle();
    expect((image.width, image.height), (100, 50));
    final stroke = await db.select(db.strokes).getSingle();
    expect(stroke.color, 0xFF112233);
    expect(find.byTooltip('Save as sticker'), findsOneWidget);
  });

  testWidgetsWithDatabase("says when there's nothing to paste", (
    tester,
    db,
  ) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    final clipboard = FakePhoneClipboard();
    await pumpEditor(tester, db, notebook.id, phoneClipboard: clipboard);

    await tester.tap(find.byTooltip('More options'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Paste'));
    await tester.pumpAndSettle();

    expect(
      find.text('Nothing to paste. Copy text or a picture first.'),
      findsOneWidget,
    );

    // Messages wait for the one before to go.
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    clipboard.error = PlatformException(code: 'not_pasted');
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyV);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();

    expect(tester.takeException(), isA<PlatformException>());
    expect(find.text("Couldn't paste."), findsOneWidget);
    expect(await db.select(db.pageImages).get(), isEmpty);
  });

  testWidgetsWithDatabase('says when a picked file is no image', (
    tester,
    db,
  ) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    final temp = Directory.systemTemp.createTempSync('editor_screen_test');
    addTearDown(() => temp.deleteSync(recursive: true));
    final notes = File('${temp.path}/notes.png')..writeAsStringSync('hello');
    pickFiles([XFile(notes.path)]);
    await pumpEditor(tester, db, notebook.id);

    await tester.tap(find.byTooltip('More options'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Insert image'));
    await readFiles(tester);
    await tester.pumpAndSettle();

    expect(
      find.text("Couldn't add an image. It may be too big, or not a picture."),
      findsOneWidget,
    );
    expect(await db.select(db.pageImages).get(), isEmpty);
  });

  testWidgetsWithDatabase('the menu changes the paper', (tester, db) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    await pumpEditor(tester, db, notebook.id);
    PagePaper shownPaper() => tester
        .widgetList<CustomPaint>(find.byType(CustomPaint))
        .map((paint) => paint.painter)
        .whereType<PaperPainter>()
        .first
        .paper;
    expect(shownPaper(), const PagePaper());

    await tester.tap(find.byTooltip('More options'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Paper'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lined'));
    await tester.pump();
    await tester.ensureVisible(find.text('Wide'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Wide'));
    await tester.pump();
    await tester.ensureVisible(find.bySemanticsLabel('Cream'));
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Cream'));
    await tester.pump();
    await tester.ensureVisible(find.byTooltip('Other line color'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Other line color'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '00695C');
    await tester.tap(find.text('Use color'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Use on this page'));
    await tester.pumpAndSettle();

    expect(
      shownPaper(),
      const PagePaper(
        style: PaperStyle.lined,
        spacing: 8.5,
        color: 0xFFFFF8E7,
        lineColor: 0xFF00695C,
      ),
    );
    final page = await db.select(db.pages).getSingle();
    expect((page.paper, page.paperSpacing), (PaperStyle.lined, 8.5));
  });

  testWidgetsWithDatabase('bookmarks a page, renames it and lists it', (
    tester,
    db,
  ) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    await pumpEditor(tester, db, notebook.id);

    await tester.tap(find.byTooltip('Bookmarks'));
    await tester.pumpAndSettle();
    expect(find.textContaining('No bookmarks yet'), findsOneWidget);
    await tester.tap(find.text('Bookmark page 1'));
    await tester.pumpAndSettle();
    expect(find.text('Page 1'), findsWidgets);
    expect(find.text('Remove bookmark from page 1'), findsOneWidget);

    await tester.tap(find.byTooltip('Bookmark options'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Rename'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Cells');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Cells'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 100));
    expect((await db.select(db.pages).getSingle()).bookmark, 'Cells');
  });

  testWidgetsWithDatabase('the menu adds and deletes pages', (
    tester,
    db,
  ) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    await pumpEditor(tester, db, notebook.id);
    expect(find.text('1 / 1'), findsOneWidget);

    await tester.tap(find.byTooltip('More options'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add page'));
    await tester.pumpAndSettle();

    expect(find.text('2 / 2'), findsOneWidget);
    expect(await db.select(db.pages).get(), hasLength(2));

    await tester.tap(find.byTooltip('More options'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete page'));
    await tester.pumpAndSettle();
    expect(find.text('Delete page 2?'), findsOneWidget);
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();

    expect(find.text('1 / 1'), findsOneWidget);
    expect(await db.select(db.pages).get(), hasLength(1));
  });

  testWidgetsWithDatabase('saves a page as a design and adds pages like it', (
    tester,
    db,
  ) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    await pumpEditor(tester, db, notebook.id);

    Future<void> openDesigns() async {
      await tester.tap(find.byTooltip('More options'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Page designs'));
      await tester.pumpAndSettle();
    }

    await openDesigns();
    expect(find.text('No designs yet.'), findsOneWidget);
    await tester.tap(find.text('Save this page as a design'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Cornell notes');
    await tester.tap(find.widgetWithText(TextButton, 'Save'));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pumpAndSettle();
    expect(find.text('Cornell notes'), findsOneWidget);
    expect(find.text('No designs yet.'), findsNothing);

    await tester.tap(find.text('Cornell notes'));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pumpAndSettle();

    expect(find.text('Page designs'), findsNothing);
    expect(find.text('2 / 2'), findsOneWidget);
    expect(await db.select(db.pages).get(), hasLength(2));

    await openDesigns();
    await tester.tap(find.byTooltip('More for Cornell notes'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(find.text('Delete the design "Cornell notes"?'), findsOneWidget);
    await tester.tap(find.widgetWithText(TextButton, 'Delete'));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pumpAndSettle();
    expect(find.text('No designs yet.'), findsOneWidget);
  });

  group('colors', () {
    testWidgetsWithDatabase('a palette color colors the pen', (
      tester,
      db,
    ) async {
      final notebook = await NotebookRepository(db).createNotebook('Biology');
      await pumpEditor(tester, db, notebook.id, size: const Size(1280, 800));
      // Swatches are found by name, as screen readers announce them.
      final semantics = tester.ensureSemantics();

      await _openPenColors(tester);
      await tester.tap(find.text('Pastel'));
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Mint'));
      await tester.pumpAndSettle();

      expect(find.byType(ColorPicker), findsNothing);
      await tester.dragFrom(_onPage(tester), const Offset(80, 40));
      await tester.pumpAndSettle();
      expect((await db.select(db.strokes).get()).single.color, 0xFFA5D6A7);

      await _openPenColors(tester);
      expect(find.text('Recent'), findsOneWidget);
      semantics.dispose();
    });

    testWidgetsWithDatabase('a custom color can be typed in hex', (
      tester,
      db,
    ) async {
      final notebook = await NotebookRepository(db).createNotebook('Biology');
      await pumpEditor(tester, db, notebook.id);

      await _openPenColors(tester);
      await tester.ensureVisible(find.text('Custom'));
      await tester.tap(find.text('Custom'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), '123456');
      await tester.ensureVisible(find.text('Use color'));
      await tester.tap(find.text('Use color'));
      await tester.pumpAndSettle();

      final tools = await SettingsRepository(db).toolPreferences();
      expect(tools.colorOf(EditorTool.pen), 0xFF123456);
    });

    testWidgetsWithDatabase('favorites stay until long-pressed', (
      tester,
      db,
    ) async {
      final notebook = await NotebookRepository(db).createNotebook('Biology');
      await pumpEditor(tester, db, notebook.id, size: const Size(1280, 800));
      final favorite = find.byWidgetPredicate(
        (widget) => widget is InkWell && widget.onLongPress != null,
      );

      await _openPenColors(tester);
      await tester.tap(find.byTooltip('Add to favorites'));
      await tester.pumpAndSettle();

      expect(find.byTooltip('Remove from favorites'), findsOneWidget);
      expect(favorite, findsOneWidget);

      await tester.longPress(favorite);
      await tester.pumpAndSettle();

      expect(favorite, findsNothing);
      expect(find.byTooltip('Add to favorites'), findsOneWidget);
    });

    testWidgetsWithDatabase('the eyedropper picks a color from the page', (
      tester,
      db,
    ) async {
      final notebook = await NotebookRepository(db).createNotebook('Biology');
      await pumpEditor(tester, db, notebook.id, size: const Size(1280, 800));
      final start = _onPage(tester);
      await tester.dragFrom(start, const Offset(80, 40));
      await tester.pumpAndSettle();

      await _openPenColors(tester);
      await tester.tap(find.byTooltip('Pick a color from the page'));
      await tester.pumpAndSettle();
      expect(find.text('Tap ink to pick its color'), findsOneWidget);

      await tester.tapAt(start + const Offset(40, 20));
      await tester.pumpAndSettle();

      expect(find.text('Tap ink to pick its color'), findsNothing);
      final colors = await SettingsRepository(db).colorPreferences();
      expect(colors.recents, [EditorTool.pen.defaultColor]);
    });

    testWidgetsWithDatabase('selected ink can take any color', (
      tester,
      db,
    ) async {
      final notebook = await NotebookRepository(db).createNotebook('Biology');
      await pumpEditor(tester, db, notebook.id, size: const Size(1280, 800));
      final semantics = tester.ensureSemantics();
      final start = _onPage(tester);
      await tester.dragFrom(start, const Offset(80, 0));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Lasso'));
      await tester.pumpAndSettle();
      final lasso = await tester.startGesture(start + const Offset(-20, -30));
      for (final corner in const [
        Offset(100, -30),
        Offset(100, 30),
        Offset(-20, 30),
        Offset(-20, -29),
      ]) {
        await lasso.moveTo(start + corner);
      }
      await lasso.up();
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('More colors'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Dark'));
      await tester.tap(find.text('Dark'));
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Navy'));
      await tester.pumpAndSettle();

      expect((await db.select(db.strokes).get()).single.color, 0xFF1A237E);
      expect(find.byTooltip('Navy'), findsOneWidget);
      semantics.dispose();
    });
  });
}

/// Opens the picked pen's options, then its color picker.
Future<void> _openPenColors(WidgetTester tester) async {
  await tester.tap(find.byTooltip('Pen'));
  await tester.pumpAndSettle();
  await tester.tap(find.byTooltip('Color'));
  await tester.pumpAndSettle();
}
