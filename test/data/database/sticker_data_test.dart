import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/database/sticker_data.dart';

void main() {
  final time = DateTime.utc(2026, 12, 18);
  final sticker = StickerRow(
    id: '0193b3c0-0000-7000-8000-000000000001',
    width: 120,
    height: 30,
    createdAt: time,
    updatedAt: time,
  );

  test('keeps the text of stickers', () {
    final data = StickerData(
      stickers: [sticker],
      texts: [
        StickerTextRow(
          id: '0193b3c0-0000-7000-8000-000000000002',
          stickerId: sticker.id,
          position: 0,
          content: 'Ribosome',
          font: 'google:Lora',
          fontSize: 18,
          color: 0xFF1B1B1F,
          x: 0,
          y: 4,
          width: 120,
          height: 23.4,
          rotation: 0.5,
        ),
      ],
    );

    final read = StickerData.fromJson(data.toJson());

    expect(read.texts.single, data.texts.single);
  });

  test('reads stickers saved before they could hold text', () {
    final old = const StickerData().toJson();
    final json = jsonDecode(utf8.decode(old)) as Map<String, Object?>;
    json['stickers'] = [
      {
        'id': sticker.id,
        'width': 120,
        'height': 30,
        'createdAt': time.toIso8601String(),
        'updatedAt': time.toIso8601String(),
        'strokes': <Object?>[],
        'images': <Object?>[],
      },
    ];

    final read = StickerData.fromJson(utf8.encode(jsonEncode(json)));

    expect(read.stickers.single.id, sticker.id);
    expect(read.texts, isEmpty);
  });
}
