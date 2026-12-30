import 'dart:typed_data';

import 'package:drift/drift.dart';

import '../../domain/models/outside_values.dart';
import '../../domain/models/stroke.dart';

/// Stores a stroke's points as one compact blob: a format version byte, then
/// 24 bytes per point. Each point is x, y, pressure, tilt and orientation as
/// 32-bit floats, then its time offset as a 32-bit unsigned integer, all
/// little-endian. A typical stroke takes a few kilobytes.
///
/// Every stroke the app reads comes through here, from the database, from
/// files and from backups, so this leaves out points that can't be drawn.
class StrokePointsConverter
    extends TypeConverter<List<StrokePoint>, Uint8List> {
  const StrokePointsConverter();

  static const formatVersion = 1;
  static const _bytesPerPoint = 24;

  @override
  Uint8List toSql(List<StrokePoint> value) {
    final data = ByteData(1 + value.length * _bytesPerPoint)
      ..setUint8(0, formatVersion);
    var offset = 1;
    for (final point in value) {
      data
        ..setFloat32(offset, point.x, Endian.little)
        ..setFloat32(offset + 4, point.y, Endian.little)
        ..setFloat32(offset + 8, point.pressure, Endian.little)
        ..setFloat32(offset + 12, point.tilt, Endian.little)
        ..setFloat32(offset + 16, point.orientation, Endian.little)
        ..setUint32(offset + 20, point.time, Endian.little);
      offset += _bytesPerPoint;
    }
    return data.buffer.asUint8List();
  }

  @override
  List<StrokePoint> fromSql(Uint8List fromDb) {
    final data = ByteData.sublistView(fromDb);
    final version = fromDb.firstOrNull;
    if (version != formatVersion) {
      throw FormatException('Unknown stroke point format: $version');
    }
    final count = (fromDb.length - 1) ~/ _bytesPerPoint;
    final points = List.generate(count, (index) {
      final offset = 1 + index * _bytesPerPoint;
      return StrokePoint(
        x: data.getFloat32(offset, Endian.little),
        y: data.getFloat32(offset + 4, Endian.little),
        pressure: data.getFloat32(offset + 8, Endian.little),
        tilt: data.getFloat32(offset + 12, Endian.little),
        orientation: data.getFloat32(offset + 16, Endian.little),
        time: data.getUint32(offset + 20, Endian.little),
      );
    }, growable: false);
    return safePoints(points);
  }
}
