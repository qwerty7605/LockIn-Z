import 'dart:convert';
import 'dart:math' show Point;

import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/domain/models/page_look.dart';
import 'package:lockin_z/domain/models/photo_corners.dart';
import 'package:lockin_z/domain/models/scan.dart';

import '../../helpers/hostile_notebook.dart';

const _corners = PhotoCorners(
  topLeft: Point(0.1, 0.2),
  topRight: Point(0.9, 0.1),
  bottomRight: Point(0.8, 0.9),
  bottomLeft: Point(0.2, 0.8),
);

Scan _again(Scan scan) => Scan.fromJson(jsonDecode(jsonEncode(scan.toJson())));

void main() {
  test('stays the same once saved and read again', () {
    final scan = Scan(
      notebookId: hostileId(1),
      afterPageId: hostileId(2),
      folderId: hostileId(3),
      isNewNotebook: true,
      look: PageLook.blackAndWhite,
      isTaking: true,
      isFinished: true,
      pages: [
        ScannedPage(
          id: hostileId(4),
          look: PageLook.photo,
          corners: _corners,
          turns: 3,
          pictureId: hostileId(5),
        ),
        ScannedPage(id: hostileId(6), look: PageLook.whitePaper),
      ],
    );

    final read = _again(scan);

    expect(read.notebookId, hostileId(1));
    expect(read.afterPageId, hostileId(2));
    expect(read.folderId, hostileId(3));
    expect(read.isNewNotebook, isTrue);
    expect(read.look, PageLook.blackAndWhite);
    expect(read.isTaking, isTrue);
    expect(read.isFinished, isTrue);
    final [first, second] = read.pages;
    expect(first.id, hostileId(4));
    expect(first.look, PageLook.photo);
    expect(first.corners, _corners);
    expect(first.turns, 3);
    expect(first.pictureId, hostileId(5));
    expect(second.id, hostileId(6));
    expect(second.look, PageLook.whitePaper);
    expect(second.corners, isNull);
    expect(second.pictureId, isNull);
  });

  test('is under way with pages, or while the camera is open', () {
    expect(const Scan().isUnderWay, isFalse);
    expect(const Scan(isTaking: true).isUnderWay, isTrue);
    expect(
      const Scan(
        pages: [ScannedPage(id: 'page', look: PageLook.photo)],
      ).isUnderWay,
      isTrue,
    );
  });

  test('a page has to be made anew once something else is picked of it', () {
    final page = ScannedPage(
      id: hostileId(1),
      look: PageLook.photo,
    ).withPicture(hostileId(2), _corners);

    expect(page.pictureId, hostileId(2));
    final changed = page.picking(look: PageLook.whitePaper);
    expect(changed.pictureId, isNull);
    expect(changed.corners, _corners);
    expect(changed.id, page.id);
  });

  test('reads only what the app could have saved', () {
    Map<String, Object?> page(Map<String, Object?> changes) => {
      'id': hostileId(1),
      'corners': [0.1, 0.2, 0.9, 0.1, 0.8, 0.9, 0.2, 0.8],
      'turns': 1,
      'look': 'photo',
      'picture': hostileId(2),
      ...changes,
    };

    for (final damaged in [
      null,
      4,
      'pages',
      const <Object?>[],
      const {'pages': 4},
      const {
        'pages': [null, 4, 'page', <Object?>[], <String, Object?>{}],
      },
      {
        // IDs are file names too.
        'pages': [
          page({'id': '../../databases/app'}),
          page({'id': 5}),
        ],
        'notebook': '../notes',
        'after': 7,
        'folder': <Object?>[],
        'finished': true,
        'new': true,
      },
    ]) {
      final scan = Scan.fromJson(damaged);
      expect(scan.pages, isEmpty);
      expect(scan.notebookId, isNull);
      expect(scan.afterPageId, isNull);
      expect(scan.folderId, isNull);
      expect(scan.isFinished, isFalse);
      expect(scan.isNewNotebook, isFalse);
    }

    for (final corners in [
      null,
      'all',
      const <Object?>[],
      const [0, 0, 1, 0, 1, 1, 0],
      const [0, 0, 1, 0, 1, 1, 0, 'end'],
      const [0, 0, 1, 0, 1, 1, 0, 2],
      const [0, 0, 1, 0, 1, 1, 0, -0.1],
      // Folded over, and with no room between them.
      const [0, 0, 1, 1, 1, 0, 0, 1],
      const [0.5, 0.5, 0.5, 0.5, 0.5, 0.5, 0.5, 0.5],
    ]) {
      final read = ScannedPage.fromJson(page({'corners': corners}))!;
      // Without them, its picture and turns are made anew too.
      expect(read.corners, isNull);
      expect(read.turns, 0);
      expect(read.pictureId, isNull);
    }
    final odd = ScannedPage.fromJson(
      page({'turns': -5, 'look': 'sepia', 'picture': '../cover'}),
    )!;
    expect(odd.turns, 3);
    expect(odd.look, PageLook.whitePaper);
    expect(odd.pictureId, isNull);

    // The same page twice is one page.
    expect(
      Scan.fromJson({
        'pages': [page({}), page({})],
      }).pages,
      hasLength(1),
    );
  });
}
