import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/domain/models/library.dart';
import 'package:lockin_z/domain/models/picture_place.dart';

Folder _folder(String id, {String? parentId}) =>
    Folder(id: id, name: id, createdAt: DateTime.utc(2026), parentId: parentId);

const _picture = '00000000-0000-4000-8000-0000000000c1';

void main() {
  final library = const Library()
      .withFolder(_folder('school'))
      .withFolder(_folder('biology', parentId: 'school'))
      .withFolder(_folder('cells', parentId: 'biology'))
      .withNotebookIn('n1', 'biology')
      .withPinned('n1', true);

  test('knows where everything is', () {
    expect(library.folderOf('n1'), 'biology');
    expect(library.folderOf('n2'), isNull);
    expect(library.foldersIn(null).map((f) => f.id), ['school']);
    expect(library.pathTo('cells').map((f) => f.id), [
      'school',
      'biology',
      'cells',
    ]);
    expect(library.isWithin('cells', 'school'), isTrue);
  });

  test("a folder can't go inside itself", () {
    final moved = library.withFolderMoved('school', 'cells');
    expect(moved.folders['school']?.parentId, isNull);
  });

  test("deleting a folder moves what's in it up", () {
    final deleted = library.withoutFolder('biology');
    expect(deleted.folders.containsKey('biology'), isFalse);
    expect(deleted.folders['cells']?.parentId, 'school');
    expect(deleted.folderOf('n1'), 'school');
  });

  test('a notebook in no folder is on the home screen', () {
    expect(library.withNotebookIn('n1', null).folderOf('n1'), isNull);
    expect(library.withNotebookIn('n1', 'gone').folderOf('n1'), isNull);
  });

  test('saves and reads back, and repairs damage', () {
    final read = Library.fromJson(library.withSort(NotebookSort.name).toJson());
    expect(read.folders.keys, unorderedEquals(['school', 'biology', 'cells']));
    expect(read.folderOf('n1'), 'biology');
    expect(read.isPinned('n1'), isTrue);
    expect(read.sort, NotebookSort.name);

    final damaged = Library.fromJson({
      'folders': [
        _folder('a', parentId: 'b').toJson(),
        _folder('b', parentId: 'a').toJson(),
        _folder('c', parentId: 'missing').toJson(),
        'junk',
      ],
      'sort': 'nonsense',
    });
    expect(damaged.folders, hasLength(3));
    expect(damaged.folders['c']?.parentId, isNull);
    // The loop is broken.
    expect(damaged.pathTo('a').length, lessThanOrEqualTo(2));
    expect(damaged.sort, NotebookSort.edited);
    expect(Library.fromJson('junk').folders, isEmpty);
  });

  test('merging keeps both libraries', () {
    final other = const Library()
        .withFolder(_folder('art'))
        .withNotebookIn('n2', 'art');
    final merged = library.mergedWith(other);
    expect(merged.folders, hasLength(4));
    expect(merged.folderOf('n1'), 'biology');
    expect(merged.folderOf('n2'), 'art');
  });

  test('labels and covers: saved, read back, and forgotten', () {
    const midterms = NotebookLabel(id: 'm', name: 'Midterms', color: 1);
    const lab = NotebookLabel(id: 'l', name: 'Lab', color: 2);
    final library = const Library()
        .withLabel(midterms)
        .withLabel(lab)
        .withNotebookLabel('n1', 'm', true)
        .withNotebookLabel('n1', 'l', true)
        .withNotebookLabel('n2', 'm', true)
        .withCover(
          'n1',
          const CoverLook(
            color: 5,
            pictureId: _picture,
            place: PicturePlace(x: -1, zoom: 2),
          ),
        );

    final read = Library.fromJson(library.toJson());
    expect([for (final l in read.labelsOf('n1')) l.name], ['Lab', 'Midterms']);
    expect(read.coverOf('n1').pictureId, _picture);
    expect(read.coverOf('n1').color, 5);
    expect(read.coverOf('n1').place, const PicturePlace(x: -1, zoom: 2));
    expect(read.coverOf('n2').isDefault, isTrue);

    final noMidterms = read.withoutLabel('m');
    expect([for (final l in noMidterms.labelsOf('n1')) l.name], ['Lab']);
    expect(noMidterms.notebookLabels.containsKey('n2'), isFalse);

    final forgotten = read.forgetting('n1');
    expect(forgotten.labelsOf('n1'), isEmpty);
    expect(forgotten.coverOf('n1').isDefault, isTrue);
    expect([for (final l in forgotten.labelsOf('n2')) l.id], [midterms.id]);
  });
}
