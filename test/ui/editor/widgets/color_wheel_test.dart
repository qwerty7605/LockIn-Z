import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/ui/editor/widgets/color_wheel.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('places hues around the center and saturation outward', () {
    const radius = 100.0;
    const red = HSVColor.fromAHSV(1, 0, 1, 1);
    expect(
      ColorWheel.offsetOf(red, radius),
      offsetMoreOrLessEquals(const Offset(100, 0)),
    );

    const paleBlue = HSVColor.fromAHSV(1, 240, 0.5, 0.8);
    final back = ColorWheel.colorAt(
      ColorWheel.offsetOf(paleBlue, radius),
      radius,
      paleBlue.withHue(0).withSaturation(0),
    );
    expect(back.hue, closeTo(240, 1e-6));
    expect(back.saturation, closeTo(0.5, 1e-6));
    expect(back.value, 0.8);

    final pastEdge = ColorWheel.colorAt(const Offset(0, 300), radius, red);
    expect(pastEdge.saturation, 1);
  });

  testWidgets('touching the wheel picks the color there', (tester) async {
    HSVColor? picked;
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Center(
          child: ColorWheel(
            color: const HSVColor.fromAHSV(1, 0, 0, 0.5),
            onChanged: (color) => picked = color,
          ),
        ),
      ),
    );

    // Straight down is a quarter turn clockwise from red.
    await tester.tapAt(
      tester.getCenter(find.byType(ColorWheel)) + const Offset(0, 50),
    );

    expect(picked!.hue, closeTo(90, 1e-6));
    expect(picked!.saturation, closeTo(0.5, 1e-6));
    expect(picked!.value, 0.5);
  });
}
