import 'page_item.dart';
import 'page_link.dart';
import 'page_table.dart';
import 'text_look.dart';

/// Typed text on a page, such as handwriting turned into text. It lies
/// over the images and under the ink.
class PageText implements PageItem {
  const PageText({
    required this.id,
    required this.pageId,
    required this.content,
    this.font,
    required this.fontSize,
    required this.color,
    required this.x,
    required this.y,
    required this.width,
    required this.height,
    this.rotation = 0,
    this.link,
    this.table,
    this.look,
    required this.addedAt,
  });

  final String id;
  final String pageId;
  final String content;

  /// The key of the font it's in, or null for the app's own font.
  final String? font;

  /// In page points.
  final double fontSize;

  /// 32-bit ARGB.
  final int color;

  @override
  final double x;
  @override
  final double y;

  /// How wide its lines may get before they wrap.
  @override
  final double width;

  /// How high its lines are together.
  @override
  final double height;
  @override
  final double rotation;

  /// Where a tap on it goes; null for text that's no link.
  final PageLink? link;

  /// How it looks as a table, if it is one.
  final PageTable? table;

  /// How its letters and lines look, and the box around it; null if all of
  /// it is plain.
  final TextLook? look;

  /// Whether it's a sticky note, of which only a sign shows on the page.
  bool get isNote => look?.isNote ?? false;

  /// When it was put on the page. Text added later lies on top.
  final DateTime addedAt;

  PageText copyWith({
    String? content,
    String? Function()? font,
    double? fontSize,
    int? color,
    double? x,
    double? y,
    double? width,
    double? height,
    double? rotation,
    PageLink? Function()? link,
    PageTable? table,
    TextLook? Function()? look,
  }) => PageText(
    id: id,
    pageId: pageId,
    content: content ?? this.content,
    font: font == null ? this.font : font(),
    fontSize: fontSize ?? this.fontSize,
    color: color ?? this.color,
    x: x ?? this.x,
    y: y ?? this.y,
    width: width ?? this.width,
    height: height ?? this.height,
    rotation: rotation ?? this.rotation,
    link: link == null ? this.link : link(),
    table: table ?? this.table,
    look: look == null ? this.look : look(),
    addedAt: addedAt,
  );
}
