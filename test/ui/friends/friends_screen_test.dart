import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/database/app_database.dart';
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
  // A blinking cursor never holds still.
  setUp(() => EditableText.debugDeterministicCursor = true);
  tearDown(() => EditableText.debugDeterministicCursor = false);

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
          'subject': 'Biology',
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
    Future<void> settle() => _settle(tester);

    await settle();
    expect(find.text('Study with friends'), findsWidgets);
    await tester.enterText(_field('Your name'), 'Mia');
    await tester.enterText(_field('Your code'), 'ph1');
    await _start(tester);

    // Everyone by name. A code is only for adding someone, and to see who
    // a request is from.
    expect(find.text('Mia (you)'), findsOneWidget);
    expect(find.text('Friends add you with Mia#PH1'), findsOneWidget);
    expect(find.text('Leo'), findsOneWidget);
    expect(find.textContaining('1234'), findsNothing);
    expect(find.text('Ana'), findsOneWidget);
    expect(find.text('#5555'), findsOneWidget);
    expect(find.text('Studying Biology now'), findsOneWidget);
    expect(find.text('2 h'), findsOneWidget); // Leo, this week

    // All times end in one line, also the user's own, without a menu.
    expect(
      tester.getRect(find.text('0 min')).right,
      tester.getRect(find.text('2 h')).right,
    );

    // The user can keep what they study to themselves.
    await tester.tap(find.byTooltip('More options'));
    await settle();
    await tester.tap(find.text('Show what I study'));
    await settle();
    expect(await SettingsRepository(db).shareSubject(), isFalse);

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
    await settle();
    await tester.enterText(_field("Friend's name"), 'Ben');
    await tester.enterText(_field("Friend's code"), '0000');
    await tester.tap(find.text('Send request'));
    await settle();
    expect(server.requests.last, {'name': 'Ben', 'tag': '0000'});
    expect(
      find.text('No one has that name and code. Check both with your friend.'),
      findsOneWidget,
    );

    // It's still there to correct, also with what Ben copied in his app.
    await tester.enterText(_field("Friend's name"), 'Ben#ph2 ');
    await settle();
    await tester.tap(find.text('Send request'));
    await settle();
    expect(server.requests.last, {'name': 'Ben', 'tag': 'PH2'});
    expect(find.byType(AlertDialog), findsNothing);
    expect(
      find.text('Request sent. They see it when they open Study with friends.'),
      findsOneWidget,
    );
  });

  testWidgetsWithDatabase('a code somebody has with that name is refused, '
      'with room to pick another', (tester, db) async {
    final server = FakeFriendsServer()..taken.addAll(['mia#PH1', 'mia#CATS']);
    const taken = 'Someone already has that name and code. Try another code.';
    await _open(tester, db, server);

    // Without a name, nothing's sent.
    await _start(tester);
    expect(find.text('A name is 1 to 24 letters, without #.'), findsOneWidget);
    await tester.enterText(_field('Your name'), 'Mia');
    await tester.enterText(_field('Your code'), 'p1');
    await _start(tester);
    expect(
      find.text('A code is 3 to 5 letters or numbers, like PH1.'),
      findsOneWidget,
    );
    expect(server.paths, isEmpty);

    await tester.enterText(_field('Your code'), 'PH1');
    await _start(tester);
    expect(find.text(taken), findsOneWidget);
    expect(find.text('Start'), findsOneWidget);

    await tester.enterText(_field('Your code'), '');
    await _start(tester);
    expect(find.text('Friends add you with Mia#4821'), findsOneWidget);

    // The same when changing it.
    await tester.tap(find.text('Pick my own code'));
    await _settle(tester);
    expect(_typed(tester, 'Name'), 'Mia');
    // Ready to type another in its place.
    final code = tester.widget<TextField>(_field('Code'));
    expect(code.focusNode!.hasFocus, isTrue);
    expect(code.controller!.selection.textInside('4821'), '4821');
    await tester.enterText(_field('Code'), 'cats');
    await tester.tap(find.text('Change'));
    await _settle(tester);
    expect(find.text(taken), findsOneWidget);
    expect(_typed(tester, 'Code'), 'CATS');
    await tester.enterText(_field('Code'), 'dogs');
    await tester.tap(find.text('Change'));
    await _settle(tester);
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.text('Friends add you with Mia#DOGS'), findsOneWidget);

    // From here on it's in the menu.
    expect(find.text('Pick my own code'), findsNothing);
    await tester.tap(find.byTooltip('More options'));
    await _settle(tester);
    await tester.tap(find.text('Change my name or code'));
    await _settle(tester);
    await tester.enterText(_field('Name'), 'Mia Rose');
    await tester.tap(find.text('Change'));
    await _settle(tester);
    expect(find.text('Friends add you with Mia Rose#DOGS'), findsOneWidget);
  });

  testWidgetsWithDatabase('says so when the server only gives numbers', (
    tester,
    db,
  ) async {
    final server = FakeFriendsServer()..ignoresCodes = true;
    await _open(tester, db, server);
    await tester.enterText(_field('Your name'), 'Mia');
    await tester.enterText(_field('Your code'), 'PH1');
    await _start(tester);

    expect(find.text('Friends add you with Mia#4821'), findsOneWidget);
    final sorry = find.text(
      "Picking your own code doesn't work yet. For now, friends add you with "
      'Mia#4821.',
    );
    expect(sorry, findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(sorry, findsNothing);

    await tester.tap(find.text('Pick my own code'));
    await _settle(tester);
    await tester.enterText(_field('Code'), 'PH1');
    await tester.tap(find.text('Change'));
    await _settle(tester);
    expect(find.byType(AlertDialog), findsNothing);
    expect(sorry, findsOneWidget);
  });

  testWidgetsWithDatabase('asks before a friend is removed', (
    tester,
    db,
  ) async {
    final server = FakeFriendsServer()
      ..overview = {
        'friends': [
          {'id': 'leo', 'name': 'Leo', 'tag': 'PH1'},
        ],
        'incoming': <Object?>[],
        'outgoing': <Object?>[],
      };
    await _open(tester, db, server);
    await tester.enterText(_field('Your name'), 'Mia');
    await _start(tester);
    for (final answer in ['Cancel', 'Remove']) {
      expect(server.removed, isEmpty);
      await tester.tap(find.byTooltip('Options for Leo'));
      await _settle(tester);
      await tester.tap(find.text('Remove friend'));
      await _settle(tester);
      expect(find.text('Remove Leo?'), findsOneWidget);
      await tester.tap(find.text(answer));
      await _settle(tester);
    }
    expect(server.removed, ['leo']);
  });

  testWidgetsWithDatabase('shows the codes of friends with the same name', (
    tester,
    db,
  ) async {
    Map<String, Object?> friend(String name, String tag) => {
      'id': tag,
      'name': name,
      'tag': tag,
    };
    final server = FakeFriendsServer()
      ..overview = {
        'friends': [
          friend('Leo', 'PH1'),
          friend('LEO', 'PH2'),
          friend('Mia', 'PH3'),
          friend('Ana', 'PH4'),
        ],
        'incoming': <Object?>[],
        'outgoing': <Object?>[],
      };
    await _open(tester, db, server);
    await tester.enterText(_field('Your name'), 'Mia');
    await _start(tester);

    for (final name in ['Leo  #PH1', 'LEO  #PH2', 'Ana', 'Mia (you)']) {
      expect(find.text(name), findsOneWidget, reason: name);
    }
    // At the top, and a friend with the user's own name.
    expect(find.text('Mia'), findsNWidgets(2));
  });

  testWidgetsWithDatabase('shows changes as they happen, and closes the live '
      'connection while the app is away', (tester, db) async {
    final now = DateTime(2026, 12, 20, 15);
    Map<String, Object?> leo({DateTime? studyingUntil}) => {
      'id': 'leo',
      'name': 'Leo',
      'tag': '1234',
      'studyingUntil': studyingUntil?.millisecondsSinceEpoch,
      'today': 3600,
      'week': 7200,
      'month': 7200,
      'total': 7200,
      'day': '2026-12-20',
    };
    final server = FakeFriendsServer()
      ..overview = {
        'friends': [leo()],
        'incoming': <Object?>[],
        'outgoing': <Object?>[],
      };
    final friends = FriendsRepository(
      SettingsRepository(db),
      server.api(),
      clock: () => now,
    );
    addTearDown(friends.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: ChangeNotifierProvider(
          create: (_) =>
              FriendsViewModel(friendsRepository: friends, clock: () => now),
          child: const FriendsScreen(),
        ),
      ),
    );
    await _settle(tester);
    await tester.enterText(_field('Your name'), 'Mia');
    await _start(tester);
    expect(find.text('Leo'), findsOneWidget);
    expect(find.text('Studying now'), findsNothing);
    expect(server.sockets, hasLength(1));

    // Leo starts studying, and it shows without refreshing.
    server.push({
      'type': 'study',
      'study': leo(studyingUntil: now.add(const Duration(minutes: 25))),
    });
    await _settle(tester);
    expect(find.text('Studying now'), findsOneWidget);

    // Away from the app, the connection closes, and opens again on return.
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await _settle(tester);
    expect(server.sockets, isEmpty);
    for (final state in [
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await _settle(tester);
    expect(server.sockets, hasLength(1));
    expect(find.text('Studying now'), findsOneWidget);
  });
}

/// Opens the screen for someone who hasn't joined yet.
Future<void> _open(
  WidgetTester tester,
  AppDatabase db,
  FakeFriendsServer server,
) async {
  final friends = FriendsRepository(SettingsRepository(db), server.api());
  addTearDown(friends.dispose);
  await tester.pumpWidget(
    MaterialApp(
      home: ChangeNotifierProvider(
        create: (_) => FriendsViewModel(friendsRepository: friends),
        child: const FriendsScreen(),
      ),
    ),
  );
  await _settle(tester);
}

/// Joins with what's typed.
Future<void> _start(WidgetTester tester) async {
  await tester.ensureVisible(find.text('Start'));
  await tester.tap(find.text('Start'));
  await _settle(tester);
}

/// The field labeled [label].
Finder _field(String label) => find.byWidgetPredicate(
  (widget) => widget is TextField && widget.decoration?.labelText == label,
);

/// What's in the field labeled [label].
String _typed(WidgetTester tester, String label) =>
    tester.widget<TextField>(_field(label)).controller!.text;

/// Pumps until nothing more changes, letting the database work in between.
Future<void> _settle(WidgetTester tester) async {
  await readFilesUntil(tester, () async {
    // Long steps, or a tap's ripple alone takes seconds.
    await tester.pump(const Duration(milliseconds: 250));
    return !tester.binding.hasScheduledFrame;
  });
  await tester.pump();
}
