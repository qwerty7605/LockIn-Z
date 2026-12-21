import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/repositories/friends_repository.dart';
import 'package:lockin_z/data/repositories/settings_repository.dart';
import 'package:lockin_z/ui/friends/view_models/friends_view_model.dart';
import 'package:lockin_z/ui/friends/widgets/friends_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../helpers/database.dart';
import '../../helpers/files.dart';
import '../../helpers/friends.dart';

void main() {
  testWidgetsWithDatabase('join, add a friend, accept one, and see who is '
      'studying', (tester, db) async {
    final now = DateTime(2026, 12, 20, 15);
    final server = FakeFriendsServer();
    final friends = FriendsRepository(
      SettingsRepository(db),
      server.api(),
      clock: () => now,
    );
    addTearDown(friends.dispose);
    server.overview = {
      'friends': [
        {
          'id': 'leo',
          'name': 'Leo',
          'tag': '1234',
          'studyingUntil': now
              .add(const Duration(minutes: 10))
              .millisecondsSinceEpoch,
          'today': 3600,
          'week': 7200,
          'month': 7200,
          'total': 7200,
          'day': '2026-12-20',
        },
      ],
      'incoming': [
        {'id': 'ana', 'name': 'Ana', 'tag': '5555'},
      ],
      'outgoing': <Object?>[],
    };
    await tester.pumpWidget(
      MaterialApp(
        home: ChangeNotifierProvider(
          create: (_) =>
              FriendsViewModel(friendsRepository: friends, clock: () => now),
          child: const FriendsScreen(),
        ),
      ),
    );
    Future<void> settle() async {
      await readFilesUntil(tester, () async {
        await tester.pump(const Duration(milliseconds: 50));
        return !tester.binding.hasScheduledFrame;
      });
      await tester.pump();
    }

    await settle();
    expect(find.text('Study with friends'), findsWidgets);
    await tester.enterText(find.byType(TextField), 'Mia');
    await tester.tap(find.text('Start'));
    await settle();

    expect(find.text('You are Mia#4821'), findsOneWidget);
    expect(find.text('Leo#1234'), findsOneWidget);
    expect(find.text('Studying now'), findsOneWidget);
    expect(find.text('2 h'), findsOneWidget); // Leo, this week

    await tester.tap(find.text('Today'));
    await tester.pump();
    expect(find.text('1 h'), findsOneWidget);

    await tester.tap(find.text('Accept'));
    await settle();
    expect(server.accepted, ['ana']);
    expect(find.text('Ana is your friend now.'), findsOneWidget);
    // Let that message go.
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Add a friend'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.enterText(find.byType(TextField).last, 'Ben#0000');
    await tester.tap(find.text('Send request'));
    await settle();
    expect(server.requests.last, {'name': 'Ben', 'tag': '0000'});
    expect(
      find.text('No one has that name and number. Write it like Mia#4821.'),
      findsOneWidget,
    );
  });
}
