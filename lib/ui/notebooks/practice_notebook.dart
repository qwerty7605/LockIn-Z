import 'dart:ui' show Offset, Rect;

import 'package:uuid/data.dart';
import 'package:uuid/uuid.dart';

import '../../data/repositories/notebook_repository.dart';
import '../../data/repositories/settings_repository.dart';
import '../../domain/models/notebook_page.dart';
import '../../domain/models/page_change.dart';
import '../../domain/models/page_text.dart';
import '../../domain/models/practice_state.dart';
import '../../domain/models/stroke.dart';
import '../../domain/models/text_look.dart';
import '../../domain/models/tool_preferences.dart';
import '../editor/ink/shapes.dart';
import '../editor/ink/text_layout.dart';

/// The notebook to try things in. New people find it in their list instead of
/// nothing, once, and Help opens it, or makes it again when it's gone. It's
/// made here from text and ink, as text has to be measured, so there's no file
/// of it.
class PracticeNotebook {
  const PracticeNotebook(this._notebooks, this._settings);

  static const title = 'Getting started';

  final NotebookRepository _notebooks;
  final SettingsRepository _settings;

  /// Remembers that the app is new, for [addIfNew], also when it's closed
  /// before that.
  Future<void> appIsNew() =>
      _settings.setPractice(const PracticeState(isDue: true));

  /// Puts it in the list if the app is new and nothing is in there yet, as
  /// there is when notebooks from before were brought back.
  Future<void> addIfNew() async {
    if (!(await _settings.practice()).isDue) return;
    if (await _notebooks.hasAny()) {
      await _settings.setPractice(const PracticeState());
    } else {
      await _make();
    }
  }

  /// The ID of the one there is, or of a new one if it was deleted.
  Future<String> idToOpen() async {
    final id = (await _settings.practice()).notebookId;
    return id != null && await _notebooks.hasNotebook(id) ? id : await _make();
  }

  Future<String> _make() async {
    final notebook = await _notebooks.createFilledNotebook(
      title,
      pages: _pages.length,
      contentOf: (pageIds) => practiceContent(pageIds, DateTime.now().toUtc()),
    );
    await _settings.setPractice(PracticeState(notebookId: notebook.id));
    return notebook.id;
  }
}

/// What's on the pages with [pageIds], one for each of the notebook's.
PageChange practiceContent(List<String> pageIds, DateTime at) {
  final pages = [
    for (final (i, fill) in _pages.indexed)
      () {
        final page = _Page(pageIds[i], at);
        fill(page);
        return page;
      }(),
  ];
  return PageChange(
    addedStrokes: [for (final page in pages) ...page.strokes],
    addedTexts: [for (final page in pages) ...page.texts],
  );
}

/// Fills a page each. The names of buttons and menus stand between stars.
const _pages = [_startPage, _toolsPage, _placesPage];

void _startPage(_Page page) {
  page.title('Welcome to LockIn Z');
  page.write(
    'This notebook is for trying things out. Write in it, change it, or '
    'delete it whenever you like.',
    y: 120,
  );
  const line = 268.0;
  page.write('My name', y: line - _Page.fontSize * textLineHeight);
  page.draw(
    ShapeKind.line,
    const Rect.fromLTRB(_Page.left + 100, line, _Page.right, line),
  );
  page.heading('Try these first', y: 322);
  page.checklist(const [
    'Tap this box to tick it',
    'Write your name on the line',
    'Tap with two fingers to undo that',
    'Zoom and move the page with two fingers',
    'Go down to the next page',
  ], y: 374);
}

/// What to do with a tool, and beside it something to do that to.
void _toolsPage(_Page page) {
  page.title('Try the tools');
  const things = Rect.fromLTRB(356, 124, _Page.right, 220);
  const apart = 136.0;
  for (final (i, words) in const [
    '*Highlighter*\nDraw over the sentence.',
    '*Eraser*\nRub out the wavy line.',
    '*Pen*\nDraw a circle and hold still at its end: it turns neat.',
    '*Lasso*\nDraw around the star, then drag it somewhere else.',
    '*Tape*\nIt hides an answer. Tap it to look, and tap again to hide it.',
  ].indexed) {
    page.write(words, y: things.top + i * apart, width: 280);
  }
  Rect row(int i) => things.translate(0, i * apart);

  page.write(
    'Water boils at 100 °C.',
    x: things.left,
    y: row(0).top + 26,
    width: things.width,
    fontSize: 18,
  );
  page.draw(ShapeKind.wave, row(1).deflate(24));
  page.draw(
    ShapeKind.star,
    Rect.fromCenter(center: row(3).center, width: 72, height: 72),
    color: 0xFFF9A825,
    width: 3,
  );
  final answer = row(4);
  page.write(
    'Capital of Japan:',
    x: answer.left,
    y: answer.top,
    width: answer.width,
    fontSize: 18,
  );
  page.write(
    'Tokyo',
    x: answer.left + 12,
    y: answer.top + 38,
    width: 80,
    fontSize: 18,
  );
  page.tape(Rect.fromLTWH(answer.left, answer.top + 34, 100, 32));
}

/// A picture of a button, and what's behind it.
void _placesPage(_Page page) {
  page.title('Where things are');
  const signWidth = 44.0;
  void sign(double y, String words, void Function(Offset at) picture) {
    picture(
      Offset(
        _Page.left + signWidth / 2,
        y + _Page.fontSize * textLineHeight / 2,
      ),
    );
    const before = signWidth + 20;
    page.write(
      words,
      x: _Page.left + before,
      y: y,
      width: _Page.width - before,
    );
  }

  void plus(Offset at) {
    page.draw(
      ShapeKind.line,
      Rect.fromCenter(center: at, width: 22, height: 0),
    );
    page.draw(
      ShapeKind.line,
      Rect.fromCenter(center: at, width: 0, height: 22),
    );
  }

  void dots(Offset at) {
    for (final down in const [-8.0, 0.0, 8.0]) {
      page.draw(
        ShapeKind.ellipse,
        Rect.fromCenter(center: at + Offset(0, down), width: 2, height: 2),
        width: 3,
      );
    }
  }

  void lines(Offset at) {
    for (final down in const [-7.0, 0.0, 7.0]) {
      page.draw(
        ShapeKind.line,
        Rect.fromCenter(center: at + Offset(0, down), width: 22, height: 0),
      );
    }
  }

  void letters(String words, Offset at) => page.write(
    words,
    x: at.dx - signWidth / 2,
    y: at.dy - _Page.fontSize * textLineHeight / 2,
    width: signWidth,
    side: TextSide.center,
  );

  page.heading('In a notebook', y: 120);
  sign(172, 'More tools: at the end of the toolbar.', plus);
  sign(
    232,
    'Pages: *Add page*, *Paper* and *All pages*. Tap the page number at the '
    'top.',
    (at) => letters('1 / 3', at),
  );
  sign(
    318,
    'Everything else: *Share*, *Find in notebook*, *Study tools* and more.',
    dots,
  );
  page.heading('On the home screen', y: 424);
  sign(476, 'New notebooks and folders, PDFs and scanned pages.', plus);
  sign(
    562,
    '*Calendar*, *Class schedule*, *Flashcards*, *Study timer* and '
    '*Settings*. On a tablet, they are always at the left.',
    lines,
  );
  sign(
    675,
    '*Help and feedback* is there too. It says how everything works.',
    (at) => letters('?', at),
  );
}

/// A page as it gets filled, with the same margin on both sides.
class _Page {
  _Page(this._id, this._at);

  final String _id;
  final DateTime _at;
  final strokes = <Stroke>[];
  final texts = <PageText>[];

  static const left = 48.0;
  static const width = NotebookPage.a4Width - 2 * left;
  static const right = left + width;
  static const fontSize = 20.0;
  static const _ink = 0xFF1B1B1F;

  /// What's added in the same second lies on a page in the order of its IDs,
  /// which start with the time.
  String _nextId() => const Uuid().v7(
    config: V7Options(
      _at.millisecondsSinceEpoch + strokes.length + texts.length,
      null,
    ),
  );

  void title(String words) =>
      write(words, y: 52, line: const LineLook(size: LineSize.title));

  void heading(String words, {required double y}) => write(
    words,
    y: y,
    line: const LineLook(size: LineSize.heading),
  );

  void checklist(List<String> lines, {required double y}) => write(
    lines.join('\n'),
    y: y,
    line: const LineLook(marker: LineMarker.checkbox),
    spacing: 1.3,
  );

  /// Puts [words] on the page, those between stars in bold.
  void write(
    String words, {
    double x = left,
    required double y,
    double width = width,
    double fontSize = fontSize,
    LineLook line = LineLook.plain,
    double spacing = 1,
    TextSide side = TextSide.start,
  }) {
    final runs = <TextRun>[];
    final content = StringBuffer();
    for (final (i, part) in words.split('*').indexed) {
      if (i.isOdd) {
        runs.add((
          start: content.length,
          end: content.length + part.length,
          look: LetterLook.plain.marked(LetterMark.bold, on: true),
        ));
      }
      content.write(part);
    }
    final look = TextLook(
      runs: runs,
      lines: line == LineLook.plain
          ? const []
          : List.filled('\n'.allMatches(words).length + 1, line),
      spacing: spacing,
      side: side,
    );
    texts.add(
      fitted(
        PageText(
          id: _nextId(),
          pageId: _id,
          content: '$content',
          fontSize: fontSize,
          color: _ink,
          x: x,
          y: y,
          width: width,
          height: 0,
          look: look.isPlain ? null : look,
          addedAt: _at,
        ),
      ),
    );
  }

  /// Draws in ink that isn't writing, so that nothing takes it for words
  /// somebody wrote by hand.
  void draw(ShapeKind kind, Rect box, {int color = _ink, double width = 2}) {
    final along = runsAlong(kind) && box.height > 0 && box.width > 0;
    _add(
      StrokeTool.line,
      color: color,
      width: width,
      points: shapePoints(
        kind,
        along ? box.centerLeft : box.topLeft,
        along ? box.centerRight : box.bottomRight,
        width: width,
      ),
    );
  }

  void tape(Rect box) => _add(
    StrokeTool.tape,
    color: EditorTool.tape.defaultColor!,
    width: box.height,
    points: [
      StrokePoint(x: box.left, y: box.center.dy),
      StrokePoint(x: box.right, y: box.center.dy),
    ],
  );

  void _add(
    StrokeTool tool, {
    required int color,
    required double width,
    required List<StrokePoint> points,
  }) => strokes.add(
    Stroke(
      id: _nextId(),
      pageId: _id,
      tool: tool,
      color: color,
      width: width,
      points: points,
      startedAt: _at,
    ),
  );
}
