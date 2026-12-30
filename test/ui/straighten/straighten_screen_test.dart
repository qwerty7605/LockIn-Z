import 'dart:math' show Point;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/photo_repository.dart';
import 'package:lockin_z/data/repositories/settings_repository.dart';
import 'package:lockin_z/domain/models/page_look.dart';
import 'package:lockin_z/domain/models/photo_corners.dart';
import 'package:lockin_z/ui/core/page_look_choice.dart';
import 'package:lockin_z/ui/straighten/widgets/straighten_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../helpers/photos.dart';

const _page = PhotoCorners(
  topLeft: Point(0.2, 0.1),
  topRight: Point(0.8, 0.2),
  bottomRight: Point(0.9, 0.9),
  bottomLeft: Point(0.1, 0.8),
);

ui.Image _photo() {
  final recorder = ui.PictureRecorder();
  ui.Canvas(recorder).drawColor(const ui.Color(0xFF3366CC), ui.BlendMode.src);
  return recorder.endRecording().toImageSync(200, 100);
}

StraightenPainter _painter(WidgetTester tester) =>
    tester.widget<CustomPaint>(_paint).painter! as StraightenPainter;

final _paint = find.byWidgetPredicate(
  (widget) => widget is CustomPaint && widget.painter is StraightenPainter,
);

void main() {
  late AppDatabase db;
  late FakePhotoStraightener straightener;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    straightener = FakePhotoStraightener(page: _page);
  });
  tearDown(() => db.close());

  /// Opens the screen from a button, and gives what it returns.
  Future<ValueGetter<(bool, Uint8List?)>> open(
    WidgetTester tester, {
    bool wholeToo = true,
    Future<ui.Image> Function()? photo,
  }) async {
    var closed = false;
    Uint8List? made;
    await tester.pumpWidget(
      Provider(
        create: (_) => PhotoRepository(
          SettingsRepository(db),
          picker: FakePhotoPicker(),
          straightener: straightener,
        ),
        child: MaterialApp(
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () async {
                made = await showStraightenScreen(
                  context,
                  loadPhoto: photo ?? () async => _photo(),
                  wholeToo: wholeToo,
                );
                closed = true;
              },
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    return () => (closed, made);
  }

  bool canFinish(WidgetTester tester) =>
      tester
          .widget<TextButton>(find.widgetWithText(TextButton, 'Done'))
          .onPressed !=
      null;

  testWidgets('drags a corner of the page found, and gives its picture', (
    tester,
  ) async {
    final result = await open(tester);
    final shown = _painter(tester).shown.shift(tester.getTopLeft(_paint));
    expect(shown.width / shown.height, closeTo(2, 1e-9));
    expect(_painter(tester).corners, _page);

    final corner = Offset(
      shown.left + 0.2 * shown.width,
      shown.top + 0.1 * shown.height,
    );
    final finger = await tester.startGesture(corner);
    await finger.moveBy(Offset(-0.1 * shown.width, 0));
    await tester.pump();
    expect(_painter(tester).dragging, 0);
    await finger.up();
    await tester.pumpAndSettle();
    expect(_painter(tester).dragging, isNull);
    expect(_painter(tester).corners.topLeft.x, closeTo(0.1, 1e-6));

    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();

    expect(result(), (true, FakePhotoStraightener.picture));
    expect(straightener.straightened.single.topLeft.x, closeTo(0.1, 1e-6));
  });

  testWidgets('picks the whole photo, finds the page again, and turns', (
    tester,
  ) async {
    await open(tester);

    await tester.tap(find.text('Whole photo'));
    await tester.pumpAndSettle();
    expect(_painter(tester).corners.isWhole, isTrue);

    await tester.tap(find.text('Find the page'));
    await tester.pumpAndSettle();
    expect(_painter(tester).corners, _page);

    await tester.tap(find.text('Turn right'));
    await tester.pumpAndSettle();
    final painter = _painter(tester);
    expect(painter.turns, 1);
    expect(painter.shown.width / painter.shown.height, closeTo(0.5, 1e-9));
  });

  testWidgets('gives the page a look, and starts with it next time', (
    tester,
  ) async {
    await open(tester);
    expect(_painter(tester).page, isNull);

    await tester.tap(find.text('White paper'));
    await tester.pumpAndSettle();
    expect(_painter(tester).page, isNotNull);

    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(straightener.looks, [PageLook.whitePaper]);

    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<PageLookChoice>(find.byType(PageLookChoice)).look,
      PageLook.whitePaper,
    );
  });

  testWidgets('has the looks in a menu on a phone on its side', (tester) async {
    tester.view
      ..physicalSize = const Size(640, 360)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await open(tester);
    expect(find.byType(PageLookChoice), findsNothing);

    await tester.tap(find.byTooltip('How the page looks'));
    await tester.pumpAndSettle();
    // The menu item takes the tap, not its text.
    await tester.tap(find.text('Black and white'), warnIfMissed: false);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();

    expect(straightener.looks, [PageLook.blackAndWhite]);
  });

  testWidgets('a look is a change to a picture on a page already', (
    tester,
  ) async {
    straightener.page = null;
    await open(tester, wholeToo: false);
    expect(canFinish(tester), isFalse);

    await tester.tap(find.text('White paper'));
    await tester.pumpAndSettle();
    expect(canFinish(tester), isTrue);

    // The next picture starts as it is.
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(canFinish(tester), isFalse);
  });

  testWidgets('cancels', (tester) async {
    final result = await open(tester);

    await tester.tap(find.byTooltip('Cancel'));
    await tester.pumpAndSettle();

    expect(result(), (true, null));
    expect(straightener.straightened, isEmpty);
  });

  testWidgets('the whole of a picture on a page already is no change', (
    tester,
  ) async {
    straightener.page = null;
    await open(tester, wholeToo: false);
    expect(canFinish(tester), isFalse);

    await tester.tap(find.text('Turn right'));
    await tester.pumpAndSettle();
    expect(canFinish(tester), isTrue);
  });

  testWidgets("says when the photo can't be opened or straightened", (
    tester,
  ) async {
    await open(tester, photo: () => Future.error(Exception('gone')));
    expect(tester.takeException(), isException);
    expect(find.text("Couldn't open the photo."), findsOneWidget);
    expect(canFinish(tester), isFalse);
    await tester.tap(find.byTooltip('Cancel'));
    await tester.pumpAndSettle();

    final result = await open(tester);
    straightener.error = Exception('no memory');
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isException);
    expect(find.text("Couldn't straighten the photo."), findsOneWidget);
    expect(result().$1, isFalse);
  });
}
