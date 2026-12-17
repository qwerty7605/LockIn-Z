import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/domain/models/page_image.dart';
import 'package:lockin_z/domain/models/sticker.dart';
import 'package:lockin_z/ui/editor/view_models/page_pictures.dart';
import 'package:lockin_z/ui/stickers/widgets/sticker_painter.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('draws turned pictures turned about their middle', () {
    final pictures = PagePictures((_) => Completer<ui.Image>().future);
    addTearDown(pictures.dispose);
    final painter = StickerPainter(
      sticker: Sticker(
        id: 'sticker',
        width: 40,
        height: 40,
        ink: const [],
        images: const [
          StickerImage(
            fileId: 'file',
            name: 'Star.png',
            format: ImageFormat.png,
            x: 0,
            y: 10,
            width: 40,
            height: 20,
            rotation: 0.5,
          ),
        ],
        createdAt: DateTime.utc(2026),
      ),
      ink: const [],
      pictures: pictures,
    );

    expect(
      (ui.Canvas canvas) => painter.paint(canvas, const ui.Size(40, 40)),
      paints
        // It fits exactly, so it isn't moved to the middle.
        ..translate(x: 0, y: 0)
        ..translate(x: 20, y: 20)
        ..rotate(angle: 0.5)
        ..rect(rect: const ui.Rect.fromLTWH(0, 10, 40, 20)),
    );
  });
}
