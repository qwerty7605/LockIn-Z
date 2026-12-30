import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/repositories/page_clip_repository.dart';
import 'package:lockin_z/domain/models/outside_text.dart';
import 'package:lockin_z/domain/models/page_clip.dart';
import 'package:lockin_z/domain/models/sticker.dart';

import '../../helpers/images.dart';

void main() {
  final copiedAt = DateTime.utc(2026, 12, 23, 8);

  PageClip clip() => PageClip(
    content: Sticker(id: 'copy', width: 10, height: 10, createdAt: copiedAt),
  );

  test(
    'knows whether it or something in another app was copied last',
    () async {
      final phone = FakePhoneClipboard();
      final clips = PageClipRepository(phoneClipboard: phone);
      expect(await clips.isNewest(), isFalse);

      clips.copy(clip());
      phone.copied = copiedAt.subtract(const Duration(minutes: 1));
      expect(await clips.isNewest(), isTrue);
      phone.copied = copiedAt.add(const Duration(minutes: 1));
      expect(await clips.isNewest(), isFalse);
      // Nothing to paste there, or the phone doesn't say.
      phone.copied = null;
      expect(await clips.isNewest(), isTrue);
    },
  );

  test("reads the text on the phone's clipboard", () async {
    final phone = FakePhoneClipboard();
    final clips = PageClipRepository(phoneClipboard: phone);
    expect(await clips.phoneText(), (text: '', cut: false));

    phone.text = '\r\nMitosis:\r\n  prophase  \r\n';
    expect(await clips.phoneText(), (text: 'Mitosis:\n  prophase', cut: false));

    phone.text = 'cell ' * maxOutsideText;
    final (:text, :cut) = await clips.phoneText();
    expect(cut, isTrue);
    expect(text.length, lessThanOrEqualTo(maxOutsideText + 1));
    expect(text, endsWith('cell…'));
  });

  test('keeps what was copied last, new until it is pasted', () {
    final clips = PageClipRepository();
    var changes = 0;
    clips.addListener(() => changes++);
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
