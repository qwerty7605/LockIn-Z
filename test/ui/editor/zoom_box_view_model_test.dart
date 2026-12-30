import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/repositories/settings_repository.dart';
import 'package:lockin_z/domain/models/notebook_page.dart';
import 'package:lockin_z/domain/models/stroke.dart';
import 'package:lockin_z/domain/models/zoom_box.dart';
import 'package:lockin_z/ui/editor/view_models/page_ink.dart';
import 'package:lockin_z/ui/editor/view_models/zoom_box_view_model.dart';
import 'package:lockin_z/ui/editor/widgets/paper_ruling.dart';

import '../../helpers/database.dart';

const _lined = PagePaper(style: PaperStyle.lined);
const _blank = PagePaper(style: PaperStyle.blank);

/// A box of 360 by 180 shows 100 by 50 points of an A4 page at the usual
/// size.
const _box = Size(360, 180);

/// A page with a line of writing that ends at each of [lines], in points
/// from its top.
PageInk _page(
  String id, {
  PagePaper paper = _lined,
  List<double> lines = const [],
}) => PageInk(id, [
  for (final (index, y) in lines.indexed)
    Stroke(
      id: '$id-$index',
      pageId: id,
      tool: StrokeTool.pen,
      color: 0xFF000000,
      width: 1,
      points: [
        StrokePoint(x: 80, y: y - 0.5),
        StrokePoint(x: 200, y: y - 0.5, time: 9),
      ],
      startedAt: DateTime.utc(2026, 12, 27),
    ),
], paper: paper);

void main() {
  late List<PageInk> pages;

  void testBox(
    String description,
    Future<void> Function(
      WidgetTester tester,
      ZoomBoxViewModel box,
      SettingsRepository settings,
    )
    body, {
    ZoomBoxSettings settings = const ZoomBoxSettings(),
  }) => testWidgetsWithDatabase(description, (tester, db) async {
    final repository = SettingsRepository(db);
    final box = ZoomBoxViewModel(
      settingsRepository: repository,
      pages: () => pages,
      settings: settings,
    );
    try {
      await body(tester, box, repository);
    } finally {
      box.dispose();
    }
  });

  setUp(() => pages = [_page('one'), _page('two')]);

  /// How far down the page the line to write on is.
  double lineOf(ZoomBoxViewModel box) =>
      box.frame!.at.dy + box.frame!.size.height * ZoomFrame.line;

  void writeTo(ZoomBoxViewModel box, double x) {
    box
      ..penDown()
      ..wroteAt(x)
      ..penUp(wrote: true);
  }

  /// Ends the glide the box is on, if it's on one.
  void arrive(ZoomBoxViewModel box) => box.glide(1);

  testBox('opens on the first line of an empty page', (_, box, _) async {
    box
      ..layOut(_box)
      ..openOn(pages.first);
    final frame = box.frame!;
    expect(frame.size.width, closeTo(100, 0.1));
    expect(lineOf(box), closeTo(paperTopSpace + 22, 0.01));
    expect(frame.at.dx, closeTo(paperMarginLine - 6, 0.1));
    expect(box.scale, closeTo(3.6, 0.001));
  });

  testBox("opens on the line under what's written", (_, box, _) async {
    // On the third line, with a tail below it.
    pages = [
      _page('one', lines: [94, 121]),
    ];
    box
      ..layOut(_box)
      ..openOn(pages.first);
    expect(lineOf(box), closeTo(72 + 3 * 22, 0.01));
  });

  testBox("opens on a line in view when the writing ends elsewhere", (
    _,
    box,
    _,
  ) async {
    pages = [
      _page('one', lines: [700]),
    ];
    box
      ..layOut(_box)
      ..openOn(pages.first, inView: const Rect.fromLTRB(0, 200, 595, 500));
    final frame = box.frame!;
    expect(frame.at.dy, inInclusiveRange(200, 222));
    expect((lineOf(box) - paperTopSpace) % 22, closeTo(0, 0.01));
  });

  testBox('opens right under the writing on a blank page', (_, box, _) async {
    pages = [
      _page('one', paper: _blank, lines: [300]),
    ];
    box
      ..layOut(_box)
      ..openOn(pages.first);
    expect(box.frame!.at.dy, inInclusiveRange(300, 310));
    // Writing doesn't start at the very edge.
    expect(box.frame!.at.dx, inInclusiveRange(25, 36));
  });

  testBox('opens near the corner of an empty blank page', (_, box, _) async {
    pages = [_page('one', paper: _blank), _page('two', paper: _blank)];
    box
      ..layOut(_box)
      ..openOn(pages.first);
    expect(box.frame!.at.dy, 36);
    expect(box.frame!.at.dx, inInclusiveRange(25, 36));

    // So does the page after it.
    final x = box.frame!.at.dx;
    box.place(pages.first, Offset(x, 900));
    box.nextLine();
    expect(box.page!.pageId, 'two');
    expect(box.frame!.at.dy, 36);
    expect(box.frame!.at.dx, closeTo(x, 0.001));
  });

  testBox('moves on a moment after writing near its end', (
    tester,
    box,
    _,
  ) async {
    box
      ..layOut(_box)
      ..openOn(pages.first);
    final start = box.frame!.at;
    writeTo(box, start.dx + 50);
    await tester.pump(const Duration(seconds: 3));
    expect(box.isGliding, isFalse, reason: 'there is room left');

    writeTo(box, start.dx + 80);
    await tester.pump(const Duration(milliseconds: 600));
    expect(box.isGliding, isFalse, reason: 'the user may go on');
    // Dotting an i, further back.
    writeTo(box, start.dx + 60);
    await tester.pump(const Duration(milliseconds: 600));
    expect(box.isGliding, isFalse);
    await tester.pump(const Duration(milliseconds: 200));
    expect(box.isGliding, isTrue);

    box.glide(0.5);
    expect(box.frame!.at.dx, closeTo(start.dx + 32.5, 0.1));
    arrive(box);
    expect(box.isGliding, isFalse);
    expect(box.frame!.at, within(distance: 0.1, from: start.translate(65, 0)));
    await tester.pump(const Duration(seconds: 3));
    expect(box.isGliding, isFalse, reason: 'once');
  });

  testBox("doesn't move on while the user writes", (tester, box, _) async {
    box
      ..layOut(_box)
      ..openOn(pages.first);
    final start = box.frame!.at;
    writeTo(box, start.dx + 90);
    await tester.pump(const Duration(milliseconds: 500));
    box.penDown();
    await tester.pump(const Duration(seconds: 5));
    expect(box.isGliding, isFalse);
    expect(box.frame!.at, start);

    // Nor under a pen that lands as it goes.
    box.penUp(wrote: true);
    await tester.pump(const Duration(milliseconds: 800));
    box
      ..glide(0.4)
      ..penDown();
    final here = box.frame!.at;
    expect(box.isGliding, isFalse);
    box.glide(0.6);
    expect(box.frame!.at, here);
  });

  testBox('goes to the next line at the end of one', (tester, box, _) async {
    box
      ..layOut(_box)
      ..openOn(pages.first);
    final start = box.frame!.at;
    writeTo(box, start.dx + 20);
    while (!box.frame!.isAtRight) {
      box.right();
      arrive(box);
    }
    writeTo(box, 590);
    await tester.pump(const Duration(seconds: 1));
    arrive(box);
    expect(box.frame!.at, within(distance: 0.01, from: start.translate(0, 22)));
  });

  testBox('starts lines where the user put it', (tester, box, _) async {
    box
      ..layOut(_box)
      ..openOn(pages.first)
      ..place(pages.first, const Offset(220, 300));
    writeTo(box, 240);
    box
      ..right()
      ..glide(1)
      ..nextLine()
      ..glide(1);
    expect(box.frame!.at, const Offset(220, 322));

    // Until it's put elsewhere and written in again.
    box
      ..place(pages.first, const Offset(100, 400))
      ..nextLine()
      ..glide(1);
    expect(box.frame!.at, const Offset(220, 422));
    box.place(pages.first, const Offset(100, 400));
    writeTo(box, 110);
    box
      ..nextLine()
      ..glide(1);
    expect(box.frame!.at, const Offset(100, 422));
  });

  testBox('goes on to the next page, and stays on the last', (
    tester,
    box,
    _,
  ) async {
    box
      ..layOut(_box)
      ..openOn(pages.first)
      ..place(pages.first, const Offset(66, 5000));
    writeTo(box, 80);
    expect(box.canStartLine, isTrue);
    box.nextLine();
    expect(box.page!.pageId, 'two');
    expect(lineOf(box), closeTo(paperTopSpace + 22, 0.01));
    expect(box.frame!.at.dx, closeTo(66, 0.01));

    box.place(pages.last, const Offset(5000, 5000));
    expect(box.canStartLine, isFalse);
    expect(box.canGoRight, isFalse);
    final last = box.frame!.at;
    writeTo(box, 594);
    await tester.pump(const Duration(seconds: 1));
    arrive(box);
    expect(box.page!.pageId, 'two');
    expect(box.frame!.at, last);
  });

  testBox('goes to a page left when its own is deleted', (_, box, _) async {
    box
      ..layOut(_box)
      ..openOn(pages.last);
    pages = [pages.first];
    expect(box.frame, isNull, reason: 'until it is laid out again');
    box.layOut(_box);
    expect(box.page!.pageId, 'one');
    expect(box.frame!.page, const Size(595.28, 841.89));

    pages = [];
    box
      ..layOut(_box)
      ..right()
      ..nextLine()
      ..place(_page('gone'), Offset.zero);
    expect(box.page, isNull);
    expect(box.frame, isNull);
  });

  testBox('shows more of the line on a wider screen, as big', (
    _,
    box,
    _,
  ) async {
    box
      ..layOut(_box)
      ..openOn(pages.first);
    final before = (box.frame!.at.dx, box.scale);
    box.layOut(const Size(720, 100));
    expect(box.frame!.size.width, closeTo(200, 0.1));
    expect((box.frame!.at.dx, box.scale), before);
  });

  testBox('makes writing bigger and smaller, and keeps that', (
    tester,
    box,
    settings,
  ) async {
    box
      ..layOut(_box)
      ..openOn(pages.first);
    final left = box.frame!.at.dx;
    box.zoomIn();
    expect(box.scale, closeTo(3.6 * 1.2, 0.001));
    expect(box.frame!.at.dx, left, reason: 'the line starts there');
    await tester.pump();
    expect((await settings.zoomBox()).zoom, closeTo(3.6 * 1.2, 0.001));

    while (box.canZoomIn) {
      box.zoomIn();
    }
    expect(box.settings.zoom, ZoomBoxSettings.maxZoom);
    while (box.canZoomOut) {
      box.zoomOut();
    }
    expect(box.settings.zoom, ZoomBoxSettings.minZoom);

    // On a wide screen, no smaller than the whole width of the page.
    box.layOut(const Size(1190.56, 200));
    expect(box.canZoomOut, isFalse);
    expect(box.scale, closeTo(2, 0.001));
    box.zoomIn();
    expect(box.scale, closeTo(2.4, 0.001));
  });

  testBox('what is under two fingers stays under them', (_, box, _) async {
    box
      ..layOut(_box)
      ..openOn(pages.first)
      ..place(pages.first, const Offset(200, 300));
    Offset under(Offset at) => box.frame!.at + at / box.scale;
    final spot = under(const Offset(100, 60));
    box.drag(const Offset(100, 60), const Offset(140, 90), zoom: 5);
    expect(under(const Offset(140, 90)), within(distance: 0.01, from: spot));
  });

  testBox('leaves room for the pages, whatever height is saved', (
    _,
    box,
    _,
  ) async {
    for (final room in [120.0, 200.0, 240.0, 600.0, 1200.0]) {
      for (final wanted in [0.0, 100.0, 5000.0]) {
        box.setHeight(wanted, room: room);
        final height = box.heightIn(room);
        expect(height, inInclusiveRange(ZoomBoxViewModel.least, room));
        if (room >= 200) {
          expect(room - height, greaterThanOrEqualTo(88));
        }
      }
    }
  });

  testBox('stays put when that is what the user wants', (tester, box, _) async {
    box
      ..layOut(_box)
      ..openOn(pages.first);
    final start = box.frame!.at;
    writeTo(box, start.dx + 95);
    box.setMovesOn(false);
    await tester.pump(const Duration(seconds: 3));
    writeTo(box, start.dx + 95);
    await tester.pump(const Duration(seconds: 3));
    expect(box.isGliding, isFalse);
    expect(box.frame!.at, start);
  });
}
