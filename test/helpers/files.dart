import 'package:file_selector_platform_interface/file_selector_platform_interface.dart';
import 'package:flutter_test/flutter_test.dart';

/// Stands in for the system's file picker, which tests can't open.
class FakeFileSelector extends FileSelectorPlatform {
  FakeFileSelector(this.files);

  /// What the user picks; empty when they cancel.
  final List<XFile> files;

  List<XTypeGroup>? acceptedTypeGroups;

  @override
  Future<XFile?> openFile({
    List<XTypeGroup>? acceptedTypeGroups,
    String? initialDirectory,
    String? confirmButtonText,
  }) async {
    this.acceptedTypeGroups = acceptedTypeGroups;
    return files.firstOrNull;
  }

  @override
  Future<List<XFile>> openFiles({
    List<XTypeGroup>? acceptedTypeGroups,
    String? initialDirectory,
    String? confirmButtonText,
  }) async {
    this.acceptedTypeGroups = acceptedTypeGroups;
    return files;
  }
}

/// Makes the file picker give [files], until the test ends.
FakeFileSelector pickFiles(List<XFile> files) {
  final previous = FileSelectorPlatform.instance;
  addTearDown(() => FileSelectorPlatform.instance = previous);
  return FileSelectorPlatform.instance = FakeFileSelector(files);
}

/// Lets real file reading, which the test clock doesn't run, finish.
Future<void> readFiles(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 5)),
    );
    await tester.pump();
  }
}

/// Lets files be read until [done] says so, for up to [timeout] of real
/// time, since slow computers take longer.
Future<void> readFilesUntil(
  WidgetTester tester,
  Future<bool> Function() done, {
  Duration timeout = const Duration(seconds: 10),
}) async {
  final stopwatch = Stopwatch()..start();
  while (!await done() && stopwatch.elapsed < timeout) {
    await readFiles(tester);
  }
}

/// Pumps frames, letting files be read in between, until nothing more is
/// drawing, for up to [timeout] of real time. Unlike pumpAndSettle, it
/// gives slow file reads, such as a picture loading, real time to finish.
Future<void> settleWithFiles(
  WidgetTester tester, {
  Duration timeout = const Duration(seconds: 10),
}) async {
  final stopwatch = Stopwatch()..start();
  do {
    await readFiles(tester);
    await tester.pump(const Duration(milliseconds: 100));
  } while (tester.binding.hasScheduledFrame && stopwatch.elapsed < timeout);
}

/// What [action] gives, letting the app go on meanwhile. The database takes
/// one thing at a time, so what's asked for while the app saves would wait
/// forever otherwise.
Future<T> whileAppRuns<T>(
  WidgetTester tester,
  Future<T> Function() action,
) async {
  var isDone = false;
  final result = action().whenComplete(() => isDone = true);
  await readFilesUntil(tester, () async {
    // The app's pauses end only as the test clock goes on.
    await tester.pump(const Duration(milliseconds: 100));
    return isDone;
  });
  return result;
}
