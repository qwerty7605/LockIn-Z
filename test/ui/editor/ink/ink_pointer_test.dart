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

  test("knows the pen's eraser end and side button", () {
    InkPointer from(PointerDeviceKind kind, {int buttons = kPrimaryButton}) =>
        InkPointer.fromEvent(PointerDownEvent(kind: kind, buttons: buttons), 1);

    expect(from(PointerDeviceKind.invertedStylus).wantsEraser, isTrue);
    final button = from(
      PointerDeviceKind.stylus,
      buttons: kPrimaryButton | kPrimaryStylusButton,
    );
    expect(button.sideButton, isTrue);
    expect(button.wantsEraser, isFalse);
    expect(from(PointerDeviceKind.stylus).sideButton, isFalse);
    expect(
      from(
        PointerDeviceKind.touch,
        buttons: kPrimaryButton | kSecondaryButton,
      ).sideButton,
      isFalse,
    );
  });
}
