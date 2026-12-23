import 'dart:convert';
import 'dart:typed_data';

import '../../domain/models/outside_text.dart';

/// What the app needs to know about a .ttf or .otf file. Throws
/// [FormatException] if the bytes aren't such a font.
class FontFile {
  FontFile(Uint8List bytes) : _data = ByteData.sublistView(bytes) {
    try {
      final kind = _data.getUint32(0);
      if (kind != 0x00010000 && kind != _true && kind != _otto) {
        throw const FormatException('Not a font');
      }
      for (var i = 0; i < _data.getUint16(4); i++) {
        final entry = 12 + 16 * i;
        _tables[_data.getUint32(entry)] = _data.getUint32(entry + 8);
      }
      name = _readName();
      _readCharacters();
    } on RangeError {
      throw const FormatException('The font is damaged');
    }
  }

  static const _true = 0x74727565;
  static const _otto = 0x4F54544F;
  static const _nameTable = 0x6E616D65;
  static const _cmapTable = 0x636D6170;
  static const _glyfTable = 0x676C7966;

  final ByteData _data;
  final _tables = <int, int>{};

  /// The family's name, like "Caveat".
  late final String name;

  /// The characters it has, as ranges of code points in order, none of
  /// which touch. Looked through for every character of a text.
  final _ranges = <(int, int)>[];

  /// More ranges than any font has, and a longer name.
  static const _mostRanges = 100000;
  static const _longestName = 100;

  /// Whether its letters are drawn the TrueType way, which PDFs can hold.
  bool get isTrueType => _tables.containsKey(_glyfTable);

  /// Whether it has every character of [text]. Spaces and line breaks
  /// don't count.
  bool covers(String text) =>
      text.runes.every((rune) => rune <= 0x20 || rune == 0xA0 || _has(rune));

  bool _has(int rune) {
    var low = 0;
    var high = _ranges.length;
    while (low < high) {
      final middle = (low + high) ~/ 2;
      if (_ranges[middle].$2 < rune) {
        low = middle + 1;
      } else {
        high = middle;
      }
    }
    return low < _ranges.length && _ranges[low].$1 <= rune;
  }

  int _table(int tag) =>
      _tables[tag] ?? (throw const FormatException('The font is incomplete'));

  String _readName() {
    final table = _table(_nameTable);
    final texts = table + _data.getUint16(table + 4);
    String? family;
    for (var i = 0; i < _data.getUint16(table + 2); i++) {
      final record = table + 6 + 12 * i;
      final platform = _data.getUint16(record);
      final id = _data.getUint16(record + 6);
      // 16 is the family's name; 1 may have the style in it too.
      if (id != 16 && (id != 1 || family != null)) continue;
      final start = texts + _data.getUint16(record + 10);
      final length = _data.getUint16(record + 8);
      final name = platform == 1
          ? latin1.decode(Uint8List.sublistView(_data, start, start + length))
          : String.fromCharCodes([
              for (var at = start; at + 1 < start + length; at += 2)
                _data.getUint16(at),
            ]);
      if (name.trim().isEmpty) continue;
      family = firstPart(wellFormed(name.trim()), _longestName);
      if (id == 16) break;
    }
    return family ?? (throw const FormatException('The font has no name'));
  }

  void _readCharacters() {
    final ranges = _readRanges()..sort((a, b) => a.$1.compareTo(b.$1));
    for (final (start, end) in ranges) {
      if (start > end) continue;
      if (_ranges.isEmpty || start > _ranges.last.$2 + 1) {
        _ranges.add((start, end));
      } else if (end > _ranges.last.$2) {
        _ranges.last = (_ranges.last.$1, end);
      }
    }
  }

  /// The ranges as the font has them.
  List<(int, int)> _readRanges() {
    final table = _table(_cmapTable);
    int? best;
    var bestFormat = 0;
    for (var i = 0; i < _data.getUint16(table + 2); i++) {
      final record = table + 4 + 8 * i;
      final platform = _data.getUint16(record);
      final encoding = _data.getUint16(record + 2);
      // Unicode only; the others number their characters their own way.
      if (platform != 0 && (platform != 3 || encoding != 1 && encoding != 10)) {
        continue;
      }
      final at = table + _data.getUint32(record + 4);
      final format = _data.getUint16(at);
      if ((format == 4 || format == 12) && format > bestFormat) {
        best = at;
        bestFormat = format;
      }
    }
    if (best == null) throw const FormatException('No characters');
    if (bestFormat == 12) {
      final count = _data.getUint32(best + 12);
      if (count > _mostRanges) throw const FormatException('Too many ranges');
      return [
        for (var at = best + 16; at < best + 16 + 12 * count; at += 12)
          (_data.getUint32(at), _data.getUint32(at + 4)),
      ];
    }
    final doubled = _data.getUint16(best + 6);
    return [
      for (var i = 0; i < doubled; i += 2)
        // The last segment is only a marker.
        if (_data.getUint16(best + 16 + doubled + i) case final start
            when start != 0xFFFF)
          (start, _data.getUint16(best + 14 + i)),
    ];
  }
}
