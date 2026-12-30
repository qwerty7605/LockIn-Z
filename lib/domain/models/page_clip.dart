import 'dart:typed_data';

import 'sticker.dart';

/// What was copied from a page: ink, pictures and text, to paste on a page
/// of any notebook.
class PageClip {
  const PageClip({required this.content, this.pictures = const {}});

  /// What was copied, put together as a sticker is.
  final Sticker content;

  /// The files of its pictures, by [StickerImage.fileId], so they can be
  /// pasted even if the notebook they came from is deleted meanwhile.
  final Map<String, Uint8List> pictures;

  DateTime get copiedAt => content.createdAt;
}
