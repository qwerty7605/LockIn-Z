import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/ui/editor/widgets/pdf_page_layer.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/pdf.dart';

const _letter = Size(612, 792);

/// Shows [page] at [rect] on a 400 x 600 screen with two pixels to each
/// logical pixel, and lets its first drawing show.
Future<void> _show(WidgetTester tester, FakeOpenPdfPage page, Rect rect) async {
  tester.view
    ..physicalSize = const Size(800, 1200)
    ..devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MediaQuery.fromView(
      view: tester.view,
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Stack(
          children: [
            Positioned.fromRect(
              rect: rect,
              child: PdfPageLayer(page: page),
            ),
          ],
        ),
      ),
    ),
  );
  await tester.pump();
}

void main() {
  testWidgets('draws the whole page at the resolution it is shown', (
    tester,
  ) async {
    final page = FakeOpenPdfPage(_letter);

    // Half size on a two-pixel screen: one pixel per point.
    await _show(tester, page, const Rect.fromLTWH(0, 0, 306, 396));
    await tester.pump(PdfPageLayer.settleDelay);

    final drawing = page.drawings.single;
    expect(drawing.area, Offset.zero & _letter);
    expect(drawing.scale, 1);
  });

  testWidgets('draws the part in view sharp once the view settles', (
    tester,
  ) async {
    final page = FakeOpenPdfPage(_letter);

    // Twice the size, so four pixels per point, scrolled right and down.
    await _show(tester, page, const Rect.fromLTWH(-100, -200, 1224, 1584));

    final whole = page.drawings.single;
    expect(whole.area, Offset.zero & _letter);
    final wholePixels =
        whole.scale * whole.scale * _letter.width * _letter.height;
    expect(wholePixels, closeTo(PdfPageLayer.maxWholePixels, 1));

    await tester.pump(PdfPageLayer.settleDelay);

    expect(page.drawings, hasLength(2));
    final detail = page.drawings.last;
    expect(detail.scale, 4);
    // In view: points 50 to 250 across and 100 to 400 down. Around it, a
    // quarter of its longer side, within the page.
    expect(detail.area, const Rect.fromLTRB(0, 25, 325, 475));
  });

  testWidgets('waits for zooming to pause before drawing again', (
    tester,
  ) async {
    final page = FakeOpenPdfPage(_letter);
    await _show(tester, page, const Rect.fromLTWH(0, 0, 306, 396));
    final first = page.drawings.single;

    await _show(tester, page, const Rect.fromLTWH(0, 0, 459, 594));
    await tester.pump(PdfPageLayer.settleDelay ~/ 2);
    expect(page.drawings, hasLength(1));

    await tester.pump(PdfPageLayer.settleDelay);
    await tester.pump();
    expect(page.drawings, hasLength(2));
    // 1.5 pixels per point, drawn at the next quarter step of 2: 2^0.75.
    expect(page.drawings.last.scale, closeTo(1.682, 0.001));
    expect(first.image!.debugDisposed, isTrue);
  });

  testWidgets('stops drawing and frees its images when removed', (
    tester,
  ) async {
    final page = FakeOpenPdfPage(_letter);
    await _show(tester, page, const Rect.fromLTWH(0, 0, 306, 396));
    final shown = page.drawings.single;
    page.holdDrawings = true;
    await _show(tester, page, const Rect.fromLTWH(0, 0, 459, 594));
    await tester.pump(PdfPageLayer.settleDelay);
    final pending = page.drawings.last;

    await tester.pumpWidget(const SizedBox());

    expect(shown.image!.debugDisposed, isTrue);
    expect(pending.cancelled, isTrue);
  });

  testWidgets("says so when the page can't be drawn", (tester) async {
    final page = FakeOpenPdfPage(_letter)..holdDrawings = true;
    await _show(tester, page, const Rect.fromLTWH(0, 0, 306, 396));
    expect(find.byType(Text), findsNothing);

    // As when it's given up.
    page.drawings.single
      ..cancelled = true
      ..finish();
    await tester.pump();
    await tester.pump(PdfPageLayer.settleDelay);

    expect(find.text("This page of the PDF can't be shown."), findsOneWidget);
    expect(page.drawings, hasLength(1));

    // It fits the small pictures of the pages too.
    await _show(tester, page, const Rect.fromLTWH(0, 0, 40, 50));
    expect(tester.takeException(), isNull);
  });

  testWidgets('stays blank for pages of impossible sizes', (tester) async {
    for (final size in const [
      Size.zero,
      Size(0, 792),
      Size(612, 0),
      Size(double.nan, 792),
      Size(612, double.infinity),
      Size(1e-30, 1e-30),
      Size(4e9, 4e9),
      Size(4e9, 1e-9),
      Size(1e-9, 4e9),
    ]) {
      final page = FakeOpenPdfPage(size);
      await _show(tester, page, const Rect.fromLTWH(-100, -200, 1224, 1584));
      await tester.pump(PdfPageLayer.settleDelay);

      expect(tester.takeException(), isNull, reason: '$size');
      for (final drawing in page.drawings) {
        final pixels =
            drawing.area.width *
            drawing.area.height *
            drawing.scale *
            drawing.scale;
        expect(
          pixels,
          lessThanOrEqualTo(PdfPageLayer.maxDetailPixels),
          reason: '$size',
        );
      }
    }
  });
}
