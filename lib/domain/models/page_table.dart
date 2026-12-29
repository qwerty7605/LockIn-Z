import 'dart:convert';
import 'dart:math' as math;

import 'outside_values.dart';

/// How typed text looks as a table. What its cells say is the text itself: a
/// line for each row, with a tab between cells, so search, copying and the
/// study guide read it like any other text.
class PageTable {
  PageTable({
    required List<double> columns,
    required this.rowHeight,
    this.hasHeader = false,
  }) : columns = _shared(columns);

  /// How wide each column is, as a share of the table's width. Together 1.
  final List<double> columns;

  /// The least a row is high, in page points, so there's room to write by
  /// hand. Rows grow with what's typed in them.
  final double rowHeight;

  /// Whether the first row is marked as the columns' names.
  final bool hasHeader;

  static const mostColumns = 12;
  static const mostRows = 40;
  static const leastRowHeight = 8.0;
  static const mostRowHeight = 1000.0;

  /// The least a column takes, as a share of an even one.
  static const _narrowest = 0.2;

  static List<double> _shared(List<double> columns) {
    final wanted = [
      for (final column in columns.take(mostColumns))
        column.isFinite && column > 0 ? math.min(column, 1000.0) : 0.0,
    ];
    if (wanted.isEmpty) return const [1];
    final least = _narrowest / wanted.length;
    final sum = wanted.reduce((a, b) => a + b);
    // Already shared: left exactly so, or they'd change a little each time
    // they're saved and read.
    if ((sum - 1).abs() < 1e-9 &&
        wanted.every((column) => column >= least - 1e-9)) {
      return List.unmodifiable(wanted);
    }
    if (sum == 0) return List.filled(wanted.length, 1 / wanted.length);
    // Those too narrow get the least there is, and the others share the rest.
    final narrow = <int>{};
    while (true) {
      final rest = 1 - least * narrow.length;
      var others = 0.0;
      for (final (i, column) in wanted.indexed) {
        if (!narrow.contains(i)) others += column;
      }
      final before = narrow.length;
      for (final (i, column) in wanted.indexed) {
        if (column * rest / others < least) narrow.add(i);
      }
      if (narrow.length == before) {
        return List.unmodifiable([
          for (final (i, column) in wanted.indexed)
            narrow.contains(i) ? least : column * rest / others,
        ]);
      }
    }
  }

  /// Reads what [toString] wrote. Null if it's anything else, as files from
  /// elsewhere can say anything here.
  static PageTable? parse(String? text) {
    if (text == null || text.length > 2000) return null;
    final Object? json;
    try {
      json = jsonDecode(text);
    } on FormatException {
      return null;
    }
    if (json
        case {
          'columns': final List<Object?> columns,
          'rowHeight': final num rowHeight,
        }
        when columns.isNotEmpty && columns.every((column) => column is num)) {
      return PageTable(
        columns: [for (final column in columns) (column! as num).toDouble()],
        rowHeight: safeSize(
          rowHeight.toDouble(),
          mostRowHeight,
        ).clamp(leastRowHeight, mostRowHeight).toDouble(),
        hasHeader: json['header'] == true,
      );
    }
    return null;
  }

  /// What the cells of a table say that's saved as [content], row by row,
  /// each with as many as there are [columns].
  List<List<String>> cellsOf(String content) => [
    for (final line in content.split('\n').take(mostRows))
      if (line.split('\t') case final cells)
        [
          for (var i = 0; i < columns.length; i++)
            i < cells.length ? cells[i] : '',
        ],
  ];

  /// [cells] as the text they're saved as.
  static String contentOf(List<List<String>> cells) => [
    for (final row in cells)
      [for (final cell in row) cell.replaceAll(_breaks, ' ').trim()].join('\t'),
  ].join('\n');

  static final _breaks = RegExp(r'[\t\r\n\v\f\u0085\u2028\u2029]+');

  PageTable copyWith({
    List<double>? columns,
    double? rowHeight,
    bool? hasHeader,
  }) => PageTable(
    columns: columns ?? this.columns,
    rowHeight: (rowHeight ?? this.rowHeight).clamp(
      leastRowHeight,
      mostRowHeight,
    ),
    hasHeader: hasHeader ?? this.hasHeader,
  );

  @override
  String toString() => jsonEncode({
    'columns': columns,
    'rowHeight': rowHeight,
    if (hasHeader) 'header': true,
  });
}
