import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/ui/editor/ink/ink_pointer.dart';

void main() {
  test('converts positions and distances to page coordinates', () {
    final pointer = InkPointer.fromEvent(
      const PointerDownEvent(position: Offset(100, 50)),
      2,
    );

    expect((pointer.x, pointer.y), (50, 25));
    expect(pointer.hitRadius, 12);
  });

  test("scales a pen's pressure to between 0 and 1", () {
    final pointer = InkPointer.fromEvent(
      const PointerDownEvent(
        kind: PointerDeviceKind.stylus,
        pressure: 1.5,
        pressureMin: 1,
        pressureMax: 3,
      ),
      1,
    );

    expect(pointer.pressure, 0.25);
  });

  test('has no pressure for fingers, which only fake it', () {
    final pointer = InkPointer.fromEvent(
      const PointerDownEvent(pressure: 0.7, pressureMax: 2),
      1,
    );

    expect(pointer.pressure, isNull);
  });

  test("wants the eraser for the pen's eraser end or side button", () {
    bool wantsEraser(PointerDeviceKind kind, {int buttons = kPrimaryButton}) =>
        InkPointer.fromEvent(
          PointerDownEvent(kind: kind, buttons: buttons),
          1,
        ).wantsEraser;

    expect(wantsEraser(PointerDeviceKind.invertedStylus), isTrue);
    expect(
      wantsEraser(
        PointerDeviceKind.stylus,
        buttons: kPrimaryButton | kPrimaryStylusButton,
      ),
      isTrue,
    );
    expect(wantsEraser(PointerDeviceKind.stylus), isFalse);
    expect(
      wantsEraser(
        PointerDeviceKind.touch,
        buttons: kPrimaryButton | kSecondaryButton,
      ),
      isFalse,
    );
  });
}
