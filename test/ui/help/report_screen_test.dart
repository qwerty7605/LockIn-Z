import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/problem_repository.dart';
import 'package:lockin_z/routing/routes.dart';
import 'package:lockin_z/ui/help/widgets/report_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus_platform_interface/share_plus_platform_interface.dart';

import '../../helpers/app.dart';
import '../../helpers/database.dart';
import '../../helpers/files.dart';
import '../../helpers/images.dart';
import '../../helpers/photos.dart';
import '../../helpers/problems.dart';

/// Remembers what's shared, and says what the user did in the share sheet.
class _FakeShare extends SharePlatform {
  final shared = <ShareParams>[];
  ShareResultStatus result = ShareResultStatus.success;
  Object? error;

  @override
  Future<ShareResult> share(ShareParams params) async {
    if (error case final error?) throw error;
    shared.add(params);
    return ShareResult('', result);
  }
}

final _share = _FakeShare();

/// The report screen, in the whole app.
class _Report {
  _Report(this.tester, AppDatabase db, {String reportsTo = ''})
    : problems = someProblems(
        db,
        picker: picker,
        email: email,
        reportsTo: reportsTo,
      );

  final WidgetTester tester;
  static var picker = FakePhotoPicker();
  static var email = FakeEmailApp();
  final ProblemRepository problems;

  Future<void> open(AppDatabase db) async {
    // So tall that all of it shows at once.
    tester.view
      ..physicalSize = const Size(400, 1600)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await pumpApp(tester, db, problems: problems);
    await go(Routes.reportPath);
  }

  Future<void> go(String path) async {
    GoRouter.of(tester.element(find.byType(Scaffold).first)).go(path);
    await tester.pumpAndSettle();
  }

  Future<void> write(String words) async {
    await tester.enterText(find.byType(TextField), words);
    await tester.pumpAndSettle();
  }

  Future<void> tap(Finder what) async {
    await tester.ensureVisible(what);
    await tester.pumpAndSettle();
    await tester.tap(what);
    await tester.pumpAndSettle();
  }

  /// Picks [pictures], given as the bytes of files, and waits for them.
  Future<void> addPictures(List<List<int>> pictures) async {
    final folder = Directory.systemTemp.createTempSync('report_screen_test');
    addTearDown(() => folder.deleteSync(recursive: true));
    picker
      ..givesMore = true
      ..chosen = [
        for (final (i, bytes) in pictures.indexed)
          (File('${folder.path}/$i.jpg')..writeAsBytesSync(bytes)).path,
      ];
    final gone = picker.forgotten.length + pictures.length;
    await tap(find.text('Add a picture'));
    await readFilesUntil(tester, () async => picker.forgotten.length == gone);
    await tester.pumpAndSettle();
  }

  bool get canSend => canSendWith('Send');

  bool canSendWith(String button) => tester
      .widget<ButtonStyleButton>(
        find.ancestor(
          of: find.text(button),
          matching: find.bySubtype<ButtonStyleButton>(),
        ),
      )
      .enabled;

  /// What's shown of what's sent.
  String get shown =>
      tester.widget<SelectableText>(find.byType(SelectableText)).data!;
}

void _testReport(
  String description,
  Future<void> Function(WidgetTester tester, _Report report) body, {
  String reportsTo = '',
}) => testWidgetsWithDatabase(description, (tester, db) async {
  final report = _Report(tester, db, reportsTo: reportsTo);
  await report.open(db);
  await body(tester, report);
});

void main() {
  /// What the app put on the clipboard, in order.
  late List<String> copied;

  setUp(() {
    SharePlatform.instance = _share
      ..shared.clear()
      ..result = ShareResultStatus.success
      ..error = null;
    _Report.picker = FakePhotoPicker();
    _Report.email = FakeEmailApp();
    copied = [];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'Clipboard.setData') {
            copied.add((call.arguments as Map)['text'] as String);
          }
          return null;
        });
  });
  tearDown(
    () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null),
  );

  _testReport('what is shown is what is sent, and only on Send', (
    tester,
    report,
  ) async {
    expect(report.canSend, isFalse);
    await report.write('   ');
    expect(report.canSend, isFalse);
    await report.write('The page went white');
    expect(report.canSend, isTrue);

    expect(find.byType(SelectableText), findsNothing);
    await report.tap(find.text("See what's sent"));
    final shown = report.shown;
    expect(
      shown,
      startsWith('LockIn Z: a problem\n\nThe page went white\n\n---\n'),
    );
    expect(shown, contains('App: 1.0.0 (2001)'));
    expect(shown, contains('Device: Xiaomi 2412DPC0AG, Android 16'));
    expect(shown, contains('Screen: 400 x 1600, light, words at 100%'));
    expect(shown, contains('In the app: 0 notebooks, 0 pages'));
    expect(_share.shared, isEmpty);

    await report.tap(find.text('Send'));
    final sent = _share.shared.single;
    expect(sent.text, shown);
    expect(sent.files, isNull);
    expect(sent.subject, 'LockIn Z: a problem');
    // Their own words stay on the clipboard.
    expect(copied, isEmpty);
  });

  _testReport('the facts stay out if the user says so', (tester, report) async {
    await report.write('More pens');
    await report.tap(find.byType(Switch));
    await report.tap(find.text("See what's sent"));
    expect(report.shown, 'LockIn Z: a problem\n\nMore pens');
    await report.tap(find.text('Send'));
    expect(_share.shared.single.text, 'LockIn Z: a problem\n\nMore pens');
  });

  _testReport('an idea goes without facts, unless the user adds them', (
    tester,
    report,
  ) async {
    await report.tap(find.text('An idea'));
    expect(find.text("What's your idea?"), findsOneWidget);
    await report.write('More pens');
    await report.tap(find.text("See what's sent"));
    expect(report.shown, 'LockIn Z: an idea\n\nMore pens');

    // It's still an idea after a look at something else.
    await report.go(Routes.notebooks);
    await report.go(Routes.reportPath);
    await report.tap(find.byType(Switch));
    await report.tap(find.text('Send'));
    final sent = _share.shared.single;
    expect(sent.subject, 'LockIn Z: an idea');
    expect(sent.text, startsWith('LockIn Z: an idea\n\nMore pens\n\n---\n'));
    await report.tap(find.text('Yes'));

    await report.go(Routes.reportPath);
    expect(find.text("What's wrong?"), findsOneWidget);
    await report.tap(find.text('Something else'));
    await report.write('Thanks!');
    await report.tap(find.text('Send'));
    expect(_share.shared.last.text, 'LockIn Z: feedback\n\nThanks!');
  });

  _testReport('up to three pictures go along, without what they tell', (
    tester,
    report,
  ) async {
    final photo = photoWithDetails();
    await report.write('Look');
    expect(find.textContaining('The words are copied'), findsNothing);

    await report.addPictures([photo, photo]);
    expect(find.bySemanticsLabel('Picture 2'), findsOneWidget);
    expect(find.textContaining('The words are copied'), findsOneWidget);
    // Phones may give more than there's room for.
    await report.addPictures([photo, photo]);
    expect(find.bySemanticsLabel('Picture 3'), findsOneWidget);
    expect(find.bySemanticsLabel('Picture 4'), findsNothing);
    expect(find.text('Add a picture'), findsNothing);

    await report.tap(find.byTooltip('Leave out picture 2'));
    expect(find.bySemanticsLabel('Picture 3'), findsNothing);
    expect(find.text('Add a picture'), findsOneWidget);

    await report.tap(find.text('Send'));
    final sent = _share.shared.single;
    expect(sent.fileNameOverrides, ['Picture 1.jpg', 'Picture 2.jpg']);
    for (final file in sent.files!) {
      expect(file.mimeType, 'image/jpeg');
      final bytes = await tester.runAsync(file.readAsBytes);
      expect(latin1.decode(bytes!), isNot(contains('Secret Phone')));
    }
    // Messenger takes only the pictures, so the words can be pasted there.
    expect(copied, [sent.text]);
  });

  _testReport('files that are no pictures are left out, and it says so', (
    tester,
    report,
  ) async {
    await report.addPictures([
      utf8.encode('not a picture'),
      photoWithDetails(),
    ]);
    expect(find.bySemanticsLabel('Picture 1'), findsOneWidget);
    expect(find.bySemanticsLabel('Picture 2'), findsNothing);
    expect(find.text("A picture couldn't be read."), findsOneWidget);
  });

  _testReport('once sent it closes with thanks, and starts over', (
    tester,
    report,
  ) async {
    await report.write('It broke');
    // Not every phone says whether an app was picked.
    _share.result = ShareResultStatus.unavailable;
    await report.tap(find.text('Send'));
    expect(find.byType(ReportScreen), findsOneWidget);
    await report.tap(find.text('Yes'));
    expect(find.byType(ReportScreen), findsNothing);
    expect(find.text('Thanks for telling.'), findsOneWidget);

    await report.go(Routes.reportPath);
    expect(find.text('It broke'), findsNothing);
    expect(report.canSend, isFalse);
  });

  _testReport('it is still there if it was not sent, or is left for a while', (
    tester,
    report,
  ) async {
    await report.write('It broke');
    await report.addPictures([photoWithDetails()]);
    _share.result = ShareResultStatus.dismissed;
    await report.tap(find.text('Send'));
    expect(find.text('Did you send it?'), findsNothing);
    expect(find.text('It broke'), findsOneWidget);
    expect(report.canSend, isTrue);

    // They picked an app, but went back without sending it there.
    _share.result = ShareResultStatus.success;
    await report.tap(find.text('Send'));
    await report.tap(find.text('Not yet'));
    expect(find.text('It broke'), findsOneWidget);
    expect(find.bySemanticsLabel('Picture 1'), findsOneWidget);
    expect(find.text('Thanks for telling.'), findsNothing);

    _share.error = PlatformException(code: 'no_app');
    final onError = FlutterError.onError;
    FlutterError.onError = (_) {};
    await report.tap(find.text('Send'));
    FlutterError.onError = onError;
    expect(find.text("Couldn't share your feedback."), findsOneWidget);
    expect(report.canSend, isTrue);

    await report.go(Routes.notebooks);
    await report.go(Routes.reportPath);
    expect(find.text('It broke'), findsOneWidget);
    expect(find.bySemanticsLabel('Picture 1'), findsOneWidget);
  });

  group('with an address to email it to', () {
    const address = 'help@example.com';

    _testReport('the email app opens with all of it', reportsTo: address, (
      tester,
      report,
    ) async {
      expect(find.text('Send'), findsNothing);
      expect(find.textContaining('to $address.'), findsOneWidget);
      await report.write('The page went white');
      await report.addPictures([photoWithDetails(), photoWithDetails()]);
      await report.tap(find.text("See what's sent"));
      final shown = report.shown;
      expect(_Report.email.messages, isEmpty);

      await report.tap(find.text('Send by email'));
      final message = _Report.email.messages.single;
      expect(message.to, address);
      expect(message.subject, 'LockIn Z: a problem');
      expect(message.text, shown);
      expect(message.pictures.map((picture) => picture.$1), [
        'Picture 1.jpg',
        'Picture 2.jpg',
      ]);
      for (final (_, bytes) in message.pictures) {
        expect(latin1.decode(bytes), isNot(contains('Secret Phone')));
      }
      // Email takes the words too, so there's nothing to paste.
      expect(copied, isEmpty);
      expect(_share.shared, isEmpty);

      await report.tap(find.text('Yes'));
      expect(find.byType(ReportScreen), findsNothing);
      expect(find.text('Thanks for telling.'), findsOneWidget);
    });

    _testReport('it can go another way', reportsTo: address, (
      tester,
      report,
    ) async {
      await report.write('It broke');
      await report.tap(find.text('Send another way'));
      expect(_Report.email.messages, isEmpty);
      expect(_share.shared.single.text, contains('It broke'));
      // Whoever they pick there gets it, so the address stays out.
      expect(_share.shared.single.text, isNot(contains(address)));
    });

    _testReport('it says so when there is no email app', reportsTo: address, (
      tester,
      report,
    ) async {
      _Report.email.isThere = false;
      await report.write('It broke');
      await report.tap(find.text('Send by email'));
      expect(
        find.text('This phone has no email app. Send it another way instead.'),
        findsOneWidget,
      );
      expect(find.text('Did you send it?'), findsNothing);
      expect(find.text('It broke'), findsOneWidget);
      expect(report.canSendWith('Send another way'), isTrue);
    });
  });

  _testReport('it can be written at length, but not without end', (
    tester,
    report,
  ) async {
    await report.write('long ' * 1000);
    await report.tap(find.text('Send'));
    final words = _share.shared.single.text!.split('\n')[2];
    expect(words.length, 1999);
  });
}
