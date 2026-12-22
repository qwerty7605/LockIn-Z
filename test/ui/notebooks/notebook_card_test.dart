import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/domain/models/notebook.dart';
import 'package:lockin_z/ui/notebooks/widgets/notebook_card.dart';
import 'package:material_ui/material_ui.dart';

void main() {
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
}
