import 'package:file_selector_platform_interface/file_selector_platform_interface.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/services/android_file_picker.dart';

class _Others extends FileSelectorPlatform {
  @override
  Future<String?> getDirectoryPathWithOptions(
    FileDialogOptions options,
  ) async => '/storage/Documents';
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('lockin_z/picked_files');
  final calls = <MethodCall>[];

  /// Answers picks with [copies], as MainActivity.kt would.
  void answer(List<Object?>? copies) {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          calls.add(call);
          return copies;
        });
  }

  setUp(calls.clear);
  tearDown(
    () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null),
  );

  test('gives the copy of the picked file, named as it was', () async {
    answer([
      {'path': '/cache/picked/0/Lecture 3.pdf', 'name': 'Lecture 3.pdf'},
    ]);
    final file = await AndroidFilePicker(_Others()).openFile(
      acceptedTypeGroups: const [
        XTypeGroup(
          label: 'PDF',
          extensions: ['pdf'],
          mimeTypes: ['application/pdf'],
        ),
      ],
    );

    expect(file!.path, '/cache/picked/0/Lecture 3.pdf');
    expect(file.name, 'Lecture 3.pdf');
    expect(calls.single.method, 'pick');
    expect(calls.single.arguments, {
      'mimeTypes': ['application/pdf'],
      'extensions': ['pdf'],
      'multiple': false,
    });
  });

  test('asks for any file when no types are given', () async {
    answer([]);
    expect(await AndroidFilePicker(_Others()).openFile(), isNull);
    expect(calls.single.arguments, {
      'mimeTypes': <String>[],
      'extensions': <String>[],
      'multiple': false,
    });
  });

  test('picks many files of several types', () async {
    answer([
      {'path': '/cache/picked/0/a.png', 'name': 'a.png'},
      {'path': '/cache/picked/1/b.jpg', 'name': 'b.jpg'},
    ]);
    final files = await AndroidFilePicker(_Others()).openFiles(
      acceptedTypeGroups: const [
        XTypeGroup(mimeTypes: ['image/*']),
        XTypeGroup(extensions: ['lockinz']),
      ],
    );

    expect(
      [for (final file in files) file.path],
      ['/cache/picked/0/a.png', '/cache/picked/1/b.jpg'],
    );
    expect(calls.single.arguments, {
      'mimeTypes': ['image/*'],
      'extensions': ['lockinz'],
      'multiple': true,
    });
  });

  test('gives nothing when the user cancels', () async {
    answer(null);
    expect(await AndroidFilePicker(_Others()).openFiles(), isEmpty);
  });

  test('leaves picking a folder to the package', () async {
    expect(
      await AndroidFilePicker(_Others())
          .getDirectoryPathWithOptions(const FileDialogOptions()),
      '/storage/Documents',
    );
  });
}
