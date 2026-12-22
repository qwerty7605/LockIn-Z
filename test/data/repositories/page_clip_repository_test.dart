import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/repositories/page_clip_repository.dart';
import 'package:lockin_z/domain/models/page_clip.dart';
import 'package:lockin_z/domain/models/sticker.dart';

void main() {
  test('keeps what was copied last, new until it is pasted', () {
    final clips = PageClipRepository();
    var changes = 0;
    clips.addListener(() => changes++);
    PageClip clip() => PageClip(
      content: Sticker(
        id: 'copy',
        width: 10,
        height: 10,
        createdAt: DateTime.utc(2026, 12, 23),
      ),
    );
    expect((clips.clip, clips.isNew), (null, false));

    final first = clip();
    clips.copy(first);
    expect((clips.clip, clips.isNew), (first, true));

    clips.pasted();
    expect((clips.clip, clips.isNew), (first, false));

    final second = clip();
    clips.copy(second);
    expect((clips.clip, clips.isNew), (second, true));

    clips.forget();
    expect((clips.clip, clips.isNew), (null, false));
    expect(changes, 4);
    clips
      ..pasted()
      ..forget();
    expect(changes, 4);
  });
}
