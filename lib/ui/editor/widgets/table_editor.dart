import 'dart:math' as math;

import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../domain/models/page_table.dart';
import '../../core/layout/window_size.dart';
import '../view_models/editor_view_model.dart';

/// A table as the user made it: what its cells say, and how it looks.
typedef EditedTable = ({List<List<String>> cells, PageTable table});

/// Lets the user fill in [table], or a new one if it's null. Null if they
/// cancel or change nothing. Going back keeps what they typed: only Cancel
/// throws it away.
Future<EditedTable?> showTableEditor(
  BuildContext context, {
  EditedTable? table,
}) => Navigator.of(context).push<EditedTable>(
  MaterialPageRoute(
    fullscreenDialog: true,
    builder: (context) => _TableEditor(table: table),
  ),
);

/// Lets the user change the table selected in [viewModel].
Future<void> editSelectedTable(
  BuildContext context,
  EditorViewModel viewModel,
) async {
  final text = viewModel.selectedText;
  final table = text?.table;
  if (text == null || table == null) return;
  final edited = await showTableEditor(
    context,
    table: (cells: table.cellsOf(text.content), table: table),
  );
  if (edited == null || viewModel.selectedText?.id != text.id) return;
  viewModel.editTable(edited.cells, edited.table);
}

/// How high rows are at least, to pick from.
enum _RowHeight {
  low('Low', 20),
  medium('Medium', 36),
  high('High, to write by hand', 60);

  const _RowHeight(this.label, this.points);

  final String label;
  final double points;

  /// The one closest to [points].
  static _RowHeight of(double points) => values.reduce(
    (a, b) => (a.points - points).abs() <= (b.points - points).abs() ? a : b,
  );
}

class _TableEditor extends StatefulWidget {
  const _TableEditor({required this.table});

  final EditedTable? table;

  @override
  State<_TableEditor> createState() => _TableEditorState();
}

enum _ColumnChange { wider, narrower, delete }

class _TableEditorState extends State<_TableEditor> {
  late PageTable _table =
      widget.table?.table ??
      PageTable(
        columns: const [1, 1, 1],
        rowHeight: _RowHeight.medium.points,
        hasHeader: true,
      );

  late final List<List<TextEditingController>> _rows = [
    for (final row
        in widget.table?.cells ??
            List.generate(4, (_) => List.filled(_table.columns.length, '')))
      [for (final cell in row) TextEditingController(text: cell)],
  ];

  /// Those of rows and columns taken away, which may still be on screen.
  final _old = <TextEditingController>[];

  late final String _before = '$_now';

  static const _cellWidth = 140.0;
  static const _sideWidth = 48.0;

  /// The room at the end of a row: 16 with the 2 around each cell.
  static const _endWidth = 14.0;

  EditedTable get _now => (
    cells: [
      for (final row in _rows) [for (final cell in row) cell.text],
    ],
    table: _table,
  );

  @override
  void initState() {
    super.initState();
    // Before anything changes.
    _before;
  }

  @override
  void dispose() {
    for (final cell in [..._old, for (final row in _rows) ...row]) {
      cell.dispose();
    }
    super.dispose();
  }

  void _close() {
    // An untouched table isn't wanted when it's only gone back from.
    Navigator.pop(context, '$_now' == _before ? null : _now);
  }

  void _addRow() => setState(
    () => _rows.add([for (final _ in _table.columns) TextEditingController()]),
  );

  void _deleteRow(int index) => setState(() {
    _old.addAll(_rows.removeAt(index));
  });

  void _addColumn() => setState(() {
    final columns = _table.columns;
    _table = _table.copyWith(columns: [...columns, 1 / columns.length]);
    for (final row in _rows) {
      row.add(TextEditingController());
    }
  });

  void _changeColumn(int index, _ColumnChange change) => setState(() {
    final columns = [..._table.columns];
    switch (change) {
      case _ColumnChange.wider:
        columns[index] *= 1.3;
      case _ColumnChange.narrower:
        columns[index] /= 1.3;
      case _ColumnChange.delete:
        columns.removeAt(index);
        for (final row in _rows) {
          _old.add(row.removeAt(index));
        }
    }
    _table = _table.copyWith(columns: columns);
  });

  @override
  Widget build(BuildContext context) => PopScope<EditedTable>(
    canPop: false,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) _close();
    },
    child: Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: Text(widget.table == null ? 'Add a table' : 'Edit table'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, _now),
            child: Text(widget.table == null ? 'Add' : 'Save'),
          ),
        ],
      ),
      body: SafeArea(top: false, bottom: false, child: _body(context)),
    ),
  );

  Widget _body(BuildContext context) {
    final columns = _table.columns;
    return LayoutBuilder(
      builder: (context, room) {
        // As wide as the screen if there's room, each at least so wide that
        // a few words can be read.
        final width = math.max(
          room.maxWidth,
          _sideWidth + _endWidth + _cellWidth * columns.length,
        );
        final each = (width - _sideWidth - _endWidth) / columns.length;
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: SizedBox(
            width: width,
            child: ListView(
              padding: EdgeInsets.only(bottom: 24 + coveredBottom(context)),
              children: [
                Row(
                  children: [
                    const SizedBox(width: _sideWidth),
                    for (var i = 0; i < columns.length; i++)
                      SizedBox(width: each, child: _columnMenu(i)),
                  ],
                ),
                for (final (r, row) in _rows.indexed)
                  Row(
                    key: ObjectKey(row),
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: _sideWidth,
                        child: IconButton(
                          tooltip: 'Delete row ${r + 1}',
                          icon: const Icon(LucideIcons.x, size: 18),
                          onPressed: _rows.length == 1
                              ? null
                              : () => _deleteRow(r),
                        ),
                      ),
                      for (final (c, cell) in row.indexed)
                        SizedBox(
                          key: ObjectKey(cell),
                          width: each,
                          child: Padding(
                            padding: const EdgeInsets.all(2),
                            child: TextField(
                              controller: cell,
                              minLines: 1,
                              maxLines: 4,
                              // Enter goes on to the next cell.
                              keyboardType: TextInputType.text,
                              textInputAction:
                                  r == _rows.length - 1 && c == row.length - 1
                                  ? TextInputAction.done
                                  : TextInputAction.next,
                              textCapitalization: TextCapitalization.sentences,
                              decoration: InputDecoration(
                                isDense: true,
                                filled: _table.hasHeader && r == 0,
                                hintText: _table.hasHeader && r == 0
                                    ? 'Column ${c + 1}'
                                    : null,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                // Stays in view, however wide the table is.
                _Pinned(width: room.maxWidth, child: _choices(context)),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _columnMenu(int index) => PopupMenuButton<_ColumnChange>(
    tooltip: 'Column ${index + 1} options',
    icon: const Icon(LucideIcons.chevronDown, size: 18),
    onSelected: (change) => _changeColumn(index, change),
    itemBuilder: (context) => [
      const PopupMenuItem(value: _ColumnChange.wider, child: Text('Wider')),
      const PopupMenuItem(
        value: _ColumnChange.narrower,
        child: Text('Narrower'),
      ),
      if (_table.columns.length > 1)
        const PopupMenuItem(
          value: _ColumnChange.delete,
          child: Text('Delete column'),
        ),
    ],
  );

  Widget _choices(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            OutlinedButton.icon(
              onPressed: _rows.length < PageTable.mostRows ? _addRow : null,
              icon: const Icon(LucideIcons.plus),
              label: const Text('Row'),
            ),
            OutlinedButton.icon(
              onPressed: _table.columns.length < PageTable.mostColumns
                  ? _addColumn
                  : null,
              icon: const Icon(LucideIcons.plus),
              label: const Text('Column'),
            ),
          ],
        ),
      ),
      SwitchListTile(
        title: const Text('Mark the first row'),
        subtitle: const Text("For the columns' names"),
        value: _table.hasHeader,
        onChanged: (value) =>
            setState(() => _table = _table.copyWith(hasHeader: value)),
      ),
      const Padding(
        padding: EdgeInsets.fromLTRB(16, 8, 16, 4),
        child: Text('Row height'),
      ),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Wrap(
          spacing: 8,
          children: [
            for (final height in _RowHeight.values)
              ChoiceChip(
                label: Text(height.label),
                selected: height == _RowHeight.of(_table.rowHeight),
                onSelected: (_) => setState(
                  () => _table = _table.copyWith(rowHeight: height.points),
                ),
              ),
          ],
        ),
      ),
    ],
  );
}

/// Keeps [child], [width] wide, where it is while what it's in scrolls
/// sideways.
class _Pinned extends StatelessWidget {
  const _Pinned({required this.width, required this.child});

  final double width;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final sideways = Scrollable.of(context, axis: Axis.horizontal).position;
    return ListenableBuilder(
      listenable: sideways,
      builder: (context, child) => Transform.translate(
        offset: Offset(sideways.hasPixels ? sideways.pixels : 0, 0),
        child: child,
      ),
      child: Align(
        alignment: Alignment.centerLeft,
        child: SizedBox(width: width, child: child),
      ),
    );
  }
}
