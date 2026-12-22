import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/ui/core/layout/window_size.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('uses Material 3 breakpoints', () {
    expect(WindowSize.fromWidth(360), WindowSize.compact);
    expect(WindowSize.fromWidth(599.9), WindowSize.compact);
    expect(WindowSize.fromWidth(600), WindowSize.medium);
    expect(WindowSize.fromWidth(839.9), WindowSize.medium);
    expect(WindowSize.fromWidth(840), WindowSize.expanded);
    expect(WindowSize.fromWidth(1280), WindowSize.expanded);
  });

  testWidgets('the device keeps its name however it is held', (tester) async {
    Future<(String, IconData)> named(Size size) async {
      late (String, IconData) name;
      await tester.pumpWidget(
        MediaQuery(
          data: MediaQueryData(size: size),
          child: Builder(
            builder: (context) {
              name = (deviceName(context), deviceIcon(context));
              return const SizedBox();
            },
          ),
        ),
      );
      return name;
    }

    const phone = ('phone', LucideIcons.smartphone);
    const tablet = ('tablet', LucideIcons.tablet);
    expect(await named(const Size(360, 780)), phone);
    expect(await named(const Size(780, 360)), phone);
    expect(await named(const Size(800, 1280)), tablet);
    expect(await named(const Size(1280, 800)), tablet);
  });
}
