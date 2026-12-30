import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/domain/models/zoom_box.dart';

import '../../helpers/hostile_notebook.dart';

void main() {
  group('settings', () {
    test('come back as they were saved', () {
      final settings = const ZoomBoxSettings().copyWith(
        zoom: 5.5,
        height: 0.5,
        movesOn: false,
        pause: const Duration(milliseconds: 1200),
        lineMm: 12,
        isKnown: true,
      );
      expect(ZoomBoxSettings.fromJson(settings.toJson()), settings);
      expect(
        ZoomBoxSettings.fromJson(const ZoomBoxSettings().toJson()),
        const ZoomBoxSettings(),
      );
    });

    test('stay within reach, whatever is saved', () {
      for (final json in <Object?>[
        null,
        'big',
        const <Object?>[],
        const <String, Object?>{},
        for (final value in hostileValues.values)
          for (final key in const ZoomBoxSettings(height: 0.4).toJson().keys)
            {...const ZoomBoxSettings().toJson(), key: value},
      ]) {
        final settings = ZoomBoxSettings.fromJson(json);
        expect(
          settings.zoom,
          inInclusiveRange(ZoomBoxSettings.minZoom, ZoomBoxSettings.maxZoom),
          reason: '$json',
        );
        expect(
          settings.height ?? 0.3,
          inInclusiveRange(
            ZoomBoxSettings.minHeight,
            ZoomBoxSettings.maxHeight,
          ),
          reason: '$json',
        );
        expect(
          settings.pause.inMilliseconds,
          inInclusiveRange(
            ZoomBoxSettings.minPause.inMilliseconds,
            ZoomBoxSettings.maxPause.inMilliseconds,
          ),
          reason: '$json',
        );
        expect(
          settings.lineMm,
          inInclusiveRange(
            ZoomBoxSettings.minLineMm,
            ZoomBoxSettings.maxLineMm,
          ),
          reason: '$json',
        );
      }
    });
  });

  group('the frame', () {
    const page = Size(600, 800);
    const frame = ZoomFrame(
      page: page,
      size: Size(100, 40),
      at: Offset(50, 100),
      lineStart: 50,
    );

    test('shows as much of the line as fits the box', () {
      // An A4 page's width at 4 pixels a point is 2381 pixels.
      final size = ZoomFrame.sizeIn(
        const Size(400, 200),
        const Size(595.28, 841.89),
        4,
      );
      expect(size.width, closeTo(100, 0.01));
      expect(size.height, closeTo(50, 0.01));
      // As big a part of a slide as wide as a poster.
      expect(
        ZoomFrame.sizeIn(const Size(400, 200), const Size(5952.8, 3000), 4),
        within(distance: 0.1, from: const Size(1000, 500)),
      );
    });

    test("doesn't show more than the page's width", () {
      final size = ZoomFrame.sizeIn(
        const Size(1200, 300),
        const Size(595.28, 841.89),
        1.5,
      );
      expect(size.width, closeTo(595.28, 0.01));
      expect(size.height, closeTo(595.28 / 4, 0.01));
    });

    test('goes along the line, then to the next one', () {
      final next = frame.right(20);
      expect(next.at, const Offset(115, 100));
      expect(next.lineStart, 50);

      var last = frame;
      while (!last.isAtRight) {
        last = last.right(20);
      }
      expect(last.at, const Offset(500, 100), reason: "the page's edge");
      expect(last.right(20).at, const Offset(50, 120));
    });

    test('goes back along the line, then to the end of the one above', () {
      expect(frame.left(20).at, const Offset(0, 100));
      expect(frame.left(20).left(20).at, const Offset(500, 80));
      expect(frame.moveTo(Offset.zero).left(20).at, Offset.zero);
    });

    test('stays on the page', () {
      expect(frame.moveTo(const Offset(-5, 900)).at, const Offset(0, 760));
      expect(frame.moveTo(const Offset(-5, 900)).isAtBottom, isTrue);
      expect(frame.moveTo(const Offset(900, 0)).nextLine(20).lineStart, 50);
      // A page smaller than the box, such as a narrow ribbon.
      const small = ZoomFrame(page: Size(100, 30), size: Size(100, 60));
      expect(small.moveTo(const Offset(40, 40)).at, Offset.zero);
      expect(small.isAtRight && small.isAtBottom, isTrue);
    });

    test('keeps where its line starts when it shows more or less', () {
      final wider = frame.resize(const Size(200, 80));
      expect(wider.at.dx, 50);
      expect(wider.at.dy, 100 - 40 * ZoomFrame.line);
      // Unless there's no room.
      expect(
        frame
            .moveTo(const Offset(500, 760))
            .resize(const Size(200, 80))
            .rect
            .bottomRight,
        const Offset(600, 800),
      );
    });

    test('moves on when writing reaches its last quarter', () {
      expect(frame.movesOnAt(120), isFalse);
      expect(frame.movesOnAt(130), isTrue);
      // At the end of the line there's room for another word.
      final last = frame.moveTo(const Offset(500, 100));
      expect(last.movesOnAt(580), isFalse);
      expect(last.movesOnAt(590), isTrue);
    });
  });
}
