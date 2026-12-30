import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/database/notebook_data.dart';
import 'package:lockin_z/data/repositories/notebook_repository.dart';
import 'package:lockin_z/data/repositories/page_repository.dart';
import 'package:lockin_z/data/repositories/sticker_repository.dart';
import 'package:lockin_z/data/services/page_content_json.dart';
import 'package:lockin_z/domain/models/page_change.dart';
import 'package:lockin_z/domain/models/text_look.dart';
import 'package:lockin_z/domain/models/page_text.dart';
import 'package:lockin_z/domain/models/sticker.dart';
import 'package:uuid/uuid.dart';

import '../../helpers/images.dart';

void main() {
  test('styles are kept in notebooks, their files, copies, undo steps and '
      'stickers', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final pages = PageRepository(db);
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    final pageId = (await pages.getPages(notebook.id)).single.id;
    const look = TextLook(
      runs: [(start: 0, end: 1, look: LetterLook(marks: 1))],
      lines: [
        LineLook(),
        LineLook(marker: LineMarker.checkbox, isDone: true),
      ],
      side: TextSide.center,
      fill: 0xFFFFF176,
    );
    final text = PageText(
      id: const Uuid().v7(),
      pageId: pageId,
      content: 'Read\nWrite',
      fontSize: 12,
      color: 0xFF000000,
      x: 10,
      y: 10,
      width: 200,
      height: 60,
      look: look,
      addedAt: DateTime.utc(2026, 12, 28),
    );
    final change = PageChange(addedTexts: [text]);
    await pages.applyChange(change);
    Future<void> check(String pageId) async {
      final kept = (await pages.getTexts(pageId)).single;
      expect(kept.content, 'Read\nWrite');
      expect('${kept.look}', '$look');
    }

    await check(pageId);
    expect(
      '${pageChangeFromJson(pageChangeToJson(change)).addedTexts.single.look}',
      '$look',
    );

    final data = await NotebookData.read(
      db,
      await db.select(db.notebooks).getSingle(),
      withAudio: const {},
    );
    final copy = NotebookData.fromJson(
      data.toJson(),
      notebook.id,
    ).copy(newId: const Uuid().v7, title: 'Biology (2)');
    await copy.insert(db, withAudio: const {});
    await check((await pages.getPages(copy.notebook.id)).single.id);

    final stickers = StickerRepository(db, MemoryImageStore());
    await stickers.addSticker(
      width: 200,
      height: 60,
      texts: [StickerText.of(text)],
    );
    final sticker = (await stickers.stickers()).single;
    expect('${sticker.texts.single.look}', '$look');
  });
}
