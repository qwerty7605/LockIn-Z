import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/ui/core/while_on_screen.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  late List<bool> told;
  setUp(() => told = []);

  Future<void> pump(WidgetTester tester, {bool shows = true}) =>
      tester.pumpWidget(
        MaterialApp(
          home: shows
              ? WhileOnScreen(onChanged: told.add, child: const Text('Search'))
              : const Text('Something else'),
        ),
      );

  testWidgets('tells when it comes and goes', (tester) async {
    await pump(tester);
    expect(told, [true]);
    await pump(tester);
    expect(told, [true]);
    await pump(tester, shows: false);
    expect(told, [true, false]);
  });

  testWidgets('tells when something opens over it, and closes', (tester) async {
    await pump(tester);
    final navigator = tester.state<NavigatorState>(find.byType(Navigator))
      ..push(MaterialPageRoute<void>(builder: (_) => const Text('Notebook')));
    await tester.pumpAndSettle();
    expect(told, [true, false]);
    navigator.pop();
    await tester.pumpAndSettle();
    expect(told, [true, false, true]);
  });

  testWidgets('tells when the user goes to another app, and comes back', (
    tester,
  ) async {
    addTearDown(
      () => tester.binding.handleAppLifecycleStateChanged(
        AppLifecycleState.resumed,
      ),
    );
    await pump(tester);
    void go(AppLifecycleState state) =>
        tester.binding.handleAppLifecycleStateChanged(state);
    // Like when the phone asks something: it still shows.
    go(AppLifecycleState.inactive);
    await tester.pump();
    expect(told, [true]);
    go(AppLifecycleState.hidden);
    go(AppLifecycleState.paused);
    await tester.pump();
    expect(told, [true, false]);
    go(AppLifecycleState.hidden);
    go(AppLifecycleState.inactive);
    go(AppLifecycleState.resumed);
    await tester.pump();
    expect(told, [true, false, true]);
  });

  testWidgets('says nothing while another screen covers it from the start', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        initialRoute: '/notebook',
        routes: {
          '/': (_) =>
              WhileOnScreen(onChanged: told.add, child: const Text('Search')),
          '/notebook': (_) => const Text('Notebook'),
        },
      ),
    );
    await tester.pumpAndSettle();
    expect(told, isEmpty);
  });
}
