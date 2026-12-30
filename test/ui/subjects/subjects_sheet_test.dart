import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/repositories/subject_repository.dart';
import 'package:lockin_z/domain/models/subject.dart';
import 'package:lockin_z/ui/subjects/widgets/subjects_sheet.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../helpers/database.dart';
import '../../helpers/planner.dart';

void main() {
  testWidgetsWithDatabase('a subject has to have a name of its own', (
    tester,
    db,
  ) async {
    final subjects = SubjectRepository(db);
    await subjects.save(
      const Subject(id: '', name: 'Biology', color: 0xFF2E7D32),
    );
    await tester.pumpWidget(
      Provider.value(
        value: subjects,
        child: MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => showSubjectsSheet(context),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await settle(tester);

    await tester.tap(find.text('New subject'));
    await tester.pumpAndSettle();
    expect(find.text('Type a name.'), findsNothing);
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    // It's still open, and says why.
    expect(find.text('Type a name.'), findsOneWidget);

    final name = find.widgetWithText(TextField, 'Name');
    await tester.enterText(name, 'biology ');
    await tester.pumpAndSettle();
    expect(find.text('You already have "Biology".'), findsOneWidget);
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(await subjects.subjects(), hasLength(1));

    // What's wrong goes as soon as it's right.
    await tester.enterText(name, 'Biology lab');
    await tester.pumpAndSettle();
    expect(find.text('You already have "Biology".'), findsNothing);
    await tester.tap(find.text('Save'));
    await settle(tester);
    expect(
      [for (final subject in await subjects.subjects()) subject.name],
      ['Biology', 'Biology lab'],
    );

    // Its own name is no other's.
    await tester.tap(find.text('Biology lab'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Code'), 'BIO 1');
    await tester.tap(find.text('Save'));
    await settle(tester);
    expect((await subjects.subjects()).last.code, 'BIO 1');
  });

  testWidgetsWithDatabase('one that shares a name from before can be changed', (
    tester,
    db,
  ) async {
    final subjects = SubjectRepository(db);
    const math = Subject(id: '', name: 'Math', color: 0xFF1E5BD8);
    await subjects.save(math);
    await subjects.save(math.copyWith(color: 0xFFD32F2F));
    await tester.pumpWidget(
      Provider.value(
        value: subjects,
        child: MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => showSubjectsSheet(context),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await settle(tester);
    await tester.tap(find.text('Math').last);
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Code'), 'MATH 2');
    await tester.tap(find.text('Save'));
    await settle(tester);
    expect((await subjects.subjects()).last.code, 'MATH 2');
  });
}
