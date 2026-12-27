import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/routing/routes.dart';

void main() {
  test('a place says which notebooks are open, one or two', () {
    expect(Routes.notebook('a'), '/notebooks/a');
    final both = Uri.parse(Routes.notebook('a', beside: 'b'));
    expect(both.path, '/notebooks/a');
    expect(Routes.notebooksAt(both), ['a', 'b']);
    expect(Routes.notebooksAt(Uri.parse(Routes.notebook('a'))), ['a']);
    expect(Routes.notebooksAt(Uri.parse(Routes.notebookAt('a', 3))), ['a']);
  });

  test('a notebook opens at a page, with words found on it', () {
    expect(Routes.notebookAt('a', 3), '/notebooks/a?page=3');
    for (final words in ['cells', 'a&b=c', '100% #1?', 'ñ 細胞 🙂', '../x']) {
      final place = Uri.parse(Routes.notebookAt('a', 0, find: words));
      expect(place.path, '/notebooks/a', reason: words);
      expect(place.queryParameters, {'page': '0', 'find': words});
      expect(Routes.notebooksAt(place), ['a']);
    }
  });

  test('no notebook is open over or beside its pages', () {
    for (final place in [
      Routes.notebooks,
      Routes.studyPath('a'),
      Routes.versionsPath('a'),
      Routes.flashcardsPath,
      '${Routes.studyPath('a')}?beside=b',
    ]) {
      expect(Routes.notebooksAt(Uri.parse(place)), isEmpty, reason: place);
    }
  });

  test('a notebook is never beside itself', () {
    expect(Routes.notebooksAt(Uri.parse(Routes.notebook('a', beside: 'a'))), [
      'a',
    ]);
  });

  test('odd IDs stay in their place', () {
    final odd = Uri.parse(Routes.notebook('a', beside: 'b&page=2/../study'));
    expect(odd.path, '/notebooks/a');
    expect(odd.queryParameters, {'beside': 'b&page=2/../study'});
    expect(Routes.notebooksAt(odd), ['a', 'b&page=2/../study']);
  });
}
