import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/domain/models/page_table.dart';

void main() {
  test('is read as it was written', () {
    final table = PageTable(
      columns: const [1, 2, 1],
      rowHeight: 36,
      hasHeader: true,
    );
    expect(table.columns, [0.25, 0.5, 0.25]);
    final again = PageTable.parse('$table')!;
    expect(again.columns, table.columns);
    expect(again.rowHeight, 36);
    expect(again.hasHeader, isTrue);
  });

  test('stays exactly the same however often it is saved', () {
    for (final columns in [
      [1.0, 1.0, 1.0],
      [1000.0, 1.0, 0.0, 1000.0],
      [1.0, 7.0, 0.1, 3.0, 0.3, 1000.0, 2.0],
      [for (var i = 1; i <= 12; i++) 1.3 * i * i * i],
    ]) {
      final table = PageTable(columns: columns, rowHeight: 33.3);
      expect(table.columns.reduce((a, b) => a + b), closeTo(1, 1e-9));
      expect(
        table.columns,
        everyElement(greaterThan(0.2 / columns.length - 1e-9)),
      );
      var again = table;
      for (var i = 0; i < 5; i++) {
        again = PageTable.parse('$again')!.copyWith();
      }
      expect('$again', '$table');
    }
  });

  test('cells go to text and back, whatever is typed in them', () {
    final table = PageTable(columns: const [1, 1], rowHeight: 20);
    final content = PageTable.contentOf([
      ['Acid', 'pH\tbelow\n7'],
      ['', ''],
      ['Base', 'above 7'],
    ]);
    expect(content, 'Acid\tpH below 7\n\t\nBase\tabove 7');
    expect(table.cellsOf(content), [
      ['Acid', 'pH below 7'],
      ['', ''],
      ['Base', 'above 7'],
    ]);
  });

  test('anything else is no table', () {
    for (final text in [
      null,
      '',
      'null',
      '[]',
      '{}',
      '{"columns":[],"rowHeight":20}',
      '{"columns":["a"],"rowHeight":20}',
      '{"columns":[1],"rowHeight":"20"}',
      '{"columns":[1]',
      '{"columns":[${List.filled(5000, 1).join(',')}],"rowHeight":20}',
    ]) {
      expect(PageTable.parse(text), isNull);
    }
  });

  test('sizes from elsewhere are brought within limits', () {
    for (final columns in [
      '1e308,1e308,-1e308',
      '0,0',
      '1e999,1',
      '1e-300,1',
      List.filled(200, 1).join(','),
    ]) {
      for (final rowHeight in ['1e308', '-1e308', '0', '1e999']) {
        final table = PageTable.parse(
          '{"columns":[$columns],"rowHeight":$rowHeight}',
        )!;
        expect(table.columns.length, lessThanOrEqualTo(PageTable.mostColumns));
        expect(table.columns, everyElement(greaterThan(0.001)));
        expect(table.columns.reduce((a, b) => a + b), closeTo(1, 1e-9));
        expect(
          table.rowHeight,
          inInclusiveRange(PageTable.leastRowHeight, PageTable.mostRowHeight),
        );
      }
    }
    final table = PageTable(columns: const [1, 1], rowHeight: 20);
    final cells = table.cellsOf(List.filled(9000, 'a\tb\tc').join('\n'));
    expect(cells, hasLength(PageTable.mostRows));
    expect(cells, everyElement(['a', 'b']));
  });
}
