import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/ui/browser/widgets/one_place.dart';
import 'package:material_ui/material_ui.dart';

/// Counts how often it's shown at the same time.
class _Once extends StatefulWidget {
  const _Once();

  static var shown = 0;
  static var most = 0;

  @override
  State<_Once> createState() => _OnceState();
}

class _OnceState extends State<_Once> {
  @override
  void initState() {
    super.initState();
    _Once.shown++;
    if (_Once.shown > _Once.most) _Once.most = _Once.shown;
  }

  @override
  void dispose() {
    _Once.shown--;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => const SizedBox.expand();
}

void main() {
  setUp(() => _Once.shown = _Once.most = 0);

  final website = Object();
  Widget place(String name, {Object? what}) => Expanded(
    key: ValueKey(name),
    child: OnePlace(what: what ?? website, child: const _Once()),
  );
  Future<void> pump(WidgetTester tester, List<Widget> places) async {
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Column(children: places),
      ),
    );
    await tester.pumpAndSettle();
  }

  Finder shownIn(String name) => find.descendant(
    of: find.byKey(ValueKey(name)),
    matching: find.byType(_Once),
  );

  testWidgets('what is shown somewhere moves to the newest place', (
    tester,
  ) async {
    await pump(tester, [place('screen')]);
    expect(shownIn('screen'), findsOneWidget);

    // Both are there for a while, as while a screen slides away.
    await pump(tester, [place('screen'), place('window')]);
    expect(shownIn('screen'), findsNothing);
    expect(shownIn('window'), findsOneWidget);
    await pump(tester, [place('window')]);
    expect(shownIn('window'), findsOneWidget);

    // One goes as the other comes.
    await pump(tester, [place('panel')]);
    expect(shownIn('panel'), findsOneWidget);
    // Two new ones at once: the last one gets it.
    await pump(tester, [place('panel'), place('one'), place('two')]);
    expect(find.byType(_Once), findsOneWidget);
    expect(shownIn('two'), findsOneWidget);
    expect(_Once.most, 1);

    // Gone, it can be shown again anywhere, at once.
    await pump(tester, []);
    expect(_Once.shown, 0);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Column(children: [place('screen')]),
      ),
    );
    expect(shownIn('screen'), findsOneWidget);
  });

  testWidgets('a place that goes before its turn leaves it for the next', (
    tester,
  ) async {
    Future<void> show(List<Widget> places) => tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Column(children: places),
      ),
    );
    await show([place('screen')]);
    await show([place('screen'), place('window')]);
    await show([]);
    await show([place('panel')]);
    await tester.pumpAndSettle();
    expect(shownIn('panel'), findsOneWidget);
    expect(_Once.most, 1);
  });

  testWidgets('different websites are each in their own place', (tester) async {
    final other = Object();
    await pump(tester, [place('left'), place('right', what: other)]);
    expect(find.byType(_Once), findsNWidgets(2));

    // The place on the left goes over to the other's website.
    await pump(tester, [
      place('left', what: other),
      place('right', what: other),
    ]);
    expect(shownIn('left'), findsOneWidget);
    expect(shownIn('right'), findsNothing);
    // And the first is free for another place.
    await pump(tester, [place('left', what: other), place('new')]);
    expect(shownIn('new'), findsOneWidget);
    expect(shownIn('left'), findsOneWidget);
  });
}
