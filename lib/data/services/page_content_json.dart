import 'dart:convert';

import '../../domain/models/page_change.dart';
import '../../domain/models/page_image.dart';
import '../../domain/models/page_text.dart';
import '../../domain/models/stroke.dart';
import '../database/stroke_points_converter.dart';

// Strokes, images and text boxes in JSON, for saved undo steps and page
// designs. Strokes' `points` are in the database's format (see
// [StrokePointsConverter]), in base64.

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
  width: (json['width']! as num).toDouble(),
  points: _points.fromSql(base64.decode(json['points']! as String)),
  startedAt: DateTime.parse(json['startedAt']! as String).toUtc(),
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
      (side! as num).toDouble(),
  ];
  return PageImage(
    id: json['id']! as String,
    pageId: json['pageId']! as String,
    fileId: json['fileId']! as String,
    x: (json['x']! as num).toDouble(),
    y: (json['y']! as num).toDouble(),
    width: (json['width']! as num).toDouble(),
    height: (json['height']! as num).toDouble(),
    crop: ImageCrop(crop[0], crop[1], crop[2], crop[3]),
    rotation: (json['rotation']! as num).toDouble(),
    addedAt: DateTime.parse(json['addedAt']! as String).toUtc(),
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
  'addedAt': text.addedAt.toUtc().toIso8601String(),
};

PageText pageTextFromJson(Map<String, Object?> json) => PageText(
  id: json['id']! as String,
  pageId: json['pageId']! as String,
  content: json['content']! as String,
  font: json['font'] as String?,
  fontSize: (json['fontSize']! as num).toDouble(),
  color: json['color']! as int,
  x: (json['x']! as num).toDouble(),
  y: (json['y']! as num).toDouble(),
  width: (json['width']! as num).toDouble(),
  height: (json['height']! as num).toDouble(),
  rotation: (json['rotation']! as num).toDouble(),
  addedAt: DateTime.parse(json['addedAt']! as String).toUtc(),
);
