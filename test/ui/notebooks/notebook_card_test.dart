import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/domain/models/library.dart';
import 'package:lockin_z/domain/models/notebook.dart';
import 'package:lockin_z/ui/core/themes/app_theme.dart';
import 'package:lockin_z/ui/notebooks/widgets/card_grid.dart';
import 'package:lockin_z/ui/notebooks/widgets/card_words.dart';
import 'package:lockin_z/ui/notebooks/widgets/folder_widgets.dart';
import 'package:lockin_z/ui/notebooks/widgets/notebook_card.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/fonts.dart';

void main() {
  setUpAll(loadRealFonts);

  testWidgets('says when a notebook was last edited, in few words', (
    tester,
  ) async {
    final now = DateTime.now();
    Future<void> shows(DateTime edited, String text) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Center(
            child: SizedBox(
              width: 200,
              height: 260,
              child: NotebookCard(
                notebook: Notebook(
                  id: 'notes',
                  title: 'Biology',
                  createdAt: edited,
                  updatedAt: edited.toUtc(),
                ),
                onShare: (_) {},
                onRename: () {},
                onDelete: () {},
              ),
            ),
          ),
        ),
      );
      expect(find.text(text), findsOneWidget);
    }

    await shows(now, 'Edited today');
    // Another day of this year, whichever day it is now.
    final month = now.month == 1 ? 6 : 1;
    await shows(
      DateTime(now.year, month, 5, 12),
      month == 1 ? 'Edited Jan 5' : 'Edited Jun 5',
    );
    await shows(
      DateTime(now.year - 1, 3, 5, 12),
      'Edited Mar 5, ${now.year - 1}',
    );
  });

  testWidgets('a long name has two lines, and all pictures are as big', (
    tester,
  ) async {
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    final day = DateTime(2027);
    const names = [
      'Biology',
      'Introduction to Philosophy',
      'Notes of the whole second semester, with the exams',
    ];
    // A phone, one with big letters, and a tablet.
    for (final (size, words) in const [
      (Size(360, 780), 1.0),
      (Size(360, 780), 2.0),
      (Size(1280, 800), 1.0),
    ]) {
      tester.view
        ..physicalSize = size
        ..devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = words;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: Builder(
              builder: (context) => GridView(
                gridDelegate: CardGrid(
                  columns: size.width < 600 ? 2 : null,
                  spacing: 16,
                  wordsHeight: CardWords.heightIn(context),
                ),
                children: [
                  for (final name in names)
                    NotebookCard(
                      notebook: Notebook(
                        id: name,
                        title: name,
                        createdAt: day,
                        updatedAt: day,
                      ),
                      onShare: (_) {},
                      onRename: () {},
                      onDelete: () {},
                    ),
                  FolderCard(
                    folder: Folder(id: 'f', name: names.last, createdAt: day),
                    notebookCount: 2,
                    folderCount: 0,
                    onOpen: () {},
                    onRename: () {},
                    onColor: () {},
                    onMove: () {},
                    onDelete: () {},
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      final reason = '$size, $words';
      for (final cover in tester.widgetList(find.byType(NotebookCover))) {
        expect(
          tester.getSize(find.byWidget(cover)).aspectRatio,
          moreOrLessEquals(NotebookCover.shape.aspectRatio, epsilon: 0.001),
          reason: reason,
        );
      }
      RenderParagraph paragraph(String name) =>
          tester.renderObject(find.text(name, findRichText: true).first);
      if (words == 1) {
        expect(paragraph(names[1]).didExceedMaxLines, isFalse, reason: reason);
      }
      expect(
        paragraph(names[1]).size.height,
        greaterThan(paragraph(names[0]).size.height),
        reason: reason,
      );
      // What's under it is there as well, on the card.
      final cards = find.byType(NotebookCard);
      expect(
        tester.getRect(find.textContaining('Edited').first).bottom,
        lessThanOrEqualTo(tester.getRect(cards.first).bottom),
        reason: reason,
      );
      expect(
        tester.getRect(find.text('2 notebooks')).bottom,
        lessThanOrEqualTo(tester.getRect(find.byType(FolderCard)).bottom),
        reason: reason,
      );
    }
    // What has a sparkle on it is made by the AI, which covers aren't.
    expect(find.byIcon(LucideIcons.sparkles), findsNothing);
  });
}
