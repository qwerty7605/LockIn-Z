import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/domain/models/stroke.dart';
import 'package:lockin_z/ui/editor/view_models/page_ink.dart';

final _recordedAt = DateTime.utc(2026, 12, 16, 9);

/// [seconds] after the recording started.
DateTime _at(int seconds) => _recordedAt.add(Duration(seconds: seconds));

Stroke _stroke(String id, int seconds) => Stroke(
  id: id,
  pageId: 'page',
  tool: StrokeTool.pen,
  color: 0xFF000000,
  width: 2,
  points: const [StrokePoint(x: 1, y: 2), StrokePoint(x: 3, y: 4)],
  startedAt: _at(seconds),
);

void main() {
  late PageInk page;

  setUp(() {
    // Written before, twice during and after a 90-second recording.
    page = PageInk('page', [
      _stroke('before', -30),
      _stroke('early', 10),
      _stroke('late', 60),
      _stroke('after', 120),
    ]);
  });

  tearDown(() => page.dispose());

  test('fades the ink a recording hasn’t reached', () {
    page.fadeUnplayed(_at(0), _at(90));
    expect(page.fade.value, (from: _at(10), to: _at(90)));

    page.fadeUnplayed(_at(10), _at(90));
    expect(page.fade.value, (from: _at(60), to: _at(90)));

    // Ink written after the recording isn't its to fade.
    page.fadeUnplayed(_at(75), _at(90));
    expect(page.fade.value, isNull);
  });

  test('changes the fade only as playback passes ink', () {
    var changes = 0;
    page.fade.addListener(() => changes++);

    for (var second = 0; second < 10; second++) {
      page.fadeUnplayed(_at(second), _at(90));
    }

    expect(changes, 1);
  });
}
