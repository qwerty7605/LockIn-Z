import 'dart:math' as math;

import 'notebook_page.dart';
import 'outside_text.dart';
import 'stroke.dart';

// Files from elsewhere can hold any value, also ones made to do harm: a page
// as wide as a city fills the phone's memory while its paper is drawn, and a
// date the phone can't count to stops the planner. These bring values within
// what the app can show. What the app makes itself always is, so nothing of
// the user's changes. docs/SECURITY.md lists where they're used.

/// The longest a page's side can be, in points: 200 inches, the most PDF
/// files allow.
const longestPageSide = 14400.0;

/// How far from a page's top-left corner anything can be, and how big, in
/// points.
const farthestPlace = 20000.0;

/// The thickest ink and the biggest letters, in points.
const thickestInk = 2000.0;

/// The smallest anything on a page can be, in points: too small to see.
const smallestSize = 0.01;

/// The longest name kept from elsewhere, in characters.
const longestName = 1000;

/// How deep lists can be inside lists in JSON from elsewhere. The app's own
/// goes a few deep.
const deepestJson = 50;

final _uuid = RegExp(
  r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$',
);

/// Whether [text] is an ID as the app makes them. IDs are also file names,
/// so one like `../notes` would reach files it shouldn't.
bool isId(String text) => _uuid.hasMatch(text);

/// A page of [width] by [height] points as the app can show it. One too big
/// or too small keeps its shape as far as it can, and one of no size at all
/// is A4.
({double width, double height}) safePageSize(double width, double height) {
  if (!(width > 0 && height > 0) || !width.isFinite || !height.isFinite) {
    return (width: NotebookPage.a4Width, height: NotebookPage.a4Height);
  }
  final longest = math.max(width, height);
  final scale = longest > longestPageSide
      ? longestPageSide / longest
      : longest < 1
      ? 1 / longest
      : 1.0;
  return (
    width: math.max(width * scale, 1),
    height: math.max(height * scale, 1),
  );
}

/// [value] as a place on a page, across or down.
double safePlace(double value) =>
    value.isNaN ? 0 : value.clamp(-farthestPlace, farthestPlace).toDouble();

/// [value], a size above 0, no smaller than can be seen and no bigger than
/// [most].
double safeSize(double value, [double most = farthestPlace]) =>
    value.isNaN ? smallestSize : value.clamp(smallestSize, most).toDouble();

/// [time], in the years people use. Sums with times near the ends of what
/// the phone can count fail.
DateTime safeTime(DateTime time) => switch (time.year) {
  < 1900 => DateTime.utc(1900),
  > 2200 => DateTime.utc(2200),
  _ => time,
};

/// [points], without those that are nowhere, and with the others within
/// reach of a page.
List<StrokePoint> safePoints(List<StrokePoint> points) {
  if (points.every(_isSafe)) return points;
  return [
    for (final point in points)
      if (!point.x.isNaN && !point.y.isNaN)
        StrokePoint(
          x: safePlace(point.x),
          y: safePlace(point.y),
          pressure: _within(point.pressure, 0, 1, otherwise: 0.5),
          tilt: _within(point.tilt, -math.pi, math.pi, otherwise: 0),
          orientation: _within(
            point.orientation,
            -2 * math.pi,
            2 * math.pi,
            otherwise: 0,
          ),
          time: point.time,
        ),
  ];
}

// NaN is never within anything.
bool _isSafe(StrokePoint point) =>
    point.x.abs() <= farthestPlace &&
    point.y.abs() <= farthestPlace &&
    point.pressure >= 0 &&
    point.pressure <= 1 &&
    point.tilt.abs() <= math.pi &&
    point.orientation.abs() <= 2 * math.pi;

/// [json], as it's read from a file or the internet, without what the app
/// can't show or write again: half an emoji in a text, a number without
/// end, and lists inside lists without end.
Object? safeJson(Object? json, [int depth = 0]) => switch (json) {
  final String text => wellFormed(text),
  final double number => number.isFinite ? number : null,
  final List<Object?> list =>
    depth >= deepestJson
        ? null
        : <Object?>[for (final item in list) safeJson(item, depth + 1)],
  final Map<String, Object?> map =>
    depth >= deepestJson
        ? null
        : <String, Object?>{
            for (final MapEntry(:key, :value) in map.entries)
              wellFormed(key): safeJson(value, depth + 1),
          },
  _ => json,
};

double _within(
  double value,
  double least,
  double most, {
  required double otherwise,
}) => value.isNaN ? otherwise : value.clamp(least, most).toDouble();
