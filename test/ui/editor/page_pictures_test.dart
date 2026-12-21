import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/ui/editor/view_models/page_pictures.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  var now = Duration.zero;
  late Map<String, int> loads;
  late List<ui.Image> made;

  setUp(() {
    now = Duration.zero;
    loads = {};
    made = [];
  });

  /// Decodes every file as a 4 by 4 picture, 64 bytes.
  Future<ui.Image> load(String fileId) async {
    loads[fileId] = (loads[fileId] ?? 0) + 1;
    if (fileId == 'broken') throw const FormatException('Not an image');
    final recorder = ui.PictureRecorder();
    ui.Canvas(recorder).drawColor(const ui.Color(0xFF000000), ui.BlendMode.src);
    final picture = recorder.endRecording();
    final image = picture.toImageSync(4, 4);
    picture.dispose();
    made.add(image);
    return image;
  }

  PagePictures newPictures({int maxBytes = 1 << 20, List<Object>? errors}) {
    final pictures = PagePictures(
      load,
      maxBytes: maxBytes,
      onError: (error, _) => errors?.add(error),
      clock: () => now,
    );
    addTearDown(pictures.dispose);
    return pictures;
  }

  /// Lets loads started so far finish.
  Future<void> settle() => Future<void>.delayed(Duration.zero);

  test('decodes each file once and says when it is ready', () async {
    final pictures = newPictures();
    var told = 0;
    pictures.addListener(() => told++);

    expect(pictures['a'], isNull);
    expect(pictures['a'], isNull);
    await settle();

    expect(pictures['a'], isNotNull);
    expect(loads, {'a': 1});
    expect(told, 1);
  });

  test("remembers files that can't be read", () async {
    final errors = <Object>[];
    final pictures = newPictures(errors: errors);

    expect(pictures['broken'], isNull);
    await settle();

    expect(pictures['broken'], isNull);
    expect(pictures.failed('broken'), isTrue);
    expect(loads, {'broken': 1});
    expect(errors.single, isA<FormatException>());
  });

  test(
    'lets go of pictures not drawn for a while once over the limit',
    () async {
      final pictures = newPictures(maxBytes: 100);
      pictures['a'];
      await settle();

      now += const Duration(seconds: 3);
      pictures['b'];
      await settle();

      expect(made.first.debugDisposed, isTrue);
      expect(pictures['b'], isNotNull);
      expect(pictures['a'], isNull);
      await settle();
      expect(loads, {'a': 2, 'b': 1});
    },
  );

  test('keeps pictures drawn lately, even over the limit', () async {
    final pictures = newPictures(maxBytes: 100);
    pictures['a'];
    await settle();

    now += const Duration(milliseconds: 500);
    pictures['b'];
    await settle();

    expect(pictures['a'], isNotNull);
    expect(pictures['b'], isNotNull);
    expect(loads, {'a': 1, 'b': 1});
  });

  test('lets go of every picture when the editor closes', () async {
    final pictures = PagePictures(load, clock: () => now);
    pictures['a'];
    await settle();

    pictures.dispose();

    expect(made.single.debugDisposed, isTrue);
  });
}
