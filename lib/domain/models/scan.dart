import 'dart:math' show Point;

import 'outside_values.dart';
import 'page_look.dart';
import 'photo_corners.dart';

/// Pages photographed in one go, on their way to a notebook.
class Scan {
  const Scan({
    this.notebookId,
    this.afterPageId,
    this.folderId,
    this.isNewNotebook = false,
    this.look = PageLook.whitePaper,
    this.pages = const [],
    this.isTaking = false,
    this.isFinished = false,
  });

  /// Reads a saved scan, keeping what's usable of a damaged one.
  factory Scan.fromJson(Object? json) {
    if (json is! Map<String, Object?>) return const Scan();
    String? idIn(String key) => switch (json[key]) {
      final String id when isId(id) => id,
      _ => null,
    };
    final pages = <String, ScannedPage>{};
    if (json['pages'] case final List<Object?> saved) {
      for (final each in saved) {
        if (ScannedPage.fromJson(each) case final page?) pages[page.id] = page;
      }
    }
    final notebookId = idIn('notebook');
    return Scan(
      notebookId: notebookId,
      afterPageId: idIn('after'),
      folderId: idIn('folder'),
      isNewNotebook: notebookId != null && json['new'] == true,
      look: PageLook.named(json['look'], otherwise: PageLook.whitePaper),
      pages: List.unmodifiable(pages.values),
      isTaking: json['taking'] == true,
      isFinished: notebookId != null && json['finished'] == true,
    );
  }

  /// The most pages photographed in one go.
  static const mostPages = 50;

  /// The notebook they go in; null for a new one, which isn't made yet.
  final String? notebookId;

  /// The page of it they go after; null for the one it's opened at.
  final String? afterPageId;

  /// The folder a new notebook goes in; null for the home screen.
  final String? folderId;

  /// Whether the notebook was made for them, so the empty page it starts with
  /// goes once they're in it.
  final bool isNewNotebook;

  /// How the pages taken next look.
  final PageLook look;

  /// In the order they go in the notebook.
  final List<ScannedPage> pages;

  /// Whether the camera is open, or the phone's pictures are. Still true as
  /// the app starts if Android closed it meanwhile, and what was taken comes
  /// in late.
  final bool isTaking;

  /// Whether the user is done with them, and they only have to be put in the
  /// notebook.
  final bool isFinished;

  /// Whether there's something to go on with, also after the app was closed.
  bool get isUnderWay => pages.isNotEmpty || isTaking;

  Scan copyWith({
    PageLook? look,
    List<ScannedPage>? pages,
    bool? isTaking,
    bool? isFinished,
  }) => Scan(
    notebookId: notebookId,
    afterPageId: afterPageId,
    folderId: folderId,
    isNewNotebook: isNewNotebook,
    look: look ?? this.look,
    pages: pages == null ? this.pages : List.unmodifiable(pages),
    isTaking: isTaking ?? this.isTaking,
    isFinished: isFinished ?? this.isFinished,
  );

  /// These pages, going in the notebook [notebookId] after [afterPageId], or
  /// in a new one in [folderId].
  Scan goingTo(
    String? notebookId, {
    String? afterPageId,
    String? folderId,
    bool isNewNotebook = false,
  }) => Scan(
    notebookId: notebookId,
    afterPageId: afterPageId,
    folderId: folderId,
    isNewNotebook: isNewNotebook,
    look: look,
    pages: pages,
    isTaking: isTaking,
    isFinished: isFinished,
  );

  Map<String, Object?> toJson() => {
    'notebook': ?notebookId,
    'after': ?afterPageId,
    'folder': ?folderId,
    if (isNewNotebook) 'new': true,
    'look': look.name,
    'pages': [for (final page in pages) page.toJson()],
    if (isTaking) 'taking': true,
    if (isFinished) 'finished': true,
  };
}

/// A photographed page, on its way to a notebook.
class ScannedPage {
  const ScannedPage({
    required this.id,
    this.corners,
    this.turns = 0,
    required this.look,
    this.pictureId,
  });

  /// Reads a saved page; null if it isn't one.
  static ScannedPage? fromJson(Object? json) {
    if (json is! Map<String, Object?>) return null;
    final id = json['id'];
    if (id is! String || !isId(id)) return null;
    final corners = _cornersIn(json['corners']);
    final turns = json['turns'];
    final picture = json['picture'];
    return ScannedPage(
      id: id,
      corners: corners,
      turns: corners != null && turns is int ? turns % 4 : 0,
      look: PageLook.named(json['look'], otherwise: PageLook.whitePaper),
      pictureId: corners != null && picture is String && isId(picture)
          ? picture
          : null,
    );
  }

  static PhotoCorners? _cornersIn(Object? json) {
    if (json is! List<Object?> || json.length != 8) return null;
    final places = [
      for (final place in json)
        if (place is num && place >= 0 && place <= 1) place.toDouble(),
    ];
    if (places.length != 8) return null;
    final corners = PhotoCorners.of([
      for (var i = 0; i < 8; i += 2) Point(places[i], places[i + 1]),
    ]);
    return corners.isUsable ? corners : null;
  }

  /// The photo's ID, and the page's once it's in a notebook.
  final String id;

  /// The corners of the page in the photo, turned by [turns]; null until
  /// they're looked for.
  final PhotoCorners? corners;

  /// How many quarter turns clockwise the photo is turned.
  final int turns;

  final PageLook look;

  /// The ID of the picture made of it, which goes in the notebook; null until
  /// it's made.
  final String? pictureId;

  /// This page with something else picked of its photo. Its picture has to be
  /// made anew.
  ScannedPage picking({PhotoCorners? corners, int? turns, PageLook? look}) =>
      ScannedPage(
        id: id,
        corners: corners ?? this.corners,
        turns: turns ?? this.turns,
        look: look ?? this.look,
      );

  /// This page with its picture [pictureId], made of what's between
  /// [corners].
  ScannedPage withPicture(String pictureId, PhotoCorners corners) =>
      ScannedPage(
        id: id,
        corners: corners,
        turns: turns,
        look: look,
        pictureId: pictureId,
      );

  Map<String, Object?> toJson() => {
    'id': id,
    'corners': ?corners?.all.expand((corner) => [corner.x, corner.y]).toList(),
    if (turns != 0) 'turns': turns,
    'look': look.name,
    'picture': ?pictureId,
  };
}
