import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/ui/core/back_closes.dart';
import 'package:material_ui/material_ui.dart';

/// A screen over another one, with something open for each of [open].
class _Screen extends StatefulWidget {
  const _Screen();

  @override
  State<_Screen> createState() => _ScreenState();
}

class _ScreenState extends State<_Screen> {
  final open = <String>[];
  final closedByBack = <String>[];

  void change(VoidCallback change) => setState(change);

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Screen')),
    body: Column(
      children: [
        for (final name in open)
          BackCloses(
            key: ValueKey(name),
            onBack: () => change(() {
              closedByBack.add(name);
              open.remove(name);
            }),
            child: Text(name),
          ),
      ],
    ),
  );
}

void main() {
  Future<_ScreenState> pumpScreen(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute<void>(builder: (_) => const _Screen()),
            ),
            child: const Text('Open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    return tester.state(find.byType(_Screen));
  }

  Future<void> goBack(WidgetTester tester) async {
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
  }

  testWidgets('Back closes what opened last, then the one before it, then '
      'leaves', (tester) async {
    final screen = await pumpScreen(tester);
    screen.change(() => screen.open.add('One'));
    await tester.pumpAndSettle();
    screen.change(() => screen.open.add('Two'));
    await tester.pumpAndSettle();

    await goBack(tester);
    expect(screen.open, ['One']);
    await goBack(tester);
    expect(screen.open, isEmpty);
    expect(screen.closedByBack, ['Two', 'One']);
    expect(find.text('Screen'), findsOneWidget);
    await goBack(tester);
    expect(find.text('Screen'), findsNothing);
  });

  testWidgets('what closed by itself takes no Back, and is not closed again', (
    tester,
  ) async {
    final screen = await pumpScreen(tester);
    screen.change(() => screen.open.add('One'));
    await tester.pumpAndSettle();
    screen.change(screen.open.clear);
    await tester.pumpAndSettle();
    expect(screen.closedByBack, isEmpty);

    await goBack(tester);
    expect(find.text('Screen'), findsNothing);
  });

  testWidgets('what is gone before the next frame leaves nothing behind', (
    tester,
  ) async {
    final screen = await pumpScreen(tester);
    screen.change(() => screen.open.add('One'));
    await tester.pump(Duration.zero, EnginePhase.build);
    screen.change(screen.open.clear);
    await tester.pumpAndSettle();

    await goBack(tester);
    expect(find.text('Screen'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
