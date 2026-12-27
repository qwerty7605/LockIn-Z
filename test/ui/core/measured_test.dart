import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/ui/core/measured.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('tells how big its child is, only when that changes', (
    tester,
  ) async {
    final sizes = <Size>[];
    Future<void> pump(double height, {ValueChanged<Size>? onSize}) async {
      await tester.pumpWidget(
        Align(
          alignment: Alignment.topLeft,
          child: Measured(
            onSize: onSize ?? sizes.add,
            child: SizedBox(width: 50, height: height),
          ),
        ),
      );
    }

    await pump(20);
    expect(sizes, const [Size(50, 20)]);
    await pump(20);
    expect(sizes, hasLength(1));
    await pump(35);
    expect(sizes.last, const Size(50, 35));

    // Whoever asks now is told.
    final others = <Size>[];
    await pump(40, onSize: others.add);
    expect(others, const [Size(50, 40)]);
    expect(sizes, hasLength(2));
  });

  testWidgets("doesn't tell once it's gone", (tester) async {
    final sizes = <Size>[];
    await tester.pumpWidget(
      Measured(onSize: sizes.add, child: const SizedBox(height: 20)),
    );
    sizes.clear();
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
    expect(sizes, isEmpty);
  });
}
