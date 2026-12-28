import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show Rect;

import 'package:flutter/painting.dart' show TextSelection;

import '../../../data/repositories/notebook_text_repository.dart';
import '../../../data/repositories/page_repository.dart';
import '../../../data/repositories/search_repository.dart';
import '../../../data/services/pdf_reader.dart';
import '../../../domain/models/note_match.dart';
import '../../../domain/models/page_image.dart';
import '../../../domain/models/page_text.dart';
import '../../../domain/models/placed_words.dart';
import '../ink/page_image_frame.dart';
import '../ink/table_layout.dart';
import '../ink/text_layout.dart';
import 'page_ink.dart';

/// Where some words are on a page: a box for each line they're on, in page
/// points, turned clockwise by [angle] about its own middle.
class WordPlace {
  const WordPlace(this.boxes, {this.angle = 0});

  final List<Rect> boxes;

  /// In radians.
  final double angle;

  /// The area around all of it.
  Rect get bounds {
    final (cos, sin) = (math.cos(angle).abs(), math.sin(angle).abs());
    return [
      for (final box in boxes)
        Rect.fromCenter(
          center: box.center,
          width: box.width * cos + box.height * sin,
          height: box.width * sin + box.height * cos,
        ),
    ].reduce((a, b) => a.expandToInclude(b));
  }
}

/// Finds where on a notebook's pages words are, so they can be marked there.
/// It goes through what a page says in the order [SearchRepository] does, so
/// the fifth place it finds is where the page's fifth match is.
class WordPlaces {
  WordPlaces(this._search, {required this._contentOf});

  final SearchRepository _search;

  /// What's on a page as it is now.
  final Future<PageContent> Function(PageInk page) _contentOf;

  /// What the last few pages say, by page ID, the last one last: showing a
  /// match, marking it and going to the next all need it.
  final _pieces = <String, Future<List<_Piece>>>{};
  static const _mostKept = 12;

  /// Where on [page] each match of [query] is; null for one nobody knows the
  /// place of. It takes a moment only for a scanned page that was read before
  /// the app kept the places of words, once.
  Future<List<WordPlace?>> find(PageInk page, String query) async {
    final words = query.trim();
    if (words.isEmpty) return const [];
    final pattern = NoteMatch.matching(words);
    return [
      for (final piece in await _piecesOn(page))
        ...piece.placesOf(pattern.allMatches(piece.text)),
    ].take(SearchRepository.mostOnPage).toList();
  }

  /// Reads the pages again the next time, as they may have changed.
  void forget() => _pieces.clear();

  Future<List<_Piece>> _piecesOn(PageInk page) {
    final id = page.pageId;
    final pieces = _pieces.remove(id) ?? _read(page);
    _pieces[id] = pieces;
    if (_pieces.length > _mostKept) {
      _pieces.remove(_pieces.keys.first)?.ignore();
    }
    return pieces;
  }

  Future<List<_Piece>> _read(PageInk page) async {
    final PdfPageWords? pdf;
    try {
      pdf = await page.pdfPage?.words();
    } on Exception {
      return const [];
    }
    // Without what the PDF says, which match is which can't be told.
    if (pdf == null && page.pdf != null) return const [];
    final content = await _contentOf(page);
    final lines = await _search.handwritingOn(page.pageId);
    final pieces = <PagePiece<List<_Piece>>>[
      for (final text in content.texts)
        if (text.content.trim().isNotEmpty)
          (top: text.y, left: text.x, piece: [_TypedPiece(text)]),
      for (final line in lines)
        if (line.boxes.isNotEmpty)
          (
            top: line.top,
            left: line.left,
            piece: [_ReadPiece(line, wholeWords: true)],
          ),
      for (final image in content.images)
        (
          top: image.y,
          left: image.x,
          piece: [
            for (final line in await _search.wordsIn(image))
              _ReadPiece(line, image: image),
          ],
        ),
    ];
    final scan = page.pdf == null ? null : await _search.wordsOnScan(page.pdf!);
    return [
      if (pdf != null) _PdfPiece(pdf.text, pdf.at),
      for (final piece in fromTheTop(pieces)) ...piece,
      if (scan != null) _ReadPiece(scan),
    ];
  }
}

/// Words on a page that were typed, written or read together.
sealed class _Piece {
  String get text;

  /// Where each of the matches [found] in [text] is.
  Iterable<WordPlace?> placesOf(Iterable<Match> found);
}

/// The text of a PDF's page.
class _PdfPiece extends _Piece {
  _PdfPiece(this.text, this._at);

  @override
  final String text;
  final Rect? Function(int start, int end) _at;

  @override
  Iterable<WordPlace?> placesOf(Iterable<Match> found) => [
    for (final match in found)
      if (_at(match.start, match.end) case final box?)
        WordPlace([box])
      else
        null,
  ];
}

class _TypedPiece extends _Piece {
  _TypedPiece(this._text);

  final PageText _text;

  @override
  String get text => _text.content;

  @override
  Iterable<WordPlace?> placesOf(Iterable<Match> found) {
    if (found.isEmpty) return const [];
    final ranges = [
      for (final match in found) (start: match.start, end: match.end),
    ];
    if (_text.table == null) return _placesOf(ranges);
    final cells = TableLayout(_text).cells;
    return [
      for (final (:start, :end) in ranges)
        _together([
          for (final cell in cells)
            if (start < cell.start + cell.text.content.length &&
                end > cell.start)
              ..._TypedPiece(cell.text)._placesOf([
                (
                  start: math.max(0, start - cell.start),
                  end: math.min(cell.text.content.length, end - cell.start),
                ),
              ]),
        ]),
    ];
  }

  /// What was found over more than one cell, as one place.
  WordPlace? _together(List<WordPlace?> places) {
    final boxes = [for (final place in places) ...?place?.boxes];
    return boxes.isEmpty ? null : WordPlace(boxes, angle: _text.rotation);
  }

  List<WordPlace?> _placesOf(List<({int start, int end})> ranges) {
    final painter = layOutText(_text);
    try {
      return [
        for (final (:start, :end) in ranges)
          _placeOf([
            // Word by word: a space at the end of a line isn't marked.
            for (final word in _word.allMatches(
              _text.content.substring(start, end),
            ))
              for (final box in painter.getBoxesForSelection(
                TextSelection(
                  baseOffset: start + word.start,
                  extentOffset: start + word.end,
                ),
              ))
                box.toRect(),
          ]),
      ];
    } finally {
      painter.dispose();
    }
  }

  static final _word = RegExp(r'\S+');

  /// [boxes] in the text's frame, on its page, one for each line.
  WordPlace? _placeOf(List<Rect> boxes) {
    final lines = <Rect>[];
    for (final box in boxes) {
      if (box.isEmpty) continue;
      // Letters of another font are a box of their own.
      if (lines.isNotEmpty &&
          (lines.last.center.dy - box.center.dy).abs() < box.height / 2) {
        lines.last = lines.last.expandToInclude(box);
      } else {
        lines.add(box);
      }
    }
    if (lines.isEmpty) return null;
    return WordPlace([
      for (final line in lines)
        _turned(line.shift(_text.frame.topLeft), _text.frame, _text.rotation),
    ], angle: _text.rotation);
  }
}

/// Words the device read: a line of handwriting, a line in [image], or all of
/// a scanned page.
class _ReadPiece extends _Piece {
  _ReadPiece(this._words, {this.image, this.wholeWords = false});

  final PlacedWords _words;

  /// The picture the words' places are shares of; null if they're on the page.
  final PageImage? image;
  final bool wholeWords;

  @override
  String get text => _words.text;

  @override
  Iterable<WordPlace?> placesOf(Iterable<Match> found) => [
    for (final match in found)
      if (_words.placeOf(match.start, match.end, wholeWords: wholeWords)
          case final box?)
        image == null ? WordPlace([box]) : _inPicture(image!, box)
      else
        null,
  ];

  /// Where [share] of [image]'s whole picture is on the page. Null if it's
  /// cropped off.
  static WordPlace? _inPicture(PageImage image, Rect share) {
    final whole = image.wholeFrame;
    final box = Rect.fromLTRB(
      whole.left + share.left * whole.width,
      whole.top + share.top * whole.height,
      whole.left + share.right * whole.width,
      whole.top + share.bottom * whole.height,
    ).intersect(image.frame);
    if (box.isEmpty) return null;
    return WordPlace([
      _turned(box, image.frame, image.rotation),
    ], angle: image.rotation);
  }
}

/// Where [box] in [frame] is once [frame] is turned by [angle] about its
/// middle. The box itself has yet to be turned about its own.
Rect _turned(Rect box, Rect frame, double angle) => Rect.fromCenter(
  center: turnedAbout(frame.center, box.center, angle),
  width: box.width,
  height: box.height,
);
