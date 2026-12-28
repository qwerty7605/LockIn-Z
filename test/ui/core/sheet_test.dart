import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/ui/core/sheet.dart';
import 'package:lockin_z/ui/core/themes/app_theme.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('rows in a sheet are as far from both sides as its title', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => showSheet<void>(
              context,
              builder: (context) => const Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: sheetMargin),
                    child: Text('Title', key: Key('title')),
                  ),
                  ListTile(
                    leading: Icon(LucideIcons.plus, key: Key('first')),
                    title: Text('A row'),
                    trailing: Icon(LucideIcons.chevronRight, key: Key('last')),
                  ),
                  ListTile(
                    contentPadding: sheetRowWithButton,
                    title: Text('A row with a button', key: Key('words')),
                    trailing: IconButton(
                      onPressed: null,
                      icon: Icon(LucideIcons.trash2, key: Key('button')),
                    ),
                  ),
                ],
              ),
            ),
            child: const Text('Open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();

    // It stands in the middle of a wide screen.
    final sheet = tester.getRect(
      find
          .descendant(
            of: find.byType(BottomSheet),
            matching: find.byType(Material),
          )
          .first,
    );
    for (final key in ['title', 'first', 'words']) {
      expect(tester.getRect(find.byKey(Key(key))).left - sheet.left, 24);
    }
    for (final key in ['last', 'button']) {
      expect(sheet.right - tester.getRect(find.byKey(Key(key))).right, 24);
    }
  });

  test('every sheet is opened the same way, so they are all alike', () {
    final others = [
      for (final file in Directory('lib').listSync(recursive: true))
        if (file is File &&
            file.path.endsWith('.dart') &&
            file.path != 'lib/ui/core/sheet.dart' &&
            file.readAsStringSync().contains('showModalBottomSheet'))
          file.path,
    ];
    expect(others, isEmpty, reason: 'Open sheets with showSheet instead.');
  });
}
