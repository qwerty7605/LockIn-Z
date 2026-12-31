import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/ui/core/layout/beside_menu.dart';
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

  testWidgets('a page beside the menu is still on a tablet', (tester) async {
    late bool shown;
    late String device;
    Future<void> pump({required bool isShown}) => tester.pumpWidget(
      MediaQuery(
        // What the menu leaves of a tablet of 600 by 960.
        data: const MediaQueryData(size: Size(520, 960)),
        child: BesideMenu(
          isShown: isShown,
          tappedAgain: ChangeNotifier(),
          child: Builder(
            builder: (context) {
              shown = BesideMenu.isShownTo(context);
              device = deviceName(context);
              return const SizedBox();
            },
          ),
        ),
      ),
    );

    await pump(isShown: true);
    expect((shown, device), (true, 'tablet'));
    await pump(isShown: false);
    expect((shown, device), (false, 'phone'));
  });

  testWidgets('pages have even margins, and a column in the middle where there '
      'is much more room', (tester) async {
    Future<EdgeInsets> marginsOf(double width) async {
      late EdgeInsets margins;
      await tester.pumpWidget(
        MediaQuery(
          data: MediaQueryData(size: Size(width, 1280)),
          child: Builder(
            builder: (context) {
              margins = columnMargins(context);
              return const SizedBox();
            },
          ),
        ),
      );
      return margins;
    }

    for (final (width, side) in const [
      (360.0, 16.0),
      (700.0, 24.0),
      // A tablet of 800 with the menu: 26 would be out of line with the title.
      (720.0, 24.0),
      (800.0, 66.0),
      (1200.0, 266.0),
    ]) {
      expect(
        await marginsOf(width),
        EdgeInsets.symmetric(horizontal: side),
        reason: '$width wide',
      );
    }
  });
}
