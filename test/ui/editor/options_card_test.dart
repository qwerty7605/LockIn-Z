import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/ui/editor/widgets/options_card.dart';

/// Where a card goes that would like to be [height] high.
Rect _card(
  Rect button,
  Size screen, {
  ToolOptionsSide side = ToolOptionsSide.below,
  EdgeInsets bars = EdgeInsets.zero,
  double height = 300,
}) {
  final place = OptionsPlace(button: button, side: side, bars: bars);
  final room = place.getConstraintsForChild(BoxConstraints.tight(screen));
  final size = room.constrain(Size(320, height));
  return place.getPositionForChild(screen, size) & size;
}

void main() {
  const phone = Size(360, 780);
  const tablet = Size(1280, 800);

  test('fills a phone but for the same room at both sides, whichever tool '
      'it is for', () {
    for (final width in [320.0, 360.0, 412.0]) {
      for (var left = 4.0; left < width - 44; left += 40) {
        final card = _card(Rect.fromLTWH(left, 700, 40, 48), Size(width, 780));
        expect((card.left, card.right), (8, width - 8));
      }
    }
    // Where there's more room than it needs, it's in the middle.
    final card = _card(
      const Rect.fromLTWH(10, 700, 40, 48),
      const Size(560, 780),
    );
    expect(card.width, 440);
    expect(card.center.dx, 280);
  });

  test("starts at a tablet's tool, and keeps off the screen's edges", () {
    double left(double button) =>
        _card(Rect.fromLTWH(button, 60, 48, 48), tablet).left;
    expect(left(300), 300);
    expect(left(2), 8);
    expect(left(1200), 1280 - 8 - 320);
  });

  test('goes above tools at the bottom, and is no higher than fits there', () {
    const button = Rect.fromLTWH(100, 700, 40, 48);
    const bars = EdgeInsets.only(top: 30, bottom: 24);
    expect(_card(button, phone, bars: bars).bottom, 688);
    final tall = _card(button, phone, bars: bars, height: 2000);
    expect((tall.top, tall.bottom), (38, 688));
    // Below those at the top.
    const top = Rect.fromLTWH(100, 90, 40, 48);
    expect(_card(top, phone, bars: bars).top, 150);
    final long = _card(top, phone, bars: bars, height: 2000);
    expect((long.top, long.bottom), (150, 780 - 24 - 8));
  });

  test('is beside tools at a side, with the same room to them and to the '
      'edge', () {
    const left = Rect.fromLTWH(4, 300, 48, 48);
    const right = Rect.fromLTWH(308, 300, 48, 48);
    final after = _card(left, phone, side: ToolOptionsSide.right);
    expect((after.left, after.right, after.top), (64, 352, 300));
    final before = _card(right, phone, side: ToolOptionsSide.left);
    expect((before.left, before.right, before.top), (8, 296, 300));
    // As far up as it takes to fit.
    final low = _card(
      const Rect.fromLTWH(4, 700, 48, 48),
      phone,
      side: ToolOptionsSide.right,
    );
    expect(low.bottom, 772);
    final tall = _card(left, phone, side: ToolOptionsSide.right, height: 2000);
    expect((tall.top, tall.bottom), (8, 772));
  });

  test('finds a place on a screen too small for it', () {
    for (final side in ToolOptionsSide.values) {
      final card = _card(
        const Rect.fromLTWH(4, 4, 48, 48),
        const Size(60, 60),
        side: side,
      );
      expect(card.isFinite, isTrue);
      expect(card.width, greaterThanOrEqualTo(0));
    }
  });
}
