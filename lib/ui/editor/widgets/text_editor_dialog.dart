import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show BoxHeightStyle;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../domain/models/page_text.dart';
import '../../../domain/models/text_look.dart';
import '../ink/text_layout.dart';
import 'color_picker.dart';
import '../view_models/editor_view_model.dart';
import 'styled_text_controller.dart';
import 'text_style_bar.dart';

/// What was typed, and how it looks; null if all of it is plain.
typedef TypedText = ({String content, TextLook? look});

/// [showTextEditor] for [text] on a page, or for new text.
Future<TypedText?> showPageTextEditor(
  BuildContext context,
  EditorViewModel viewModel, {
  PageText? text,
}) => showTextEditor(
  context,
  text: text?.content ?? '',
  look: text?.look,
  pickColor: (context, initial) => showColorPicker(
    context,
    viewModel: viewModel,
    initial: initial,
    forPaper: true,
  ),
);

/// Lets the user change [text] and its [look], or type new text if it's
/// empty, and returns it, or null if they cancel or change nothing. Going
/// back or tapping outside keeps what they typed: only Cancel throws it away.
/// [pickColor] lets them mix a color of their own.
Future<TypedText?> showTextEditor(
  BuildContext context, {
  String text = '',
  TextLook? look,
  ColorAsker? pickColor,
}) => showDialog<TypedText>(
  context: context,
  builder: (context) =>
      _TextEditor(text: text, look: look, pickColor: pickColor),
);

class _TextEditor extends StatefulWidget {
  const _TextEditor({required this.text, this.look, this.pickColor});

  final String text;
  final TextLook? look;
  final ColorAsker? pickColor;

  @override
  State<_TextEditor> createState() => _TextEditorState();
}

class _TextEditorState extends State<_TextEditor> {
  late final _controller = StyledTextController(
    text: widget.text,
    look: widget.look,
  );
  final _focus = FocusNode();
  final _field = GlobalKey();

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  TypedText get _typed => (
    content: _controller.text,
    look: _controller.look.isPlain ? null : _controller.look,
  );

  /// Whether what's typed differs from what was there, spaces aside.
  bool get _changed =>
      _controller.text.trim() != widget.text.trim() ||
      _controller.look.toString() != (widget.look ?? TextLook.plain).toString();

  @override
  Widget build(BuildContext context) => PopScope<TypedText>(
    // Typing can take a while, so a stray tap shouldn't lose it.
    canPop: false,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) Navigator.pop(context, _changed ? _typed : null);
    },
    child: _dialog(context),
  );

  Widget _dialog(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final isTight = size.width < 600 || size.height < 600;
    return AlertDialog(
      insetPadding: isTight
          ? const EdgeInsets.symmetric(horizontal: 16, vertical: 12)
          : null,
      title: Text(widget.text.isEmpty ? 'Add text' : 'Edit text'),
      titlePadding: isTight ? const EdgeInsets.fromLTRB(24, 16, 24, 0) : null,
      contentPadding: isTight ? const EdgeInsets.fromLTRB(24, 8, 24, 8) : null,
      content: SizedBox(
        width: 560,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextStyleBar(
              controller: _controller,
              focus: _focus,
              isOneRow: isTight,
              pickColor: widget.pickColor,
            ),
            const SizedBox(height: 8),
            Flexible(child: _box(context)),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, _typed),
          child: Text(widget.text.isEmpty ? 'Add' : 'Save'),
        ),
      ],
    );
  }

  /// The box to type in, with the signs of its lists beside it.
  Widget _box(BuildContext context) {
    final theme = Theme.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border.all(color: theme.colorScheme.outline),
        // As other boxes to type in have them.
        borderRadius: BorderRadius.circular(16),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 300),
        child: SingleChildScrollView(
          child: CallbackShortcuts(
            bindings: {
              for (final (key, mark) in const [
                (LogicalKeyboardKey.keyB, LetterMark.bold),
                (LogicalKeyboardKey.keyI, LetterMark.italic),
                (LogicalKeyboardKey.keyU, LetterMark.underline),
              ]) ...{
                SingleActivator(key, control: true): () =>
                    _controller.toggle(mark),
                SingleActivator(key, meta: true): () =>
                    _controller.toggle(mark),
              },
            },
            child: ListenableBuilder(
              listenable: _controller,
              builder: (context, _) => _lines(theme),
            ),
          ),
        ),
      ),
    );
  }

  /// How much room the signs of lists take, for each level.
  static const _step = 24.0;

  Widget _lines(ThemeData theme) {
    final look = _controller.look;
    final style = theme.textTheme.bodyLarge!.copyWith(
      height: textLineHeight * look.spacing,
    );
    final deepest = [
      for (var i = 0; i < '\n'.allMatches(_controller.text).length + 1; i++)
        if (look.line(i).marker != LineMarker.none) look.line(i).level + 1,
    ].fold(0, math.max);
    final room = deepest * _step;
    return Stack(
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(12 + room, 12, 12, 12),
          child: TextField(
            key: _field,
            controller: _controller,
            focusNode: _focus,
            autofocus: true,
            minLines: 3,
            maxLines: null,
            style: style,
            // Titles are higher than other lines.
            strutStyle: StrutStyle.disabled,
            selectionHeightStyle: BoxHeightStyle.max,
            textAlign: switch (look.side) {
              TextSide.start => TextAlign.start,
              TextSide.center => TextAlign.center,
              TextSide.end => TextAlign.end,
              TextSide.justified => TextAlign.justify,
            },
            inputFormatters: [_controller.lists],
            keyboardType: TextInputType.multiline,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration.collapsed(hintText: null),
          ),
        ),
        if (look.runs.any((run) => isShifted(run.look)))
          Positioned.fill(
            left: 12 + room,
            top: 12,
            child: IgnorePointer(
              child: CustomPaint(
                painter: _ShiftedPainter(
                  controller: _controller,
                  field: () => _editable,
                  style: style.copyWith(color: theme.colorScheme.onSurface),
                  colors: theme.colorScheme,
                ),
              ),
            ),
          ),
        if (room > 0)
          Positioned(
            left: 0,
            top: 0,
            bottom: 0,
            width: 12 + room,
            child: Semantics(
              label: 'Checkboxes and signs of the list',
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapUp: (details) => _tapSign(details.localPosition),
                child: CustomPaint(
                  painter: _SignPainter(
                    controller: _controller,
                    field: () => _editable,
                    room: 12 + room,
                    style: style.copyWith(color: theme.colorScheme.onSurface),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  /// Where the letters are laid out.
  RenderEditable? get _editable => switch (_field.currentState) {
    final TextSelectionGestureDetectorBuilderDelegate state =>
      state.editableTextKey.currentState?.renderEditable,
    _ => null,
  };

  void _tapSign(Offset at) {
    final editable = _editable;
    if (editable == null) return;
    for (final (:index, :rect) in _placesOf(editable, _controller.text)) {
      final top = rect.top + 12;
      if (at.dy < top || at.dy > top + rect.height) continue;
      if (_controller.look.line(index).marker == LineMarker.checkbox) {
        unawaited(HapticFeedback.selectionClick());
        _controller.tick(index);
      }
      return;
    }
  }
}

/// Where the first letter of each line of [text] is in [editable].
Iterable<({int index, Rect rect})> _placesOf(
  RenderEditable editable,
  String text,
) sync* {
  var start = 0;
  for (final (index, line) in text.split('\n').indexed) {
    yield (
      index: index,
      rect: editable.getLocalRectForCaret(TextPosition(offset: start)),
    );
    start += line.length + 1;
  }
}

/// Paints letters that are higher or lower than others, which the box itself
/// can only leave room for.
class _ShiftedPainter extends CustomPainter {
  _ShiftedPainter({
    required this.controller,
    required this.field,
    required this.style,
    required this.colors,
  }) : super(repaint: controller);

  final StyledTextController controller;
  final RenderEditable? Function() field;
  final TextStyle style;
  final ColorScheme colors;

  @override
  void paint(Canvas canvas, Size size) {
    final editable = field();
    if (editable == null || !editable.hasSize) return;
    final (:text, :look) = (text: controller.text, look: controller.look);
    for (final run in look.runs) {
      if (!isShifted(run.look)) continue;
      final line = look.line(TextLook.lineAt(text, run.start)).size;
      final size = style.fontSize! * line.scale;
      final letters = StyledTextController.styleIn(
        colors,
        run.look,
        style.copyWith(fontSize: size),
      );
      // Where letters stand on a line, from its top, and from the top of a
      // line that has only small ones.
      final (usual, high) = _baselineOf('x', style.copyWith(fontSize: size));
      final (own, _) = _baselineOf('x', letters);
      // One by one, as they may be on more than one line.
      var at = run.start;
      final end = math.min(run.end, text.length);
      if (at >= end) continue;
      for (final letter in text.substring(at, end).characters) {
        final boxes = editable.getBoxesForSelection(
          TextSelection(baseOffset: at, extentOffset: at + letter.length),
        );
        at += letter.length;
        if (boxes.isEmpty || letter == '\n') continue;
        final painter = TextPainter(
          text: TextSpan(text: letter, style: letters),
          textDirection: TextDirection.ltr,
        )..layout();
        final box = boxes.first.toRect();
        final baseline = box.top + (box.height < high * 0.9 ? own : usual);
        painter
          ..paint(
            canvas,
            Offset(box.left, baseline + shiftOf(run.look, size) - own),
          )
          ..dispose();
      }
    }
  }

  /// Where [letter] stands, from the top of its line, and how high that is.
  static (double, double) _baselineOf(String letter, TextStyle style) {
    final painter = TextPainter(
      text: TextSpan(text: letter, style: style),
      textDirection: TextDirection.ltr,
    )..layout();
    final baseline = painter.computeDistanceToActualBaseline(
      TextBaseline.alphabetic,
    );
    final height = painter.height;
    painter.dispose();
    return (baseline, height);
  }

  @override
  bool shouldRepaint(_ShiftedPainter old) => true;
}

/// Paints what stands before the lines of lists, right before the box they're
/// typed in, which is [room] from the left.
class _SignPainter extends CustomPainter {
  _SignPainter({
    required this.controller,
    required this.field,
    required this.room,
    required this.style,
  }) : super(repaint: controller);

  final StyledTextController controller;
  final RenderEditable? Function() field;
  final double room;
  final TextStyle style;

  @override
  void paint(Canvas canvas, Size size) {
    final editable = field();
    if (editable == null || !editable.hasSize) return;
    final markers = controller.look.markersOf(controller.text);
    for (final (:index, :rect) in _placesOf(editable, controller.text)) {
      final look = controller.look.line(index);
      if (look.marker == LineMarker.none) continue;
      // Deeper ones are further right.
      final left = 12 + look.level * _TextEditorState._step;
      final middle = rect.center.dy + 12;
      if (look.marker == LineMarker.bullet ||
          look.marker == LineMarker.checkbox) {
        final box = Rect.fromCenter(
          center: Offset(left + 8, middle),
          width: 16,
          height: 16,
        );
        paintSign(canvas, (
          look: look,
          box: box,
          line: index,
          color: style.color!.toARGB32(),
        ));
        continue;
      }
      final painter = TextPainter(
        text: TextSpan(text: markers[index], style: style),
        textDirection: TextDirection.ltr,
      )..layout();
      painter
        ..paint(canvas, Offset(left, middle - painter.height / 2))
        ..dispose();
    }
  }

  @override
  bool shouldRepaint(_SignPainter old) => true;
}
