import 'dart:convert';

import '../../domain/models/outside_text.dart';
import '../../domain/models/outside_values.dart';
import '../../domain/models/page_change.dart';
import '../../domain/models/page_image.dart';
import '../../domain/models/page_link.dart';
import '../../domain/models/page_table.dart';
import '../../domain/models/text_look.dart';
import '../../domain/models/page_text.dart';
import '../../domain/models/stroke.dart';
import '../database/stroke_points_converter.dart';

// Strokes, images and text boxes in JSON, for saved undo steps and page
// designs. Strokes' `points` are in the database's format (see
// [StrokePointsConverter]), in base64. Designs come in backups too, so
// what's read is brought within what the app can show.

const _points = StrokePointsConverter();

Map<String, Object?> pageChangeToJson(PageChange change) => {
  if (change.addedStrokes.isNotEmpty)
    'addedStrokes': change.addedStrokes.map(strokeToJson).toList(),
  if (change.removedStrokes.isNotEmpty)
    'removedStrokes': change.removedStrokes.map(strokeToJson).toList(),
  if (change.addedImages.isNotEmpty)
    'addedImages': change.addedImages.map(pageImageToJson).toList(),
  if (change.removedImages.isNotEmpty)
    'removedImages': change.removedImages.map(pageImageToJson).toList(),
  if (change.addedTexts.isNotEmpty)
    'addedTexts': change.addedTexts.map(pageTextToJson).toList(),
  if (change.removedTexts.isNotEmpty)
    'removedTexts': change.removedTexts.map(pageTextToJson).toList(),
};

List<PageChange> pageChangesFromJson(Object? json) => [
  for (final change in json! as List<Object?>)
    pageChangeFromJson(change! as Map<String, Object?>),
];

PageChange pageChangeFromJson(Map<String, Object?> json) {
  List<T> list<T>(String key, T Function(Map<String, Object?>) read) => [
    for (final item in (json[key] as List<Object?>?) ?? const [])
      read(item! as Map<String, Object?>),
  ];
  return PageChange(
    addedStrokes: list('addedStrokes', strokeFromJson),
    removedStrokes: list('removedStrokes', strokeFromJson),
    addedImages: list('addedImages', pageImageFromJson),
    removedImages: list('removedImages', pageImageFromJson),
    addedTexts: list('addedTexts', pageTextFromJson),
    removedTexts: list('removedTexts', pageTextFromJson),
  );
}

Map<String, Object?> strokeToJson(Stroke stroke) => {
  'id': stroke.id,
  'pageId': stroke.pageId,
  'tool': stroke.tool.name,
  'color': stroke.color,
  'width': stroke.width,
  'points': base64.encode(_points.toSql(stroke.points)),
  'startedAt': stroke.startedAt.toUtc().toIso8601String(),
  'pattern': ?stroke.pattern,
  if (stroke.roundEnds > 0) 'roundEnds': stroke.roundEnds,
};

Stroke strokeFromJson(Map<String, Object?> json) => Stroke(
  id: json['id']! as String,
  pageId: json['pageId']! as String,
  tool: StrokeTool.values.byName(json['tool']! as String),
  color: json['color']! as int,
  width: safeSize((json['width']! as num).toDouble(), thickestInk),
  points: _points.fromSql(base64.decode(json['points']! as String)),
  startedAt: _time(json['startedAt']),
  pattern: json['pattern'] as String?,
  roundEnds: (json['roundEnds'] as num?)?.toDouble() ?? 0,
);

Map<String, Object?> pageImageToJson(PageImage image) => {
  'id': image.id,
  'pageId': image.pageId,
  'fileId': image.fileId,
  'x': image.x,
  'y': image.y,
  'width': image.width,
  'height': image.height,
  'crop': [
    image.crop.left,
    image.crop.top,
    image.crop.right,
    image.crop.bottom,
  ],
  'rotation': image.rotation,
  'addedAt': image.addedAt.toUtc().toIso8601String(),
};

PageImage pageImageFromJson(Map<String, Object?> json) {
  final crop = [
    for (final side in json['crop']! as List<Object?>)
      (side! as num).toDouble().clamp(0.0, 1.0),
  ];
  if (!(crop[0] < crop[2] && crop[1] < crop[3])) {
    throw const FormatException('The crop shows nothing');
  }
  return PageImage(
    id: json['id']! as String,
    pageId: json['pageId']! as String,
    fileId: json['fileId']! as String,
    x: _place(json['x']),
    y: _place(json['y']),
    width: _size(json['width']),
    height: _size(json['height']),
    crop: ImageCrop(crop[0], crop[1], crop[2], crop[3]),
    rotation: _place(json['rotation']),
    addedAt: _time(json['addedAt']),
  );
}

Map<String, Object?> pageTextToJson(PageText text) => {
  'id': text.id,
  'pageId': text.pageId,
  'content': text.content,
  'font': ?text.font,
  'fontSize': text.fontSize,
  'color': text.color,
  'x': text.x,
  'y': text.y,
  'width': text.width,
  'height': text.height,
  'rotation': text.rotation,
  'link': ?text.link?.toString(),
  'table': ?text.table?.toString(),
  'look': ?text.look?.toString(),
  'addedAt': text.addedAt.toUtc().toIso8601String(),
};

PageText pageTextFromJson(Map<String, Object?> json) => PageText(
  id: json['id']! as String,
  pageId: json['pageId']! as String,
  content: breakable(json['content']! as String),
  font: json['font'] as String?,
  fontSize: safeSize((json['fontSize']! as num).toDouble(), thickestInk),
  color: json['color']! as int,
  x: _place(json['x']),
  y: _place(json['y']),
  width: _size(json['width']),
  height: _size(json['height']),
  rotation: _place(json['rotation']),
  link: PageLink.parse(json['link'] as String?),
  table: PageTable.parse(json['table'] as String?),
  look: TextLook.parse(json['look'] as String?),
  addedAt: _time(json['addedAt']),
);

double _place(Object? value) => safePlace((value! as num).toDouble());

double _size(Object? value) => safeSize((value! as num).toDouble());

DateTime _time(Object? value) =>
    safeTime(DateTime.parse(value! as String).toUtc());
