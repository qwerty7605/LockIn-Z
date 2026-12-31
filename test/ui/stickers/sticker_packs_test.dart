import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/ui/core/readable_color.dart';
import 'package:lockin_z/ui/stickers/sticker_packs.dart';

void main() {
  test('every ready-made sticker has a name, a size and something in it', () {
    final names = <String>{};
    final ids = <String>{};
    for (final pack in StickerPack.all) {
      expect(pack.stickers, isNotEmpty);
      for (final (:name, :sticker) in pack.stickers) {
        expect(names.add('${pack.name}/$name'), isTrue);
        expect(ids.add(sticker.id), isTrue);
        expect(sticker.width, greaterThan(0));
        expect(sticker.height, greaterThan(0));
        expect(sticker.ink.isNotEmpty || sticker.texts.isNotEmpty, isTrue);
        for (final ink in sticker.ink) {
          expect(ink.points.length, greaterThanOrEqualTo(2));
          for (final point in ink.points) {
            expect(point.x, inInclusiveRange(-1, sticker.width + 1));
            expect(point.y, inInclusiveRange(-1, sticker.height + 1));
          }
        }
      }
    }
  });

  test('the words of a label read on paper of any color', () {
    final labels = StickerPack.all.first;
    expect(labels.name, 'Labels');
    for (final (:name, :sticker) in labels.stickers) {
      // On a box that hides what's behind it, and under nothing.
      final words = sticker.texts.single;
      final box = Color(words.look!.fill!);
      expect(box.a, 1, reason: name);
      expect(contrastOf(Color(words.color), box), greaterThan(7), reason: name);
      expect(sticker.ink, isEmpty, reason: name);
    }
  });
}
