import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/app.dart';
import 'package:lockin_z/config/dependencies.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/ui/editor/widgets/page_canvas.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'helpers/database.dart';
import 'helpers/images.dart';
import 'helpers/pdf.dart';
import 'helpers/recording.dart';

Future<void> _pumpApp(WidgetTester tester, AppDatabase db) async {
  await tester.pumpWidget(
    MultiProvider(
      providers: appProviders(
        db,
        pdfStore: MemoryPdfStore(),
        recordingStore: MemoryRecordingStore(),
        imageStore: MemoryImageStore(),
        pictureDecoder: FakePictureDecoder(),
      ),
      child: const LockInZApp(),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgetsWithDatabase('opens on the notebook list', (tester, db) async {
    await _pumpApp(tester, db);

    expect(find.text('Lock In Z'), findsOneWidget);
    expect(find.text('No notebooks yet'), findsOneWidget);
  });

  testWidgetsWithDatabase('a new notebook opens on a blank page', (
    tester,
    db,
  ) async {
    await _pumpApp(tester, db);

    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Biology');
    await tester.tap(find.text('Create'));
    await tester.pumpAndSettle();

    expect(find.byType(PageCanvas), findsOneWidget);
    expect(find.widgetWithText(AppBar, 'Biology'), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();

    expect(find.byType(PageCanvas), findsNothing);
    expect(find.text('Biology'), findsOneWidget);
  });
}
